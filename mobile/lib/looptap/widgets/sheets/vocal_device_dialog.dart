// ui-010 E-2 (desktop vocal screen): "device settings". The microphone
// (one setting with humming: LoopPrefs.humMicId) and "I am listening on
// headphones" (a vocal take then plays the backing and the click also where
// the program cannot tell that headphones are on).
import 'package:flutter/material.dart';
import 'package:record/record.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../state/loop_prefs.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import 'lt_modal.dart';

Future<void> showVocalDeviceDialog(BuildContext context) =>
    showLtModal<void>(context, width: 440, child: const _VocalDeviceDialog());

class _VocalDeviceDialog extends StatefulWidget {
  const _VocalDeviceDialog();

  @override
  State<_VocalDeviceDialog> createState() => _VocalDeviceDialogState();
}

class _VocalDeviceDialogState extends State<_VocalDeviceDialog> {
  final AudioRecorder _rec = AudioRecorder();
  List<InputDevice> _devices = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      if (!await _rec.hasPermission()) return;
      final devices = await _rec.listInputDevices();
      if (mounted) setState(() => _devices = devices);
    } catch (_) {
      // no list on this machine: the default microphone only
    }
  }

  @override
  void dispose() {
    _rec.dispose();
    super.dispose();
  }

  Future<void> _pick(InputDevice? d) async {
    await LoopPrefs.instance.setHumMic(d?.id ?? '', d?.label ?? '');
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final prefs = LoopPrefs.instance;
    final saved = prefs.humMicId.value;
    // a saved microphone that is not connected now: the default is used
    final chosen = _devices.any((d) => d.id == saved) ? saved : '';
    Widget mic(String key, String id, String label, InputDevice? device) {
      final on = chosen == id;
      return Semantics(
        button: true,
        selected: on,
        child: InkWell(
          key: ValueKey(key),
          borderRadius: BorderRadius.circular(10),
          onTap: () => _pick(device),
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: on ? LT.lime : LT.border),
            ),
            child: Row(
              children: [
                SizedBox(width: 24, child: on ? const Ms(LtIcons.check, size: 16, color: LT.lime) : null),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LTType.inter(size: 13, weight: on ? FontWeight.w700 : FontWeight.w500, color: LT.t1),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      key: const ValueKey('vocal-device-dialog'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.vocalDevice, style: LTType.inter(size: 16, weight: FontWeight.w800, color: LT.t1)),
        const SizedBox(height: 14),
        Text(l.vocalDeviceMic, style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t2)),
        const SizedBox(height: 6),
        mic('vocal-device-default', '', l.humMicDefault, null),
        for (final (i, d) in _devices.indexed) ...[
          const SizedBox(height: 6),
          mic('vocal-device-mic-$i', d.id, d.label, d),
        ],
        const SizedBox(height: 16),
        ValueListenableBuilder<bool>(
          valueListenable: prefs.vocalBackingOn,
          builder:
              (context, on, _) => MergeSemantics(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.vocalDeviceBacking, style: LTType.inter(size: 13, weight: FontWeight.w700, color: LT.t1)),
                          const SizedBox(height: 4),
                          Text(l.vocalDeviceBackingHint, style: LTType.inter(size: 12, color: LT.t2, height: 1.4)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Switch(
                      key: const ValueKey('vocal-device-backing'),
                      value: on,
                      activeThumbColor: LT.lime,
                      onChanged: prefs.setVocalBackingOn,
                    ),
                  ],
                ),
              ),
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            key: const ValueKey('vocal-device-close'),
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(),
            style: FilledButton.styleFrom(minimumSize: const Size(64, 40)),
            child: Text(l.close),
          ),
        ),
      ],
    );
  }
}
