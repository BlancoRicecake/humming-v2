// ops-002 (docs/specs/ops/ops-002-update-notice.md): the update feed is signed.
//
// The feed (latest.json) names the installer and its SHA-256, so whoever can
// write that one file on the website decides what every PC installs. The feed
// is therefore signed with a key that is on no server: the program carries the
// public halves below and takes a feed only with a signature one of them made.
// The website (or its hosting, or its domain) falling into other hands is then
// not enough to push a program to anyone.
//
// The signature is in a file beside the feed, `latest.json.sig`:
//   {"alg":"ES256","sig":"<base64 of r||s, 64 bytes>"}
// ES256 = ECDSA on the P-256 curve over SHA-256 of the feed's exact bytes.
// Signing and making keys: mobile/tool/update_feed.dart.
//
// Pure Dart (no Flutter): the tool imports this file.
import 'dart:convert';
import 'dart:typed_data';

import 'package:pointycastle/api.dart' show PublicKeyParameter;
import 'package:pointycastle/digests/sha256.dart';
import 'package:pointycastle/ecc/api.dart';
import 'package:pointycastle/ecc/curves/prime256v1.dart';
import 'package:pointycastle/signers/ecdsa_signer.dart';

/// The public halves of the keys that may sign the feed (base64 of the
/// uncompressed curve point, 65 bytes). Two, so that losing one key file does
/// not end updates for every program already installed: the second is kept
/// somewhere else and never used otherwise.
///
/// A key can only be added or retired by a new version of the program that
/// was itself delivered with a still accepted key.
const kUpdateFeedKeys = <String>[
  // primary (2026-12-02)
  'BJr70K++Dnzhx5GYzz3UGZ8VYEP7qy6+YdsvReIIPV7E6W06Tf3w03faKHEPzMNp+MZpR1F5EO8hbaAM+cP3Kfg=',
  // backup (2026-12-02), kept apart from the primary
  'BM/kmYX3lDvf/jAENoHWKSYqG3CQM60lZ5oB6fbUxhvTBJqqyGuH1H2W7jrj2U0GSsgudtcyu7AfnWAljtFZ7LM=',
];

/// The most a signature file may be.
const kUpdateMaxSignatureBytes = 1024;

BigInt _number(List<int> bytes) {
  var n = BigInt.zero;
  for (final b in bytes) {
    n = (n << 8) | BigInt.from(b);
  }
  return n;
}

/// Was [feed] (the bytes exactly as they came) signed by one of [keys]?
/// [signatureFile] is the content of `latest.json.sig`. Never throws: anything
/// that is not a good signature is "no".
bool verifyUpdateSignature(
  List<int> feed,
  List<int> signatureFile, {
  List<String> keys = kUpdateFeedKeys,
}) {
  try {
    if (signatureFile.isEmpty || signatureFile.length > kUpdateMaxSignatureBytes) return false;
    final json = jsonDecode(utf8.decode(signatureFile));
    if (json is! Map || json['alg'] != 'ES256') return false;
    final raw = json['sig'];
    if (raw is! String) return false;
    final bytes = base64.decode(raw);
    if (bytes.length != 64) return false;
    final domain = ECCurve_prime256v1();
    final r = _number(bytes.sublist(0, 32)), s = _number(bytes.sublist(32));
    if (r <= BigInt.zero || s <= BigInt.zero || r >= domain.n || s >= domain.n) return false;
    final message = Uint8List.fromList(feed);
    for (final key in keys) {
      try {
        final encoded = base64.decode(key);
        if (encoded.length != 65 || encoded.first != 4) continue;
        final point = domain.curve.decodePoint(encoded);
        if (point == null || point.isInfinity) continue;
        final signer = ECDSASigner(SHA256Digest())
          ..init(false, PublicKeyParameter<ECPublicKey>(ECPublicKey(point, domain)));
        if (signer.verifySignature(message, ECSignature(r, s))) return true;
      } catch (_) {
        // a key that cannot be read signs nothing
      }
    }
  } catch (_) {
    // not a signature file
  }
  return false;
}
