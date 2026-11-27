import 'dart:ui' show ViewFocusEvent, ViewFocusState;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/generated/app_localizations.dart';
import '../state/loop_prefs.dart';
import '../theme/tokens.dart';

const pianoKeys = [
  PhysicalKeyboardKey.keyA,
  PhysicalKeyboardKey.keyS,
  PhysicalKeyboardKey.keyD,
  PhysicalKeyboardKey.keyF,
  PhysicalKeyboardKey.keyG,
  PhysicalKeyboardKey.keyH,
  PhysicalKeyboardKey.keyJ,
  PhysicalKeyboardKey.keyK,
  PhysicalKeyboardKey.keyL,
  PhysicalKeyboardKey.semicolon,
  PhysicalKeyboardKey.quote,
  PhysicalKeyboardKey.backslash,
];
const drumKeys = [
  PhysicalKeyboardKey.keyD,
  PhysicalKeyboardKey.keyS,
  PhysicalKeyboardKey.keyA,
  PhysicalKeyboardKey.keyF,
  PhysicalKeyboardKey.keyG,
  PhysicalKeyboardKey.keyH,
];
/// ui-010 B.3: the desktop drum screen's two hands. Four keys a hand, by
/// pad slot: 0..3 the left hand's, 4..7 the right hand's.
const kDrumHandsGroup = 'drumHands';
const drumHandKeys = [
  PhysicalKeyboardKey.keyA,
  PhysicalKeyboardKey.keyS,
  PhysicalKeyboardKey.keyD,
  PhysicalKeyboardKey.keyF,
  PhysicalKeyboardKey.keyJ,
  PhysicalKeyboardKey.keyK,
  PhysicalKeyboardKey.keyL,
  PhysicalKeyboardKey.semicolon,
];
final allowedInstrumentKeys = <PhysicalKeyboardKey>[
  for (int i = 4; i <= 39; i++) PhysicalKeyboardKey(0x70000 + i),
  PhysicalKeyboardKey.semicolon,
  PhysicalKeyboardKey.quote,
  PhysicalKeyboardKey.backslash,
  PhysicalKeyboardKey.comma,
  PhysicalKeyboardKey.period,
  PhysicalKeyboardKey.slash,
  PhysicalKeyboardKey.bracketLeft,
  PhysicalKeyboardKey.bracketRight,
];
String instrumentKeyLabel(PhysicalKeyboardKey key) {
  final usage = key.usbHidUsage;
  if (usage >= 0x70004 && usage <= 0x7001d) {
    return String.fromCharCode(65 + usage - 0x70004);
  }
  if (usage >= 0x7001e && usage <= 0x70027) {
    return '${(usage - 0x7001e + 1) % 10}';
  }
  return {
        PhysicalKeyboardKey.semicolon: ';',
        PhysicalKeyboardKey.quote: "'",
        PhysicalKeyboardKey.backslash: '\\',
        PhysicalKeyboardKey.comma: ',',
        PhysicalKeyboardKey.period: '.',
        PhysicalKeyboardKey.slash: '/',
        PhysicalKeyboardKey.bracketLeft: '[',
        PhysicalKeyboardKey.bracketRight: ']',
      }[key] ??
      '?';
}

List<PhysicalKeyboardKey> instrumentKeys(String group, List<int>? saved) {
  final defaults =
      group == 'piano'
          ? pianoKeys
          : group == kDrumHandsGroup
          ? drumHandKeys
          : drumKeys;
  if (saved == null ||
      saved.length != defaults.length ||
      saved.toSet().length != saved.length ||
      saved.any(
        (id) => !allowedInstrumentKeys.any((k) => k.usbHidUsage == id),
      )) {
    return defaults;
  }
  return saved.map(PhysicalKeyboardKey.new).toList();
}

/// Route-scoped physical keys keep playing after toolbar focus changes while
/// leaving text editing, dialogs and shortcuts independent.
class DesktopInstrument extends StatefulWidget {
  const DesktopInstrument({
    super.key,
    required this.group,
    required this.identity,
    required this.labels,
    required this.onDown,
    required this.child,
    this.capturePointerFocus = true,
    this.showKeyHints = true,
  });
  final String group;
  final Object identity;
  final List<String> labels;
  final VoidCallback Function(int) onDown;
  final Widget child;

