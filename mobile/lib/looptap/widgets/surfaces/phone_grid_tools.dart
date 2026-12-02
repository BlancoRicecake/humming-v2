// ui-021 C (PWO-02): what the phone's tool row and the piano roll under it
// share. The row's buttons (add | pick | erase, single | chord) are drawn by
// the editor, the roll acts on them; the "more" menu's paste and "select
// all" are the roll's own, told to the editor here.
import 'package:flutter/foundation.dart';

/// The phone roll's three tools.
///
/// - [add]: a tap on empty space puts a one-step note in (a chord with
///   [PhoneGridTools.chord]); a tap on a note picks it; dragging a note moves
///   it, its right end changes its length; dragging empty space moves the
///   roll.
/// - [pick]: a tap on a note adds it to (or takes it out of) what is picked;
///   dragging empty space picks an area; a tap on empty space picks nothing.
/// - [erase]: a tap on a note takes the whole note away.
enum PhoneGridTool { add, pick, erase }

class PhoneGridTools extends ChangeNotifier {
  PhoneGridTool _tool = PhoneGridTool.add;
  PhoneGridTool get tool => _tool;
  set tool(PhoneGridTool value) {
    if (value == _tool) return;
    _tool = value;
    notifyListeners();
  }

  /// The add tool puts in a chord (the note pressed is its root).
  bool _chord = false;
  bool get chord => _chord;
  set chord(bool value) {
    if (value == _chord) return;
    _chord = value;
    notifyListeners();
  }

  // The roll on screen fills these in (null: no roll, nothing to do).
  /// Paste what was copied at the last place pressed.
  VoidCallback? paste;

  /// Pick every note of the track.
  VoidCallback? selectAll;

  /// The chord's kind (a long press on "chord").
  VoidCallback? chordSettings;

  /// There is something to paste.
  bool Function()? canPaste;

  /// The roll that filled the callbacks in is gone.
  void release(Object owner) {
    if (!identical(_owner, owner)) return;
    _owner = null;
    paste = null;
    selectAll = null;
    chordSettings = null;
    canPaste = null;
  }

  Object? _owner;

  /// [owner] (a roll's state) is the one that acts now.
  void claim(Object owner) => _owner = owner;
}
