// Signs the update feed (ops-002, lib/services/update_signature.dart).
//
// From mobile/:
//   dart run tool/update_feed.dart keygen <new key file>
//       makes a signing key, writes it to the file (never over an existing
//       one) and prints its PUBLIC half, which goes into kUpdateFeedKeys.
//   dart run tool/update_feed.dart public <key file>
//       prints the public half of a key file again.
//   dart run tool/update_feed.dart sign <key file> <latest.json>
//       writes <latest.json>.sig beside the feed and checks it the way the
//       program will.
//   dart run tool/update_feed.dart verify <latest.json>
//       checks <latest.json>.sig with the keys the program carries.
//
// The key file is one line: base64 of the 32-byte private number. It is a
// secret: whoever has it can sign an update every installed program accepts.
// It is never printed, belongs in no repository and on no server, and needs a
// copy somewhere safe: without a key the program accepts, programs already
// installed can no longer be updated.
// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:humming/services/update_signature.dart';
import 'package:pointycastle/api.dart' show PrivateKeyParameter;
import 'package:pointycastle/digests/sha256.dart';
import 'package:pointycastle/ecc/api.dart';
import 'package:pointycastle/ecc/curves/prime256v1.dart';
import 'package:pointycastle/macs/hmac.dart';
import 'package:pointycastle/signers/ecdsa_signer.dart';

BigInt _number(List<int> bytes) {
  var n = BigInt.zero;
  for (final b in bytes) {
    n = (n << 8) | BigInt.from(b);
  }
  return n;
}

Uint8List _bytes32(BigInt n) {
  final out = Uint8List(32);
  var v = n;
  for (var i = 31; i >= 0; i--) {
    out[i] = (v & BigInt.from(0xff)).toInt();
    v >>= 8;
  }
  return out;
}

/// A new private key (base64 of 32 bytes) from the system's secure random.
String newUpdateKey([Random? random]) {
  final source = random ?? Random.secure();
  final n = ECCurve_prime256v1().n;
  while (true) {
    final d = _number(List<int>.generate(32, (_) => source.nextInt(256)));
    if (d > BigInt.zero && d < n) return base64.encode(_bytes32(d));
  }
}

BigInt _private(String key) {
  final bytes = base64.decode(key.trim());
  if (bytes.length != 32) throw const FormatException('not a signing key file');
  final d = _number(bytes);
  if (d <= BigInt.zero || d >= ECCurve_prime256v1().n) throw const FormatException('not a signing key file');
  return d;
}

/// The public half of [key], as kUpdateFeedKeys holds it.
String updatePublicKey(String key) {
  final domain = ECCurve_prime256v1();
  final point = domain.G * _private(key);
  return base64.encode(point!.getEncoded(false));
}

/// The content of `latest.json.sig` for [feed]. The same feed and key always
/// give the same signature (RFC 6979): nothing depends on a random number
/// being good at the moment of signing.
String signUpdateFeed(List<int> feed, String key) {
  final domain = ECCurve_prime256v1();
  final signer = ECDSASigner(SHA256Digest(), HMac(SHA256Digest(), 64))
    ..init(true, PrivateKeyParameter<ECPrivateKey>(ECPrivateKey(_private(key), domain)));
  final signature = signer.generateSignature(Uint8List.fromList(feed)) as ECSignature;
  final sig = base64.encode([..._bytes32(signature.r), ..._bytes32(signature.s)]);
  return '${jsonEncode({'alg': 'ES256', 'sig': sig})}\n';
}

Never _usage() {
  stderr.writeln('usage: dart run tool/update_feed.dart keygen <new key file>\n'
      '       dart run tool/update_feed.dart public <key file>\n'
      '       dart run tool/update_feed.dart sign <key file> <latest.json>\n'
      '       dart run tool/update_feed.dart verify <latest.json>');
  exit(64);
}

void main(List<String> args) {
  if (args.isEmpty) _usage();
  switch (args.first) {
    case 'keygen':
      if (args.length != 2) _usage();
      final file = File(args[1]);
      if (file.existsSync()) {
        stderr.writeln('${file.path} exists. A key is never written over: choose a new name.');
        exit(1);
      }
      file.parent.createSync(recursive: true);
      final key = newUpdateKey();
      file.writeAsStringSync('$key\n', flush: true);
      print('key file written: ${file.path}');
      print('public key (for kUpdateFeedKeys): ${updatePublicKey(key)}');
    case 'public':
      if (args.length != 2) _usage();
      print(updatePublicKey(File(args[1]).readAsStringSync()));
    case 'sign':
      if (args.length != 3) _usage();
      final key = File(args[1]).readAsStringSync();
      final feed = File(args[2]);
      final bytes = feed.readAsBytesSync();
      // the program reads the same file: it must be one it would take
      final json = jsonDecode(utf8.decode(bytes));
      if (json is! Map || json['schema'] != 1) {
        stderr.writeln('${feed.path} is not an update feed (schema 1).');
        exit(1);
      }
      final signature = signUpdateFeed(bytes, key);
      File('${feed.path}.sig').writeAsStringSync(signature, flush: true);
      final known = kUpdateFeedKeys.contains(updatePublicKey(key));
      final good = verifyUpdateSignature(bytes, utf8.encode(signature));
      print('written: ${feed.path}.sig');
      if (!known || !good) {
        stderr.writeln('WARNING: the program does not carry this key. Installed programs will NOT accept this feed.');
        exit(2);
      }
      print('checked: the program accepts it.');
    case 'verify':
      if (args.length != 2) _usage();
      final feed = File(args[1]);
      final sig = File('${feed.path}.sig');
      if (!sig.existsSync()) {
        stderr.writeln('${sig.path} is missing.');
        exit(1);
      }
      if (!verifyUpdateSignature(feed.readAsBytesSync(), sig.readAsBytesSync())) {
        stderr.writeln('NOT accepted: the signature does not fit this feed, or was made with a key the program does not carry.');
        exit(1);
      }
      print('accepted.');
    default:
      _usage();
  }
}
