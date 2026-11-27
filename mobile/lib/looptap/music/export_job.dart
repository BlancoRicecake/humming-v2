// ui-012 (docs/specs/ui/ui-012-desktop-export.md): one export in flight on
// desktop. The render and the MP3 encoder report how far they are and stop
// when [cancel] is called; the files written so far are remembered so a
// cancelled or failed export leaves nothing half-made behind.
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Thrown out of an export that [ExportJob.cancel] stopped.
class ExportCancelled implements Exception {
  const ExportCancelled();
  @override
  String toString() => 'ExportCancelled';
}

class ExportJob {
  /// 0…1 over the whole export.
  final ValueNotifier<double> progress = ValueNotifier<double>(0);

  /// What is being made right now: 'audio', 'mp3', 'midi' or 'stems'.
  final ValueNotifier<String> step = ValueNotifier<String>('');

  /// Every file this export reserved or wrote (also the ones still empty).
  final List<File> written = [];

  final List<VoidCallback> _stoppers = [];
  bool _cancelled = false;
  bool get cancelled => _cancelled;

  /// Stop: whatever is running right now is told to stop at once.
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    for (final stop in List.of(_stoppers)) {
      stop();
    }
  }

  /// [stop] runs when the export is cancelled while this step is running.
  void onCancel(VoidCallback stop) => _stoppers.add(stop);
  void removeOnCancel(VoidCallback stop) => _stoppers.remove(stop);

  /// Between two steps: do not start the next one after a cancel.
  void check() {
    if (_cancelled) throw const ExportCancelled();
  }

  double _spanFrom = 0, _spanTo = 1;

  /// The part of the whole export the reports that follow fill (a render,
  /// then an encode: 0…0.8, then 0.8…1).
  void span(double from, double to) {
    _spanFrom = from;
    _spanTo = to;
  }

  /// A step's own 0…1 mapped into [from]…[to] of the current [span].
  void report(double fraction, {double from = 0, double to = 1}) {
    final local = from + (to - from) * fraction.clamp(0, 1);
    progress.value = (_spanFrom + (_spanTo - _spanFrom) * local).clamp(0, 1).toDouble();
  }

  /// Remove what was written (a cancel or a failure): the files and their
  /// `.part` halves. Never throws.
  Future<void> discard() async {
    for (final f in written) {
      for (final path in [f.path, '${f.path}.part']) {
        try {
          final file = File(path);
          if (await file.exists()) await file.delete();
        } catch (_) {
          // someone has it open: leave it
        }
      }
    }
    written.clear();
  }

  void dispose() {
    progress.dispose();
    step.dispose();
  }
}
