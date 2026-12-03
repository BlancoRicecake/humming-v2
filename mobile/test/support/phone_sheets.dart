// ui-025 (PWO-06): a bare phone screen that opens one window (export,
// subscription, settings, a frame of the test's own), for the windows'
// tests.
// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/app.dart' show rootMessengerKey;
import 'package:humming/looptap/state/loop_store.dart';
import 'package:provider/provider.dart';

import 'long_l10n.dart';
import 'phone_editor.dart' show kPhone;

/// Pump a screen of [size] with [store] above it and call [open] with a
/// context under the navigator (as a press on a button of the screen would).
Future<void> openPhoneSheet(
  WidgetTester tester, {
  required LoopStore store,
  required void Function(BuildContext context) open,
  Size size = kPhone,
  EdgeInsets insets = EdgeInsets.zero,
  String locale = 'ko',
  bool long = false,
  double textScale = 1,
}) async {
  final host = await pumpPhoneHost(
    tester,
    store: store,
    size: size,
    insets: insets,
    locale: locale,
    long: long,
    textScale: textScale,
  );
  open(host);
  await tester.pumpAndSettle();
}

/// The bare screen alone: a context under its navigator. For a window that
/// never "settles" (a spinner): the test opens it and pumps by itself.
Future<BuildContext> pumpPhoneHost(
  WidgetTester tester, {
  required LoopStore store,
  Size size = kPhone,
  EdgeInsets insets = EdgeInsets.zero,
  String locale = 'ko',
  bool long = false,
  double textScale = 1,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  late BuildContext host;
  await tester.pumpWidget(
    ChangeNotifierProvider<LoopStore>.value(
      value: store,
      child: MaterialApp(
        // (a fresh app each time: a window left open by the last one is gone)
        key: UniqueKey(),
        scaffoldMessengerKey: rootMessengerKey,
        locale: Locale(locale),
        localizationsDelegates: long ? longL10nDelegates : L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
                padding: insets,
                viewPadding: insets,
              ),
              child: child!,
            ),
        home: Scaffold(
          body: Builder(
            builder: (context) {
              host = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    ),
  );
  return host;
}

/// The rect of the window's frame.
Rect phoneSheetRect(WidgetTester tester) => tester.getRect(find.byKey(const ValueKey('phone-sheet')));

/// Collect layout overflow reports in [into] for the rest of the test.
/// Call it in the test's body: the framework puts its own handler in when a
/// test starts, and that is the one to wrap (a real failure still reads as
/// itself). A failed expectation that quotes an overflow is not swallowed.
void collectOverflows(List<String> into) {
  final framework = FlutterError.onError;
  FlutterError.onError = (d) {
    if (d.exception is FlutterError && d.exceptionAsString().contains('overflowed')) {
      into.add(d.toString());
    } else {
      framework?.call(d);
    }
  };
  addTearDown(() => FlutterError.onError = framework);
}
