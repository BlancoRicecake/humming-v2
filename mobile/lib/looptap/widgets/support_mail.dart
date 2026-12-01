// "Contact us": a mail to support that already says which version and system
// it is about and, on the PC, where the record of failures is (ops-001). When
// no mail program opens, the address is copied and a note says so.
//
// Used by the settings window and by the sign-in screen (biz-002), where
// someone who cannot get in needs a way to reach us.
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../services/app_log.dart';
import '../theme/tokens.dart';

const String kSupportEmail = 'humtrack@gmail.com';

/// "1.0.14+48", or '' when the platform would not say.
Future<String> appVersionText() async {
  try {
    final info = await PackageInfo.fromPlatform();
    return '${info.version}+${info.buildNumber}';
  } catch (_) {
    return '';
  }
}

Future<void> openSupportMail(BuildContext context) async {
  final l = L10n.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final version = await appVersionText();
  final log = AppLog.instance.folder;
  final body = [
    l.settingsContactBody(version, '${Platform.operatingSystem} ${Platform.operatingSystemVersion}'),
    if (log != null) l.settingsContactLog('$log${Platform.pathSeparator}humtrack.log'),
  ].join('\n');
  final uri = Uri(
    scheme: 'mailto',
    path: kSupportEmail,
    query: 'subject=HumTrack&body=${Uri.encodeComponent(body)}',
  );
  // canLaunchUrl depends on the device's mail handler being declared and
  // set up, so the mail is tried, and when that fails the address is copied.
  var launched = false;
  try {
    launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    launched = false;
  }
  if (launched) return;
  await Clipboard.setData(const ClipboardData(text: kSupportEmail));
  messenger?.showSnackBar(
    SnackBar(
      backgroundColor: LT.surface2,
      content: Text(
        l.settingsContactCopied(kSupportEmail),
        style: LTType.inter(size: 13, color: LT.t1),
      ),
      duration: const Duration(seconds: 4),
    ),
  );
}