  /// Embedded editors own their focus; hardware instrument keys still route.
  final bool capturePointerFocus;

  /// The key-hint row above the surface (hidden by the grid's 편집 확대;
  /// the hardware keys keep playing).
  final bool showKeyHints;

  /// ui-014 B: whether [key], pressed now without Ctrl / Cmd / Alt, plays a
  /// pad or a piano key of an instrument on screen. The grids ask before
  /// they act on a letter of their own (M mute, C chord): the instrument key
  /// comes first, also after the user moved the keys around.
  static bool owns(PhysicalKeyboardKey key) => _DesktopInstrumentState._live.any((s) => s._owns(key));

  @override
  State<DesktopInstrument> createState() => _DesktopInstrumentState();
}

class _DesktopInstrumentState extends State<DesktopInstrument>
    with WidgetsBindingObserver {
  final _focus = FocusNode(debugLabel: 'Instrument keyboard');
  final _held = <PhysicalKeyboardKey, VoidCallback>{};
  static final Set<_DesktopInstrumentState> _live = {};

  bool _owns(PhysicalKeyboardKey key) {
    if (!mounted || ModalRoute.of(context)?.isCurrent == false) return false;
    final keys = instrumentKeys(widget.group, LoopPrefs.instance.keyboardBindings.value[widget.group]);
    final index = keys.indexOf(key);
    return index >= 0 && index < widget.labels.length && widget.labels[index].isNotEmpty;
  }
  bool _appActive = true;
  bool _windowFocused = true;
  void _release() {
    final callbacks = _held.values.toList();
    _held.clear();
    for (final callback in callbacks) {
      callback();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _live.add(this);
    HardwareKeyboard.instance.addHandler(_hardwareKey);
    FocusManager.instance.addListener(_release);
  }

  @override
  void didUpdateWidget(DesktopInstrument old) {
    super.didUpdateWidget(old);
    if (old.identity != widget.identity || old.group != widget.group) {
      _release();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    if (!_appActive) _release();
  }

  @override
  void didChangeViewFocus(ViewFocusEvent event) {
    if (!mounted || event.viewId != View.of(context).viewId) return;
    _windowFocused = event.state == ViewFocusState.focused;
    if (!_windowFocused) _release();
  }

  @override
  void dispose() {
    _release();
    _live.remove(this);
    HardwareKeyboard.instance.removeHandler(_hardwareKey);
    FocusManager.instance.removeListener(_release);
    WidgetsBinding.instance.removeObserver(this);
    _focus.dispose();
    super.dispose();
  }

  bool _hardwareKey(KeyEvent event) {
    if (!mounted) return false;
    final keys = instrumentKeys(
      widget.group,
      LoopPrefs.instance.keyboardBindings.value[widget.group],
    );
    // Always release keys we own, including after a modal or window change.
    if (event is KeyUpEvent) {
      return _key(event, keys) == KeyEventResult.handled;
    }
    final focused = FocusManager.instance.primaryFocus?.context;
    if (!_appActive ||
        !_windowFocused ||
        event.synthesized ||
        ModalRoute.of(context)?.isCurrent == false ||
        focused?.widget is EditableText ||
        focused?.findAncestorWidgetOfExactType<EditableText>() != null) {
      return false;
    }
    return _key(event, keys) == KeyEventResult.handled;
  }

  KeyEventResult _key(KeyEvent event, List<PhysicalKeyboardKey> keys) {
    if (event is KeyUpEvent) {
      final release = _held.remove(event.physicalKey);
      release?.call();
      return release == null ? KeyEventResult.ignored : KeyEventResult.handled;
    }
    if (ModalRoute.of(context)?.isCurrent == false ||
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final index = keys.indexOf(event.physicalKey);
    // (an empty label: a slot with nothing on it, e.g. a drum hand's unused
    // pad. Its key is nobody's.)
    if (index < 0 ||
        index >= widget.labels.length ||
        widget.labels[index].isEmpty) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent && !_held.containsKey(event.physicalKey)) {
      _held[event.physicalKey] = widget.onDown(index);
    }
    return KeyEventResult.handled;
  }

  Future<void> _settings(List<PhysicalKeyboardKey> current) async {
    _release();
    final draft = List<PhysicalKeyboardKey>.of(current);
    int? selected;
    String? error;
    final result = await showDialog<List<PhysicalKeyboardKey>>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, update) => Focus(
                  autofocus: true,
                  onKeyEvent: (_, event) {
                    if (selected == null || event is! KeyDownEvent) {
                      return KeyEventResult.ignored;
                    }
                    if (event.logicalKey == LogicalKeyboardKey.escape) {
                      update(() => selected = null);
                      return KeyEventResult.handled;
                    }
                    final key = event.physicalKey;
                    update(() {
                      if (!allowedInstrumentKeys.contains(key)) {
                        error =
                            L10n.of(context).instrumentKeysPickAllowed;
                      } else if (draft.contains(key) &&
                          draft[selected!] != key) {
                        error =
                            L10n.of(context).instrumentKeysTaken;
                      } else {
                        draft[selected!] = key;
                        selected = null;
                        error = null;
                      }
                    });
                    return KeyEventResult.handled;
                  },
                  child: AlertDialog(
                    title: Text(L10n.of(context).instrumentKeysTitle),
                    content: SizedBox(
                      width: 520,
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              L10n.of(context).instrumentKeysHelp,
                            ),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (var i = 0; i < draft.length; i++)
                                  OutlinedButton(
                                    onPressed:
                                        () => update(() {
                                          selected = i;
                                          error = null;
                                        }),
                                    child: Text(
                                      '${i + 1}: ${selected == i ? '…' : instrumentKeyLabel(draft[i])}',
                                    ),
                                  ),
                              ],
                            ),
                            if (error != null)
                              Text(
                                error!,
                                style: const TextStyle(color: LT.danger),
                              ),
                          ],
                        ),
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed:
                            () => update(() {
                              draft.setAll(
                                0,
                                widget.group == 'piano' ? pianoKeys : drumKeys,
                              );
                              selected = null;
                              error = null;
                            }),
                        child: Text(L10n.of(context).instrumentKeysReset),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(L10n.of(context).cancel),
                      ),
                      FilledButton(
                        onPressed:
                            selected == null
                                ? () => Navigator.pop(context, draft)
                                : null,
                        child: Text(L10n.of(context).save),
                      ),
                    ],
                  ),
                ),
          ),
    );
    if (result != null) {
      await LoopPrefs.instance.setKeyboardBindings(
        widget.group,
        result.map((k) => k.usbHidUsage).toList(),
      );
    }
    if (mounted) _focus.requestFocus();
  }

  @override
  Widget build(
    BuildContext context,
  ) => ValueListenableBuilder<Map<String, List<int>>>(
    valueListenable: LoopPrefs.instance.keyboardBindings,
    builder: (context, saved, _) {
      final keys = instrumentKeys(widget.group, saved[widget.group]);
      return Focus(
        focusNode: _focus,
        autofocus: true,
        onFocusChange: (focused) {
          if (!focused) _release();
        },
        child: Listener(
          onPointerDown:
              widget.capturePointerFocus ? (_) => _focus.requestFocus() : null,
          child: Column(
            children: [
              if (widget.showKeyHints)
              SizedBox(
                height: 40,
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          for (
                            var i = 0;
                            i < widget.labels.length && i < keys.length;
                            i++
                          )
                            Expanded(
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: LT.surface2,
                                    border: Border.all(color: LT.borderStrong),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    widget.group == 'piano'
                                        ? instrumentKeyLabel(keys[i])
                                        : '${instrumentKeyLabel(keys[i])} · ${widget.labels[i]}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: LT.t2,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: L10n.of(context).instrumentKeysTitle,
                      onPressed: () => _settings(keys),
                      icon: const Icon(Icons.keyboard_outlined, size: 20),
                    ),
                  ],
                ),
              ),
              Expanded(child: widget.child),
            ],
          ),
        ),
      );
    },
  );
}
