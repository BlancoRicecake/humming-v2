// ops-001 (docs/specs/ops/ops-001-error-recording.md): a small record of
// what went wrong, kept on the user's own computer, and the scrubbing that
// both this file and the error reports sent out go through.
//
// The file is for support: when someone writes "it does not work", they can
// send it. It holds failures only (saving, export, recording, cloud, sign-in)
// and one line a start; never notes, audio, song titles or account details.
import 'dart:io';

/// Removes what could name the person from a diagnostic text: the user
/// folder in a path (`C:\Users\<name>\…`, `/Users/<name>/…`,
/// `/home/<name>/…`), e-mail addresses, sign-in tokens, and the query of a
/// web address (signed download addresses carry their key there).
String scrubPrivate(String text) {
  var out = text;
  out = out.replaceAllMapped(
    // (a Windows user name may have spaces in it: up to the next separator)
    RegExp(r'''([A-Za-z]:[\\/]+Users[\\/]+)[^\\/"'<>|:*?\r\n]+'''),
    (m) => '${m[1]}<user>',
  );
  out = out.replaceAllMapped(
    RegExp(r'''(/(?:Users|home)/)[^/\s"'<>]+'''),
    (m) => '${m[1]}<user>',
  );
  out = out.replaceAll(RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'), '<email>');
  out = out.replaceAll(RegExp(r'eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}'), '<token>');
  out = out.replaceAllMapped(RegExp(r'(Bearer\s+)[A-Za-z0-9._~+/=-]{12,}', caseSensitive: false), (m) => '${m[1]}<token>');
  out = out.replaceAllMapped(RegExp(r'''(https?://[^\s?"'<>]+)\?[^\s"'<>]+'''), (m) => '${m[1]}?<query>');
  return out;
}

class AppLog {
  AppLog._();
  static final AppLog instance = AppLog._();

  /// The file is started over (the old one kept as `humtrack.1.log`) when it
  /// is this long.
  static const maxBytes = 512 * 1024;

  /// One line is cut here.
  static const maxLine = 600;

  File? _file;

  /// The folder of the record (null until [start], and on the phones, where
  /// there is none).
  String? get folder => _file?.parent.path;

  /// Opens the record in [dir] and writes the start line ([header]: the
  /// program's version and the system, nothing of the person). Never throws.
  void start(Directory dir, {required String header}) {
    try {
      dir.createSync(recursive: true);
      final file = File('${dir.path}${Platform.pathSeparator}humtrack.log');
      if (file.existsSync() && file.lengthSync() > maxBytes) {
        final old = File('${dir.path}${Platform.pathSeparator}humtrack.1.log');
        if (old.existsSync()) old.deleteSync();
        file.renameSync(old.path);
      }
      _file = file;
      write('start', header);
    } catch (_) {
      _file = null; // no record is better than no program
    }
  }

  /// Stops writing (tests).
  void stop() => _file = null;

  /// One line: the time, [area] (save, export, record, cloud, sign-in …)
  /// and [message], scrubbed. Never throws.
  void write(String area, String message) {
    final file = _file;
    if (file == null) return;
    try {
      var line = scrubPrivate(message).replaceAll(RegExp(r'[\r\n]+'), ' | ');
      if (line.length > maxLine) line = '${line.substring(0, maxLine)}…';
      file.writeAsStringSync(
        '${DateTime.now().toUtc().toIso8601String()} [$area] $line\n',
        mode: FileMode.append,
        flush: false,
      );
    } catch (_) {
      // a full disk or a locked file must not turn one failure into two
    }
  }
}
