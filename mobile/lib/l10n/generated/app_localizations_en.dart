// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class L10nEn extends L10n {
  L10nEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'HumTrack';

  @override
  String get ok => 'OK';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get delete => 'Delete';

  @override
  String get rename => 'Rename';

  @override
  String get later => 'Later';

  @override
  String get retry => 'Retry';

  @override
  String get close => 'Close';

  @override
  String get done => 'Done';

  @override
  String get apply => 'Apply';

  @override
  String get use => 'Use';

  @override
  String get tabSongs => 'My Songs';

  @override
  String get tabCloud => 'Cloud';

  @override
  String get navStudio => 'STUDIO';

  @override
  String get navSongs => 'SONGS';

  @override
  String get navMixer => 'MIXER';

  @override
  String get actionUpgradeToPro => 'Upgrade to Pro';

  @override
  String get freeCloudHeadline => 'You don\'t have a Cloud yet';

  @override
  String freeCloudSub(int gb) {
    return 'Get ${gb}GB of Cloud with Pro\nto continue your songs on every device.';
  }

  @override
  String valueCloudStorage(int gb) {
    return '${gb}GB Cloud storage';
  }

  @override
  String get valueExportUnlimited => 'Unlimited export';

  @override
  String get valueAnalysisPriority => 'Priority analysis';

  @override
  String get valuePersistentVocal => 'Permanent backup';

  @override
  String get trialStartCta => 'Start 7-day free trial';

  @override
  String trialPriceFootnote(String price) {
    return '$price/month after trial';
  }

  @override
  String cloudUsageLabel(String used, String total) {
    return '$used of $total used';
  }

  @override
  String get projectActionUploadToCloud => 'Upload to Cloud';

  @override
  String get projectActionRefreshCloud => 'Update Cloud';

  @override
  String get projectActionDownloadFromCloud => 'Download to this device';

  @override
  String get projectActionDeleteFromCloud => 'Delete from Cloud only';

  @override
  String get projectActionDeleteFromCloudSub =>
      'Your local copy stays untouched';

  @override
  String get syncInProgress => 'Uploading to Cloud...';

  @override
  String get downloadInProgress => 'Downloading to this device...';

  @override
  String get syncFailed => 'Sync failed — tap to retry';

  @override
  String get settingsCloudHeader => 'My Cloud';

  @override
  String get settingsAutoSync => 'Auto sync';

  @override
  String get settingsAutoSyncDesc =>
      'Automatically upload changed songs to Cloud';

  @override
  String get menuLanguage => 'Language';

  @override
  String get languageScreenTitle => 'Language';

  @override
  String get languageSystemDefault => 'System default';

  @override
  String get languageSystemDefaultSub => 'Follow device setting';

  @override
  String get languageNameKorean => '한국어';

  @override
  String get languageNameEnglish => 'English';

  @override
  String get songsTitle => 'Songs';

  @override
  String get songsEmptyTitle => 'Start a new song';

  @override
  String get songsEmptySub =>
      'Hum it and we\'ll turn it into instruments — record and edit in one place';

  @override
  String get songsEmptyCta => 'Start';

  @override
  String get songsCardInCloud => 'On Cloud';

  @override
  String songsTrackCountChip(int count) {
    return '$count tracks';
  }

  @override
  String projectDurationLabel(int min, String sec) {
    return '${min}m ${sec}s';
  }

  @override
  String get agoJustNow => 'Just now';

  @override
  String agoMinutes(int n) {
    return '${n}m ago';
  }

  @override
  String agoHours(int n) {
    return '${n}h ago';
  }

  @override
  String agoDays(int n) {
    return '${n}d ago';
  }

  @override
  String get agoJustUploaded => 'Just uploaded';

  @override
  String agoMonthDay(int month, int day) {
    return '$month/$day';
  }

  @override
  String get agoJustEdited => 'Just edited';

  @override
  String agoSecondsAgo(int n) {
    return '${n}s ago';
  }

  @override
  String get accountTitle => 'Account';

  @override
  String get accountNotSignedIn => 'Not signed in';

  @override
  String accountProviderSuffix(String provider) {
    return '$provider account';
  }

  @override
  String get accountLinked => 'Account linked';

  @override
  String get accountSignInHint => 'Sign in to unlock billing and sync';

  @override
  String get accountSignIn => 'Sign in';

  @override
  String get subFreePlan => 'Free plan';

  @override
  String get subFreePlanSub => 'Export and unlimited songs unlock with Pro';

  @override
  String get subTrial => 'Free trial';

  @override
  String subTrialBillsOn(String date) {
    return 'Billing starts on $date';
  }

  @override
  String subTrialNDays(int days) {
    return '$days-day trial';
  }

  @override
  String get subActive => 'Humming Pro';

  @override
  String subActiveRenewsOn(String date) {
    return 'Renews on $date';
  }

  @override
  String get subActiveAllOn => 'All features unlocked';

  @override
  String get subCancelled => 'Pro · cancellation scheduled';

  @override
  String subCancelledValidUntil(String date) {
    return 'Active until $date';
  }

  @override
  String get subCancelledUntilExpiry => 'Active until expiry';

  @override
  String get subExpired => 'Subscription expired';

  @override
  String get subExpiredRestoreHint => 'Resubscribe to restore instantly';

  @override
  String get accountMenuManage => 'Manage subscription';

  @override
  String get accountMenuCloudRecover => 'Recover from Cloud';

  @override
  String get accountMenuCloudRecoverSub =>
      'Your songs are kept until you delete them';

  @override
  String get accountMenuLanguage => 'Language / 언어';

  @override
  String get accountMenuFaq => 'FAQ';

  @override
  String get accountMenuContact => 'Contact us';

  @override
  String get accountMenuTerms => 'Terms of Service';

  @override
  String get accountMenuPrivacy => 'Privacy Policy';

  @override
  String get accountMenuRefund => 'Refund Policy';

  @override
  String get devModeTitle => 'Developer mode';

  @override
  String get devSubscriptionLabel => 'Subscription state (debug build only)';

  @override
  String get devCloudMockLabel => 'Cloud mock data';

  @override
  String get accountDetailTitle => 'Account info';

  @override
  String get labelEmail => 'Email';

  @override
  String get labelSignInMethod => 'Sign-in method';

  @override
  String get labelAccountId => 'Account ID';

  @override
  String get withdrawHint =>
      'Deleting your account permanently removes your account data.\nIt does NOT cancel an App Store / Google Play subscription — cancel it in the store separately so you are not charged again.';

  @override
  String get withdrawCta => 'Delete account';

  @override
  String get withdrawConfirmTitle => 'Delete your account?';

  @override
  String get withdrawConfirmBody =>
      'Your account and all data will be permanently removed and cannot be recovered.';

  @override
  String get withdrawConfirmAction => 'Delete';

  @override
  String withdrawFailed(String err) {
    return 'Delete failed: $err';
  }

  @override
  String get withdrawCompleted => 'Account deleted';

  @override
  String get subScreenTitle => 'Subscription';

  @override
  String get subStatusActive => 'Humming Pro · Active';

  @override
  String subStatusActiveRenewsOn(String date) {
    return 'Renews automatically on $date';
  }

  @override
  String get subStatusActiveAutoOn => 'Auto-renew on';

  @override
  String subStatusTrialBillsOn(String date) {
    return 'Auto-charge on $date';
  }

  @override
  String subStatusTrialNDays(int days) {
    return '$days-day free trial';
  }

  @override
  String get subStatusCancelled => 'Cancellation scheduled';

  @override
  String subStatusCancelledUntil(String date) {
    return 'Pro active until $date';
  }

  @override
  String get subStatusExpiredBody =>
      'Resubscribe and Pro features come back instantly';

  @override
  String get subStatusAnonymous => 'No subscription';

  @override
  String get subStatusAnonymousBody => 'Sign in first to start billing';

  @override
  String get subCurrentEntitlements => 'Current entitlements';

  @override
  String get subFeatureCloudSync => 'Unlimited songs';

  @override
  String get subFeatureExport => 'Unlimited export (WAV / MIDI)';

  @override
  String get subFeatureVocalBackup => 'Stems export';

  @override
  String get subFeaturePriority => 'MIDI export';

  @override
  String subStoreNoticeActive(String store) {
    return 'Payment info, cancellation and refunds are managed in $store subscription settings.';
  }

  @override
  String subStoreNoticeCancelled(String store) {
    return 'All features stay on until expiry.\nReactivate from $store subscription settings.';
  }

  @override
  String get subResubCta => 'Resubscribe to Pro';

  @override
  String get subResubHint =>
      'Your songs stay on this device — resubscribe to export again';

  @override
  String get subStartCta => 'Subscribe';

  @override
  String get subCancelConfirmTitle => 'Cancel subscription?';

  @override
  String get subCancelConfirmBody => 'All Pro features stay on until expiry.';

  @override
  String get subCancelConfirmAction => 'Cancel subscription';

  @override
  String get paywallHeadlineExport => 'Pro is required to export';

  @override
  String get paywallHeadlineSync => 'Pro for unlimited songs';

  @override
  String get paywallHeadlineBackup => 'Stems export';

  @override
  String get paywallHeadlineDefault => 'Humming Pro';

  @override
  String get paywallSubExport => 'Save and share as WAV · MIDI';

  @override
  String get paywallSubSync => 'No free-plan song limit';

  @override
  String get paywallSubBackup => 'Separate WAV per track';

  @override
  String get paywallSubDefault => 'Unlimited songs · WAV / MIDI / stems export';

  @override
  String get looptapPaywallTriggerExport =>
      'Export is a Pro feature — subscribe to download MIDI / audio.';

  @override
  String get looptapPaywallTriggerSongQuota =>
      'You\'ve reached the free plan\'s song limit. Pro unlocks unlimited songs.';

  @override
  String get paywallFeatureCloudTitle => 'Unlimited songs';

  @override
  String get paywallFeatureCloudSub => 'Free plan keeps 4';

  @override
  String get paywallFeatureBackupTitle => 'MIDI export';

  @override
  String get paywallFeatureBackupSub => '.mid that opens in any DAW';

  @override
  String get paywallFeatureExportTitle => 'Unlimited export';

  @override
  String get paywallFeatureExportSub => 'WAV · MIDI · stems';

  @override
  String get paywallFeaturePriorityTitle => 'Stems export';

  @override
  String get paywallFeaturePrioritySub => 'Separate WAV per track';

  @override
  String get paywallPlanYearly => 'Yearly';

  @override
  String paywallPlanYearlyPrice(String price) {
    return '$price / year';
  }

  @override
  String paywallPlanYearlyHint(String monthly) {
    return '$monthly/mo equivalent';
  }

  @override
  String get paywallPlanMonthly => 'Monthly';

  @override
  String paywallPlanMonthlyPrice(String price) {
    return '$price / month';
  }

  @override
  String get paywallPlanMonthlyHint => 'Cancel anytime';

  @override
  String get paywallCtaProcessing => 'Processing…';

  @override
  String paywallCtaStartTrial(int days) {
    return 'Start with $days-day free trial';
  }

  @override
  String get paywallFooterTrial =>
      'We\'ll remind you before trial ends · cancel anytime';

  @override
  String get paywallRestoreLink => 'Restore purchases';

  @override
  String get loginTitle => 'Sign in';

  @override
  String get loginSub => 'Used for Pro subscription and restoring purchases';

  @override
  String get loginFailedTitle => 'Sign-in failed';

  @override
  String get loginTermsPrefix => 'I have read and agree to HumTrack ';

  @override
  String get loginTermsBetween => ' and ';

  @override
  String get loginTermsSuffix => '.';

  @override
  String get loginTermsLinkTerms => 'Terms of Service';

  @override
  String get loginTermsLinkPrivacy => 'Privacy Policy';

  @override
  String get appleSignInCta => 'Continue with Apple';

  @override
  String get googleSignInCta => 'Continue with Google';

  @override
  String get logoutConfirmTitle => 'Sign out?';

  @override
  String get logoutConfirmBody => 'Songs on this device stay where they are.';

  @override
  String get logoutCta => 'Sign out';

  @override
  String get restoreOkTitle => 'Restored';

  @override
  String get restoreEmptyTitle => 'Nothing to restore';

  @override
  String get restoreOkBody => 'Pro features are back.';

  @override
  String get restoreEmptyBody =>
      'Check that you signed in with the account that subscribed.';

  @override
  String get projectOptionUploadProBadge => 'Pro required';

  @override
  String projectOptionRefreshSyncedAt(String ago) {
    return 'Synced $ago';
  }

  @override
  String get projectOptionOpen => 'Open';

  @override
  String get projectOptionRename => 'Rename';

  @override
  String get projectOptionDuplicate => 'Duplicate';

  @override
  String get projectOptionExport => 'Export';

  @override
  String get projectOptionExportSub => 'WAV · MIDI';

  @override
  String get projectOptionDelete => 'Delete';

  @override
  String get projectOptionDeleteSub => 'Cannot be undone';

  @override
  String projectUploadedToast(String title) {
    return '$title — uploaded to Cloud';
  }

  @override
  String projectHeaderMeta(int count, String dur, String ago) {
    return '$count tracks · $dur · $ago';
  }

  @override
  String projectDeleteTitle(String title) {
    return 'Delete \"$title\"';
  }

  @override
  String get projectDeleteBody =>
      'The local file will be permanently deleted. This cannot be undone.';

  @override
  String get cloudFreeImageHeadline => 'You don\'t have a Cloud yet';

  @override
  String get cloudFreeImageSub =>
      'Get 5GB of Cloud with Pro\nto continue your songs on every device.';

  @override
  String get cloudValueBackupTitle => 'Permanent backup';

  @override
  String get cloudValueBackupSub => 'Safe through device changes and loss';

  @override
  String get cloudValueAutoSyncTitle => 'Auto continue';

  @override
  String get cloudValueAutoSyncSub => 'Just sign in on another device';

  @override
  String get cloudValueExportTitle => 'Unlimited export';

  @override
  String get cloudValueExportSub => 'WAV · MIDI · stems';

  @override
  String cloudUpgradeFootnote(int days, String price) {
    return '$days-day free trial · then $price/mo';
  }

  @override
  String get cloudProEmptyTitle => 'Cloud is empty';

  @override
  String get cloudProEmptySub =>
      'Open the ⋯ menu of a song in My Songs\nand tap \"Upload to Cloud\".';

  @override
  String get cloudGoToLocalTab => 'Go to My Songs';

  @override
  String get cloudGraceTitle => 'Pro has expired';

  @override
  String get cloudGraceBody =>
      'Your data is preserved. Download anytime — and resubscribe to turn sync back on.';

  @override
  String get cloudGraceEmpty => 'Cloud is empty';

  @override
  String get cloudUsageInUse => 'used';

  @override
  String get cloudUsageStored => 'stored';

  @override
  String get cloudUsageReadOnly => 'Read-only';

  @override
  String cloudUsageCount(int n) {
    return '$n songs stored';
  }

  @override
  String cloudUsageCountStored(int n) {
    return '$n songs';
  }

  @override
  String get cloudCardThisDevice => 'This device';

  @override
  String get cloudCardDownload => 'Download';

  @override
  String cloudOptionsSubtitle(String uploadedAt, String size) {
    return '☁ Cloud · uploaded $uploadedAt · $size';
  }

  @override
  String get cloudOptionsDownloadAgain => 'Download again';

  @override
  String get cloudOptionsDownload => 'Download to this device';

  @override
  String settingsCloudPercentUsed(int pct) {
    return '$pct% used';
  }

  @override
  String settingsCloudFree(String free) {
    return '$free free';
  }

  @override
  String get settingsCloudUsageDetail => 'Usage details';

  @override
  String get settingsCloudUsageDetailLink => 'Usage details →';

  @override
  String get syncProgressUpload => 'Uploading to Cloud';

  @override
  String get syncProgressDownload => 'Downloading';

  @override
  String get comingSoonFeature => 'Feature';

  @override
  String comingSoonToast(String label) {
    return '$label — coming soon';
  }

  @override
  String get proWelcomeTitle => 'Cloud is on';

  @override
  String get proWelcomeBody => 'Pick up your songs anywhere.';

  @override
  String get proWelcomeBadgeLabel => 'My Cloud';

  @override
  String get proWelcomeStep1Prefix => 'From My Songs ⋯ menu, tap ';

  @override
  String get proWelcomeStep1Bold => 'Upload to Cloud';

  @override
  String get proWelcomeStep2 =>
      'Sign in on another device — Cloud shows up automatically';

  @override
  String get proWelcomeStep3 => 'Work freely from either side';

  @override
  String get proWelcomeCta => 'Explore Cloud';

  @override
  String get recPermDenied =>
      'Microphone access is required. Please allow it again.';

  @override
  String get recPermPermanentlyDenied =>
      'Enable Microphone access from Settings > Privacy.';

  @override
  String get recPermRestricted =>
      'Microphone is restricted on this device, so recording is unavailable.';

  @override
  String get recPermChecking => 'Checking microphone permission…';

  @override
  String get recPermRequest => 'Request permission';

  @override
  String get recPermOpenSettings => 'Open Settings';

  @override
  String recScreenTitle(String role) {
    return '$role recording';
  }

  @override
  String recRecordingTitle(String role) {
    return 'Recording · $role';
  }

  @override
  String get recHumOrSing => 'Hum or sing';

  @override
  String get recReadyHint => 'Tap the button when ready';

  @override
  String get recTapToStop => 'Tap to stop';

  @override
  String get recTapToStart => 'Tap to start';

  @override
  String get faqTitle => 'FAQ';

  @override
  String get faq1Q => 'How much can I do for free?';

  @override
  String get faq1A =>
      'Record → analyze → edit — all available for free. The free plan keeps up to 4 songs; unlimited songs and WAV · MIDI · stems export unlock with Pro.';

  @override
  String get faq2Q => 'What instruments are available?';

  @override
  String get faq2A =>
      'Piano · Synth · Acoustic guitar · Electric guitar · Bass · Drums and your original vocal — switch instantly by tapping a card.';

  @override
  String get faq3Q => 'Who can hear my voice?';

  @override
  String get faq3A =>
      'Everything is processed on your device. Only the audio needed for humming analysis is sent to the server and it is not stored.';

  @override
  String get faq4Q => 'What happens to my songs if I cancel?';

  @override
  String get faq4A =>
      'Your songs stay on this device and remain editable. New exports and unlimited songs pause, and resubscribing restores them instantly.';

  @override
  String get faq5Q => 'Can I get a refund?';

  @override
  String get faq5A =>
      'Payments follow the app marketplace policy. Please request refunds through the store directly.';

  @override
  String get contactTitle => 'Contact us';

  @override
  String get contactHeadline => 'How can we help?';

  @override
  String get contactSub =>
      'Most answers are in the FAQ. Otherwise, reach us below.';

  @override
  String get contactEmail => 'Email';

  @override
  String get contactBug => 'Report a bug';

  @override
  String get contactBugSub => 'Repro steps help a ton';

  @override
  String get contactFeature => 'Feature request';

  @override
  String get contactFeatureSub => 'Tell us what you\'d love to see';

  @override
  String get termsTitle => 'Terms of Service';

  @override
  String get privacyTitle => 'Privacy Policy';

  @override
  String get refundScreenTitle => 'Refund Policy';

  @override
  String legalEffectiveDate(String date) {
    return 'Effective: $date';
  }

  @override
  String legalLastUpdated(String date) {
    return 'Last updated: $date';
  }

  @override
  String get cloudDownloadTitle => 'Recover from Cloud';

  @override
  String get cloudDownloadBanner =>
      'While your subscription is expired, new uploads / sync are locked. Your previous songs remain — download or delete them anytime.';

  @override
  String get cloudDownloadCta => 'Download';

  @override
  String get cloudDownloadActionLabel => 'Download';

  @override
  String get cloudRenameLabel => 'Rename on Cloud';

  @override
  String get editHeaderDone => 'Done';

  @override
  String get editTrackInfoLabel => 'TRACK INFO';

  @override
  String get editConverting => 'Converting…';

  @override
  String editRecLabelRecord(String role) {
    return 'Record $role';
  }

  @override
  String editRecLabelReRecord(String role) {
    return 'Re-record $role';
  }

  @override
  String get editMicPermNeededTitle => 'Microphone permission needed';

  @override
  String get editMicPermNeededBody =>
      'Allow HumTrack microphone access in iPad Settings → Privacy → Microphone.';

  @override
  String get editMicPermLabel => 'Microphone permission required';

  @override
  String get editOpenSettings => 'Open Settings';

  @override
  String get editPlayNoActiveTrack => 'No active track (tap sidebar)';

  @override
  String get editPlayRecordFirst => 'Record first';

  @override
  String editPlayFailed(String err) {
    return 'Playback failed: $err';
  }

  @override
  String get editOriginalPlayFailed => 'Original playback failed';

  @override
  String get editSplitNotPossible => 'Cannot split at this position';

  @override
  String editTrackDeleteTitle(String role) {
    return 'Delete $role track';
  }

  @override
  String get editTrackDeleteBody => 'All recordings and notes will be deleted.';

  @override
  String get editChunkVolumeTitle => 'Chunk volume';

  @override
  String get editNoteVolumeTitle => 'Note volume';

  @override
  String get editTransportOriginal => 'Original';

  @override
  String get editSaveSaving => 'Saving...';

  @override
  String get editSaveJust => 'Just saved';

  @override
  String editSaveAt(String time) {
    return 'Saved at $time';
  }

  @override
  String get ctxActionPitch => 'Pitch';

  @override
  String get ctxActionChord => 'Chord';

  @override
  String get ctxActionUnchord => 'Unchord';

  @override
  String get ctxActionVolume => 'Volume';

  @override
  String get ctxActionDelete => 'Delete';

  @override
  String get ctxActionSplit => 'Split';

  @override
  String get ctxActionCopy => 'Copy';

  @override
  String get ctxActionRerecord => 'Re-record';

  @override
  String get ctxActionLoop => 'Loop';

  @override
  String get ctxActionUnloop => 'Unloop';

  @override
  String get ctxActionMute => 'Mute';

  @override
  String get ctxActionUnmute => 'Unmute';

  @override
  String get ctxActionBassPlace => 'Place bass';

  @override
  String get ctxActionBassUnplace => 'Unplace bass';

  @override
  String get timelineLoop => 'LOOP';

  @override
  String get timelineRerecord => 'Re-record';

  @override
  String get timelineRecordStart => 'Record';

  @override
  String get timelinePitchAssist => 'Pitch assist';

  @override
  String get timelineRecCompleteVocal => 'Recording done — use vocal?';

  @override
  String timelineRecCompleteNotes(int n) {
    return 'Recording done — use $n notes?';
  }

  @override
  String get timelineRecCompleteGeneric => 'Recording done — use it?';

  @override
  String get pendingRecTitle => 'Recording done';

  @override
  String get pendingAnalyzing => 'Analyzing…';

  @override
  String pendingVocalUseQ(String sec) {
    return 'Use this ${sec}s vocal?';
  }

  @override
  String pendingNotesUseQ(String sec, int n) {
    return '${sec}s · use $n notes?';
  }

  @override
  String get pendingPreview => 'Preview';

  @override
  String get pendingStop => 'Stop';

  @override
  String get addTrackTitle => 'Add track';

  @override
  String get addTrackPiano => 'Piano';

  @override
  String get addTrackAcousticGuitar => 'Acoustic guitar';

  @override
  String get addTrackElectricGuitar => 'Electric guitar';

  @override
  String get addTrackSynth => 'Synth';

  @override
  String get addTrackOrgan => 'Organ';

  @override
  String get addTrackStrings => 'Strings';

  @override
  String get addTrackBassGuitar => 'Bass guitar';

  @override
  String get addTrackSynthBass => 'Synth bass';

  @override
  String get addTrackDrumKit => 'Drum kit';

  @override
  String get addTrackVocal => 'Original vocal';

  @override
  String get addTrackVocalSub => 'Original take';

  @override
  String get anchorKeyTitle => 'Set project key';

  @override
  String get anchorKeySub =>
      'All tracks will align to this key. Pick the right one.';

  @override
  String get anchorKeyTagDetected => 'Detected';

  @override
  String get anchorKeyTagRelative => 'Relative';

  @override
  String get anchorKeyTagCandidate => 'Candidate';

  @override
  String get scaleMajor => 'Major';

  @override
  String get scaleMinor => 'Minor';

  @override
  String instrumentPickerTitle(String role) {
    return 'Instrument · $role';
  }

  @override
  String get instrumentPickerVocalOnly => 'Original vocal track';

  @override
  String get chordModeTitle => 'Chord mode';

  @override
  String get chordModeSub => 'Auto-chord single notes';

  @override
  String get chordModeMono => 'Mono';

  @override
  String get chordModeChord => 'Chord';

  @override
  String get keyPickerTitle => 'Key';

  @override
  String get keyPickerSub => 'Auto = recommended key';

  @override
  String get keyPickerAuto => 'Auto (recommended)';

  @override
  String get keyPickerMainRole =>
      'Main key reference track (all tracks follow)';

  @override
  String get keyPickerMajor => 'Major';

  @override
  String get keyPickerMinor => 'Minor';

  @override
  String get keyAuto => 'AUTO';

  @override
  String get keyManual => 'Manual';

  @override
  String noteWheelTitle(int idx) {
    return 'Note · #$idx';
  }

  @override
  String get noteWheelRecommended => 'Recommended';

  @override
  String get noteWheelOriginal => 'Original';

  @override
  String get noteWheelOriginalHint => 'Original = as sung';

  @override
  String get chordPickerTitle => 'Chord';

  @override
  String get chordPickerScopeChunk => 'Chunk';

  @override
  String get chordPickerScopeRoot => 'Root';

  @override
  String chordPickerSummary(
    String scope,
    String root,
    String keyPart,
    String chordPart,
  ) {
    return '$scope: $root$keyPart$chordPart';
  }

  @override
  String chordPickerKeyPart(String label) {
    return ' · Key: $label';
  }

  @override
  String get chordPickerNoKey => ' (no key)';

  @override
  String get chordPickerCurrent => ' · current chord';

  @override
  String get chordPickerMono => 'Mono';

  @override
  String get chordPickerMonoSub => 'Single note (unchord)';

  @override
  String exportTitle(String title) {
    return 'Export · $title';
  }

  @override
  String get exportCloudSaveLabel => 'Save to Cloud';

  @override
  String get exportCloudSaveTitle => 'Save project';

  @override
  String get exportCloudSaveSub => 'Cloud sync · always editable';

  @override
  String get exportMidiTitle => 'Export MIDI';

  @override
  String get exportMidiSub => '.mid';

  @override
  String get exportAudioTitle => 'Export audio';

  @override
  String get exportAudioSub => '.wav · mix render';

  @override
  String get exportShareLabel => 'Share';

  @override
  String get exportShareSub => 'Link · Instagram · TikTok';

  @override
  String exportFailed(String err) {
    return 'Export failed: $err';
  }

  @override
  String get metronomeTitle => 'Metronome';

  @override
  String get metronomeOn => 'Start metronome';

  @override
  String get metronomeOff => 'Stop metronome';

  @override
  String get metronomeNote =>
      'BPM applies to the whole project. The Quantize grid also uses this BPM.';

  @override
  String metronomeBeatSec(String sec) {
    return '1 beat = ${sec}s';
  }

  @override
  String get tempoVerySlow => 'Slow ballad';

  @override
  String get tempoBallad => 'Ballad';

  @override
  String get tempoMidPop => 'Pop / mid';

  @override
  String get tempoDance => 'Dance / upbeat';

  @override
  String get tempoFast => 'Fast';

  @override
  String get tempoVeryFast => 'Very fast';

  @override
  String get quantizeTitle => 'Quantize';

  @override
  String get quantizeBpmHint =>
      'BPM is a project-wide setting; adjust from the metronome button in the transport.';

  @override
  String get quantizeGridLabel => 'Grid';

  @override
  String quantizeGridDetail(int n) {
    return '$n per beat';
  }

  @override
  String get quantizeStrength => 'Strength';

  @override
  String get quantizeStrengthMin => '0%: original timing';

  @override
  String get quantizeStrengthMax => '100%: perfect align';

  @override
  String get quantizeFooter =>
      'When tracks drift slightly, aligning to the same BPM/grid resyncs them automatically.';

  @override
  String get quantizeOff => 'off';

  @override
  String quantizeSummary(int grid, int pct, int bpm) {
    return '1/$grid · $pct% · BPM $bpm';
  }

  @override
  String get cardInstrumentLabel => 'INSTRUMENT';

  @override
  String get cardInstrumentFallback => 'Instrument';

  @override
  String get helpInstrumentBody =>
      'Choose how this track sounds. The detected pitches play back through a SoundFont preset.';

  @override
  String get cardKeyLabel => 'KEY';

  @override
  String get helpKeyBody =>
      'The tonic (C, D…) and mode (major/minor) of the song. AUTO = inferred from analysis. Tap to set manually. Confidence = how sure the estimate is (0–1).';

  @override
  String get keyAnalysisPending => 'Pending analysis';

  @override
  String keyConfidence(String conf, String tier) {
    return 'Confidence $conf$tier';
  }

  @override
  String get cardAssistLabel => 'Pitch assist';

  @override
  String get helpAssistBody =>
      'Slightly off-key notes are pulled to the nearest in-key pitch. \"Corrected\" = number actually moved.';

  @override
  String get assistCorrected => 'Corrected';

  @override
  String get assistDesc => 'Tidy out-of-key notes';

  @override
  String get cardQuantizeLabel => 'Quantize';

  @override
  String get helpQuantizeBody =>
      'When tracks drift slightly, aligning them to the same BPM/grid resyncs everything. The original timing is preserved — toggle off to restore it.';

  @override
  String get conflictTitle => 'Both sides changed';

  @override
  String conflictSub(String title) {
    return '$title · changed locally and in Cloud';
  }

  @override
  String get conflictLocalHeader => '📱 Local (this device)';

  @override
  String get conflictCloudHeader => '☁ Cloud (other side)';

  @override
  String conflictTrackInfo(int count, String size) {
    return '$count tracks · $size';
  }

  @override
  String get conflictKeepBoth => 'Keep both (as copies)';

  @override
  String get conflictBadgeRecommended => 'Recommended';

  @override
  String get conflictOverwriteCloud => 'Overwrite Cloud with this device';

  @override
  String get conflictPullFromCloud => 'Pull Cloud to this device';

  @override
  String get authErrDisabled => 'Auth disabled (Supabase keys not set)';

  @override
  String get authErrIdentityBlockedGeneric =>
      'This email is already signed up with a different method.\nPlease sign in with the original method.';

  @override
  String authErrIdentityBlockedSpecific(String providers) {
    return 'This email is already signed up with $providers.\nPlease sign in with $providers.';
  }

  @override
  String get authErrGoogleNoIdToken =>
      'Google: idToken missing (check serverClientId / iOS client config)';

  @override
  String authErrAppleCode(String code, String message) {
    return 'Apple $code: $message';
  }

  @override
  String authErrGeneric(String provider, String raw) {
    return '$provider: $raw';
  }

  @override
  String get authProviderKakao => 'Kakao';

  @override
  String get authProviderNaver => 'Naver';

  @override
  String get accountErrNoSession => 'No active session. Please try again.';

  @override
  String accountErrServerDelete(int status, String detail) {
    return 'Server delete failed ($status)$detail';
  }

  @override
  String get payTitle => 'HumTrack Pro';

  @override
  String payBenefits(int n) {
    return 'Unlimited songs (free plan keeps $n) · WAV / MIDI / stems export.';
  }

  @override
  String payLapsedTrial(String date) {
    return 'Your free trial ended on $date. Subscribe to keep going.';
  }

  @override
  String payLapsedSub(String date) {
    return 'Your subscription ended on $date. Resubscribe to pick up where you left off.';
  }

  @override
  String get payPlanYearly => 'Yearly';

  @override
  String get payPlanMonthly => 'Monthly';

  @override
  String payPerMonthEquiv(String price) {
    return '$price / month';
  }

  @override
  String get payBilledMonthly => 'Billed every month';

  @override
  String get payPeriodYear => 'year';

  @override
  String get payPeriodMonth => 'month';

  @override
  String payPerPeriod(String period) {
    return ' / $period';
  }

  @override
  String payDisclosureTrial(int days, String price, String period) {
    return '$days-day free trial for new subscribers, then $price per $period. Auto-renews until canceled. Cancel anytime in Settings at least 24 hours before renewal.';
  }

  @override
  String payDisclosureNoTrial(String price, String period) {
    return '$price per $period. Auto-renews until canceled. Cancel anytime in Settings at least 24 hours before renewal.';
  }

  @override
  String get paySubscribe => 'Subscribe';

  @override
  String get payPendingButton => 'Waiting for approval…';

  @override
  String get payDesktopInfo =>
      'Subscribe to Pro in the HumTrack phone app, then sign in here with the same account. This desktop app does not process purchases. Your subscription is checked with the server.';

  @override
  String get payDesktopRefresh => 'Check account Pro status';

  @override
  String get payRestore => 'Restore purchases';

  @override
  String get payStoreUnavailable => 'Store unavailable';

  @override
  String get payStoreUnavailableDevice => 'Store unavailable on this device.';

  @override
  String get payAccountProOnly =>
      'Subscriptions can\'t be bought in this version. Sign in with the account you subscribed with on the App Store or Google Play and Pro applies automatically.';

  @override
  String get payPurchaseFailed =>
      'Could not complete purchase. Please try again.';

  @override
  String get payPendingApproval =>
      'Waiting for approval. Pro will activate once the store confirms the payment.';

  @override
  String get payVerifyFailed =>
      'Payment received — activating Pro. If it doesn\'t appear, use Restore purchases.';

  @override
  String get paySignInRequired => 'Sign in to subscribe.';

  @override
  String get payRestoreDone => 'Pro restored. Welcome back!';

  @override
  String get payRestoreAlready => 'You are already Pro.';

  @override
  String get payRestoreEmpty =>
      'No active subscription found for this account. Check that you signed in with the account that subscribed.';

  @override
  String get payRestoreError =>
      'Could not restore purchases. Check your connection and try again.';

  @override
  String get acctTitle => 'My page';

  @override
  String get acctSignedIn => 'Signed in';

  @override
  String acctSignedInWith(String provider) {
    return 'Signed in · $provider';
  }

  @override
  String get acctProActive => 'HumTrack Pro · active';

  @override
  String get acctProBenefits => 'Unlimited songs · WAV / MIDI / stems export';

  @override
  String acctProUntil(String date) {
    return 'Until $date';
  }

  @override
  String get acctUpgrade => 'Upgrade to Pro';

  @override
  String get acctSignOut => 'Sign out';

  @override
  String get acctSignInTitle => 'Sign in to HumTrack';

  @override
  String get acctSignInSub =>
      'Sign in to subscribe to Pro and restore purchases.';

  @override
  String get acctSignInWithEmail => 'Sign in with email';

  @override
  String get acctEmailHint => 'Email';

  @override
  String get acctPasswordHint => 'Password';

  @override
  String get acctEnterEmailPassword => 'Enter your email and password.';

  @override
  String get acctSigningIn => 'Signing in…';

  @override
  String get acctSignIn => 'Sign in';

  @override
  String get acctDeleteNotSignedIn => 'Not signed in.';

  @override
  String acctDeleteRejected(int code) {
    return 'Delete failed ($code)';
  }

  @override
  String get acctDeleteNetwork =>
      'Network error. Check your connection and try again.';

  @override
  String get authNotConfigured => 'Sign-in is not configured in this build.';

  @override
  String get authFailedGeneric => 'Sign-in failed. Please try again.';

  @override
  String get authUnavailable => 'Sign-in is not available right now.';

  @override
  String get authGoogleNoIdToken =>
      'Google sign-in did not return an ID token. Try again, or use Apple sign-in.';

  @override
  String authAppleFailed(String code, String message) {
    return 'Apple sign-in failed ($code). $message';
  }

  @override
  String authProviderFailed(String provider) {
    return 'Could not sign in with $provider. Please try again.';
  }

  @override
  String get authSessionExpired => 'Session expired. Please sign in again.';

  @override
  String get ltCardMore => 'More';

  @override
  String get ltSettingsDeleteAccount => 'Delete account';

  @override
  String get ltSettingsDeleteAccountConfirmTitle => 'Delete account?';

  @override
  String get ltSettingsDeleteAccountConfirmBody =>
      'Your account and all data will be permanently removed. This cannot be undone.';

  @override
  String ltSettingsDeleteAccountFailed(String err) {
    return 'Delete failed: $err';
  }

  @override
  String get ltSettingsDeleteAccountPending =>
      'Your deletion request was accepted. You are signed out; server data deletion will continue in the background. Music saved on this device is kept.';

  @override
  String get ltSettingsDeleteAccountDone => 'Account deleted.';

  @override
  String ltExportTitle(String title) {
    return 'Export \"$title\"';
  }

  @override
  String ltExportMeta(int count, int bars, int bpm) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sections',
      one: '1 section',
    );
    return '$_temp0 · $bars bars · $bpm BPM';
  }

  @override
  String get ltExportMidiTitle => 'MIDI file';

  @override
  String get ltExportMidiSub => 'Whole song · piano · bass · drums (ch10)';

  @override
  String get ltExportWavTitle => 'Audio (WAV)';

  @override
  String get ltExportWavSub => 'Full song, rendered mix';

  @override
  String get ltExportStemsTitle => 'Stems';

  @override
  String get ltExportStemsSub => 'Separate WAV per track';

  @override
  String get ltExportNewVariation => 'Another variation';

  @override
  String get ltExportNewVariationSub =>
      'Re-roll note chance and velocity variation (undoable)';

  @override
  String get ltExportNewVariationDone => 'New variation ready';

  @override
  String get ltExportMidiAllNotes => 'MIDI: include all notes (ignore chance)';

  @override
  String get ltExportShareTitle => 'Share';

  @override
  String get ltExportShareSub => 'Send to another app';

  @override
  String get ltExportScopeLabel => 'What to export';

  @override
  String get ltExportScopeAll => 'Whole song';

  @override
  String ltExportSaved(String filename) {
    return 'Saved $filename';
  }

  @override
  String ltExportVocalSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count older-format vocals weren\'t included in the mix',
      one: '1 older-format vocal wasn\'t included in the mix',
    );
    return '$_temp0';
  }

  @override
  String get ltExportFailed => 'File export failed.';

  @override
  String get ltExportFooter =>
      'Sections render in order (with their repeats). MIDI opens in any DAW. WAV & stems are audio rendered through the SoundFont.';

  @override
  String get ltSettingsTitle => 'Settings';

  @override
  String get ltSettingsMetronome => 'Metronome click';

  @override
  String get ltSettingsMetronomeSub => 'Play a click while recording';

  @override
  String get ltSettingsHaptics => 'Haptics';

  @override
  String get ltSettingsHapticsSub => 'Buzz on pad hits';

  @override
  String get ltSettingsAnalytics => 'Anonymous usage analytics';

  @override
  String get ltSettingsAnalyticsSub =>
      'Allow Clarity and Firebase analytics for product improvement';

  @override
  String get ltSettingsVocalSync => 'Vocal sync';

  @override
  String get ltSettingsVocalSyncSub =>
      'Increase if the take lands late; decrease if early';

  @override
  String get ltSettingsAbout => 'About';

  @override
  String get ltSettingsAboutSub => 'HumTrack · v0.4';

  @override
  String get ltSettingsLegalSection => 'Legal & Policies';

  @override
  String get ltSettingsOpenSource => 'Open-source licenses';

  @override
  String get ltSettingsContact => 'Contact support';

  @override
  String get ltSongsTagline => 'Tap-to-make beats';

  @override
  String get ltSongsNewSong => 'New song';

  @override
  String get ltSongsNewCard => 'Start a new loop';

  @override
  String ltSongCardMeta(String key, String scale, int bpm, int bars) {
    return '$key $scale · $bpm BPM · $bars bars';
  }

  @override
  String get ltScalePenta => 'Penta';

  @override
  String get ltScaleDorian => 'Dorian';

  @override
  String get ltKeySheetTitle => 'Key & scale';

  @override
  String get ltKeyRoot => 'Root';

  @override
  String get ltKeyScale => 'Scale';

  @override
  String get ltKeyHint =>
      'Only in-key notes show on the pads — you can\'t play a wrong note.';

  @override
  String get ltMixerTitle => 'Mixer';

  @override
  String ltInstrumentSheetTitle(String track) {
    return '$track instrument';
  }

  @override
  String get ltInstrumentFavorites => 'Favorites';

  @override
  String get ltInstrumentFavoriteAdd => 'Add to favorites';

  @override
  String get ltInstrumentFavoriteRemove => 'Remove from favorites';

  @override
  String get ltInstrumentCloudSounds => 'Cloud sounds';

  @override
  String get ltTransportCountIn => 'Count-in';

  @override
  String get ltTransportLoopAlwaysOn => 'Loop (always on)';

  @override
  String get ltTransportClearTrack => 'Clear track';

  @override
  String get ltTransportSwing => 'Swing';

  @override
  String get ltTransportSetBpm => 'Set BPM';

  @override
  String get ltSectionsLabel => 'Song';

  @override
  String get ltSectionPlaySong => 'Play song';

  @override
  String get ltSectionStopSong => 'Stop song';

  @override
  String get ltArrangeAddTrack => 'Track';

  @override
  String get ltEditorBack => 'Back';

  @override
  String get ltEditorUndo => 'Undo';

  @override
  String get ltEditorRedo => 'Redo';

  @override
  String get ltEditorSaved => 'Saved';

  @override
  String get ltEditorUnsaved => 'Unsaved';

  @override
  String ltEditorSectionMenuTitle(String name) {
    return 'Section $name';
  }

  @override
  String get ltEditorMoveLeft => 'Move left';

  @override
  String get ltEditorMoveRight => 'Move right';

  @override
  String get ltEditorTrackCleared => 'Track cleared';

  @override
  String get ltEditorLaneFull =>
      'Lane is full — the new take starts at the beginning (overlapping)';

  @override
  String get ltEditorSoundDownloadFailed =>
      'Couldn\'t download the sound — check your connection';

  @override
  String ltEditorSoundDownloadAsk(String name) {
    return 'Download the sound $name used here? Until then it plays with a basic instrument.';
  }

  @override
  String ltEditorSoundDownloadAskSized(String name, String size) {
    return 'Download the sound $name used here? It is $size; until then it plays with a basic instrument.';
  }

  @override
  String get ltEditorSoundDownloadNow => 'Download';

  @override
  String get ltEditorSoundReady => 'Instrument ready';

  @override
  String get ltEditorAutotuneTitle => 'Autotune';

  @override
  String ltEditorAutotuneSub(String key, String scale) {
    return 'Snaps your vocal to $key $scale. The original take is kept.';
  }

  @override
  String get ltEditorAutotuneNatural => 'Natural';

  @override
  String get ltEditorAutotuneNaturalSub =>
      'Gentle correction, keeps your style';

  @override
  String get ltEditorAutotuneStrong => 'Strong';

  @override
  String get ltEditorAutotuneStrongSub => 'Hard snap — the classic effect';

  @override
  String get ltEditorAutotuneFailed => 'Autotune needs a connection';

  @override
  String ltEditorAutotuneProgress(int done, int total) {
    return 'Tuning take $done of $total';
  }

  @override
  String ltEditorHumAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Added $count notes from your hum',
      one: 'Added 1 note from your hum',
    );
    return '$_temp0';
  }

  @override
  String get ltEditorHumErrTooLong => 'Recording too long';

  @override
  String get ltEditorHumErrBusy => 'Server busy, try again shortly';

  @override
  String get ltEditorHumErrWaking =>
      'Could not reach the server. Check your internet connection and try again.';

  @override
  String get ltEditorHumErrGeneric => 'Couldn\'t convert your hum';

  @override
  String get ltEditorHumErrNoNotes => 'No notes detected — try humming louder';

  @override
  String get ltEditorModePads => 'Pads';

  @override
  String get ltEditorModeGrid => 'Grid';

  @override
  String get ltEditorPowerChord => 'Power';

  @override
  String get ltEditorOctaveDown => 'Octave down';

  @override
  String get ltEditorOctaveUp => 'Octave up';

  @override
  String get ltEditorHumToMidi => 'Hum to MIDI';

  @override
  String get ltEditorHintGridDrums => 'tap cells to toggle';

  @override
  String get ltEditorHintGridPitched => 'Draw · select area · copy/paste';

  @override
  String get ltEditorHintGridPhone =>
      'Tap: add · tap a note: select · drag empty space: select several';

  @override
  String get ltEditorHintPads => 'Play while recording is on';

  @override
  String get ltDrumBeatGrid => 'Beat grid';

  @override
  String ltDrumGridMeta(int bars) {
    String _temp0 = intl.Intl.pluralLogic(
      bars,
      locale: localeName,
      other: '$bars bars',
      one: '1 bar',
    );
    return '$_temp0 · 4/4';
  }

  @override
  String ltDrumGridMetaEditable(int bars) {
    String _temp0 = intl.Intl.pluralLogic(
      bars,
      locale: localeName,
      other: '$bars bars',
      one: '1 bar',
    );
    return '$_temp0 · 4/4 · tap to edit';
  }

  @override
  String get ltDrumHihat => 'HI-HAT';

  @override
  String get ltDrumSnare => 'SNARE';

  @override
  String get ltDrumKick => 'KICK';

  @override
  String get ltDrumShaker => 'SHAKER';

  @override
  String get ltDrumTambourine => 'TAMB';

  @override
  String get ltDrumClap => 'CLAP';

  @override
  String get ltDrumCowbell => 'COWBELL';

  @override
  String get ltDrumMaracas => 'MARACAS';

  @override
  String get ltDrumClaves => 'CLAVES';

  @override
  String get ltDrumRimshot => 'RIMSHOT';

  @override
  String get ltDrumWoodblockHi => 'WOODBLK+';

  @override
  String get ltDrumWoodblockLo => 'WOODBLK-';

  @override
  String get ltDrumRide => 'RIDE';

  @override
  String get ltDrumCrash => 'CRASH';

  @override
  String get ltDrumTriangle => 'TRIANGLE';

  @override
  String get ltFillPadSound => 'Pad sound';

  @override
  String ltPadsDegree(int n) {
    return 'deg $n';
  }

  @override
  String ltHumModalTitle(String track) {
    return 'Hum to MIDI · $track';
  }

  @override
  String get ltHumCountIn => 'Get ready — hum on the beat.';

  @override
  String get ltHumListen => 'Hum your idea — we\'ll snap it in-key, in time.';

  @override
  String get ltHumConverting => 'Converting to notes…';

  @override
  String get ltHumDone => 'Done! Notes added.';

  @override
  String get ltHumConvert => 'Convert';

  @override
  String get ltHumConversionFailed => 'Couldn\'t convert your hum';

  @override
  String get ltHumRecordingKept =>
      'Your recording is kept in this window. You can retry with the same recording.';

  @override
  String get ltHumRetryRecording => 'Retry this recording';

  @override
  String get ltHumDiscardRecording => 'Discard recording and close';

  @override
  String get ltHumDiscardTitle => 'Discard this recording?';

  @override
  String get ltHumDiscardBody =>
      'If you discard it, you won\'t be able to retry with this recording.';

  @override
  String get ltHumKeepRecording => 'Keep this recording';

  @override
  String get ltRecErrUnavailable => 'Recording unavailable';

  @override
  String get ltRecErrNoCodec =>
      'This device has no recording format the app can use';

  @override
  String get ltRecErrInterrupted => 'Recording was interrupted — try again';

  @override
  String get ltRecErrNoAudio => 'No audio captured';

  @override
  String get ltRecErrFailed => 'Recording failed';

  @override
  String get ltRecErrTooShort => 'Recording was too short';

  @override
  String get ltRecErrTooQuiet => 'Recording is too quiet';

  @override
  String get ltRecSaveFailed => 'Couldn\'t save the recording';

  @override
  String get ltVocalRecTitle => 'Record vocal';

  @override
  String get ltVocalRecCountInNoHeadset =>
      'No earphones — recording silently so the loop stays out of the mic.';

  @override
  String get ltVocalRecCountIn => 'Get ready — sing with the loop.';

  @override
  String get ltVocalRecListenMuted =>
      'Recording one loop — device audio is muted.';

  @override
  String get ltVocalRecListen => 'Recording one loop — sing along.';

  @override
  String get ltVocalRecDone => 'Done! Vocal recorded.';

  @override
  String get ltVocalLiveAutotune => 'Live autotune';

  @override
  String get ltVocalLiveAutotuneOn => 'LIVE AUTOTUNE';

  @override
  String get ltVocalRecorded => 'Recorded';

  @override
  String get ltVocalTapToRecord => 'Tap to record';

  @override
  String get ltVocalRecOverSong => 'Rec over song';

  @override
  String get ltVocalReRecOverSong => 'Re-rec over song';

  @override
  String get ltVocalClearSongTake => 'Clear song vocal';

  @override
  String get ltVocalEdit => 'Edit';

  @override
  String get ltVocalClear => 'Clear';

  @override
  String get ltVocalEditorTitle => 'Vocal editor';

  @override
  String ltVocalEditorMeta(int takes, int bpm, int bars) {
    String _temp0 = intl.Intl.pluralLogic(
      takes,
      locale: localeName,
      other: '$takes takes',
      one: '1 take',
    );
    String _temp1 = intl.Intl.pluralLogic(
      bars,
      locale: localeName,
      other: '$bars bars',
      one: '1 bar',
    );
    return '$_temp0 · $bpm BPM · $_temp1';
  }

  @override
  String get ltVocalEditorNoTake => 'No take to edit';

  @override
  String ltVocalEditorTake(int n) {
    return 'Take $n';
  }

  @override
  String ltVocalEditorFxCount(int n) {
    return '$n fx';
  }

  @override
  String get ltVocalEditorDragHint => 'Drag to select a region';

  @override
  String get ltVocalEditorDragSet => 'Drag set · tap Trim';

  @override
  String get ltVocalEditorTrimmed => 'trimmed';

  @override
  String ltVocalEditorFadeInReadout(int ms) {
    return 'in ${ms}ms';
  }

  @override
  String ltVocalEditorFadeOutReadout(int ms) {
    return 'out ${ms}ms';
  }

  @override
  String get ltVocalEditorEditGroup => 'Edit';

  @override
  String get ltVocalEditorEffectsGroup => 'Effects';

  @override
  String get ltVocalEditorReset => 'Reset edits';

  @override
  String get ltVocalEditorServerTag => 'server';

  @override
  String get ltVocalEditorTrim => 'Trim';

  @override
  String ltVocalEditorFadeIn(int ms) {
    return 'Fade in $ms';
  }

  @override
  String ltVocalEditorFadeOut(int ms) {
    return 'Fade out $ms';
  }

  @override
  String get ltVocalEditorGainDown => 'Gain −';

  @override
  String get ltVocalEditorGainUp => 'Gain +';

  @override
  String get ltVocalEditorNormalize => 'Normalize';

  @override
  String get ltVocalEditorProcessFailed => 'Sound processing failed';

  @override
  String get ltVocalEditorPreview => 'Preview (edited)';

  @override
  String get ltVocalEditorEarlier => 'Earlier';

  @override
  String get ltVocalEditorLater => 'Later';

  @override
  String ltVocalEditorStep(int n) {
    return 'step $n';
  }

  @override
  String get ltVocalEditorDeleteTake => 'Delete take';

  @override
  String ltVocalEditorFxProcessing(String fx) {
    return '$fx…';
  }

  @override
  String ltVocalEditorFxChainItem(int index, String fx) {
    return '$index. $fx';
  }

  @override
  String get ltFxEq => 'EQ';

  @override
  String get ltFxReverb => 'Reverb';

  @override
  String get ltFxComp => 'Comp';

  @override
  String get ltFxDelay => 'Delay';

  @override
  String get ltFxStretch => 'Stretch';

  @override
  String get ltFxPitch => 'Pitch';

  @override
  String get ltFxSlower => 'Slower';

  @override
  String get ltFxFaster => 'Faster';

  @override
  String get ltFxPitchUp => 'Pitch +2';

  @override
  String get ltFxPitchDown => 'Pitch −2';

  @override
  String get ltSongSaveFailed =>
      'Couldn\'t save your changes. Check your device\'s available storage and try again.';

  @override
  String get ltLibraryRecovered =>
      'Your song list couldn\'t be read, so it was restored from the last saved backup. The most recent few seconds of changes may be missing.';

  @override
  String get ltLibrarySkipped =>
      'Some songs couldn\'t be read and were left out. The original file was kept, not deleted.';

  @override
  String get ltLibraryUnreadable =>
      'Your song list couldn\'t be read. The file was left as is, and recording cleanup is paused.';

  @override
  String get ltLibraryNewer =>
      'This song list was saved by a newer HumTrack. You can view it, but this version won\'t save over it. Please update the app.';

  @override
  String ltLibraryFolder(String path) {
    return 'Saved in: $path';
  }

  @override
  String get ltCloudMenu => 'Back up to cloud';

  @override
  String get ltCloudTitle => 'Cloud backup';

  @override
  String get ltCloudSettingsSub =>
      'Upload songs yourself; get them as new songs on another device';

  @override
  String get ltCloudBackupTitle => 'Back up to cloud';

  @override
  String get ltCloudBackupBody =>
      'Uploads this song\'s notes, instruments and structure to your account\'s cloud. Nothing uploads on its own, only when you tap.';

  @override
  String ltCloudIncludeAudio(int count) {
    return 'Also upload $count recording(s)';
  }

  @override
  String get ltCloudAudioOn =>
      'The recordings are kept in the cloud. Deleting the cloud copy deletes them too.';

  @override
  String get ltCloudAudioOff =>
      'Recordings stay on this device only. On another device their places will be empty.';

  @override
  String get ltCloudAudioOptOut =>
      'The cloud copy now includes recordings. Uploading without them replaces it with a copy without recordings, and the earlier recordings in the cloud are deleted.';

  @override
  String get ltCloudBackupConfirm => 'Upload';

  @override
  String ltCloudBackedUp(String title) {
    return 'Uploaded to the cloud: $title';
  }

  @override
  String ltCloudBackedUpNoAudio(String title) {
    return 'Uploaded without recordings: $title';
  }

  @override
  String get ltCloudConflictTitle => 'The cloud has a newer copy';

  @override
  String get ltCloudConflictBody =>
      'Another device uploaded this song in the meantime. What would you like to do? Nothing changes until you choose.';

  @override
  String get ltCloudConflictGone =>
      'This song\'s cloud copy was deleted or recreated on another device. What would you like to do?';

  @override
  String get ltCloudKeepDevice => 'Use this device\'s';

  @override
  String get ltCloudTakeCloud => 'Get the cloud\'s (new song)';

  @override
  String get ltCloudKeepBoth => 'Keep both';

  @override
  String get ltCloudRestore => 'Get on this device';

  @override
  String ltCloudRestored(String title) {
    return 'Added as a new song: $title';
  }

  @override
  String get ltCloudRestoredNoAudio =>
      'This copy was uploaded without recordings, so their places are empty.';

  @override
  String get ltCloudDelete => 'Delete from cloud';

  @override
  String ltCloudDeleteTitle(String title) {
    return 'Delete \'$title\' from the cloud';
  }

  @override
  String get ltCloudDeleteBody =>
      'Deletes the cloud copy (with any uploaded recordings) only. Songs saved on this and other devices stay. This can\'t be undone.';

  @override
  String get ltCloudDeleteYes => 'Delete';

  @override
  String get ltCloudDeleted => 'Cloud copy deleted.';

  @override
  String ltCloudUsage(String used, String quota) {
    return 'Used $used of $quota';
  }

  @override
  String get ltCloudEmpty =>
      'No songs in the cloud yet. Use \'Back up to cloud\' in a song\'s menu.';

  @override
  String get ltCloudWithAudio => 'with recordings';

  @override
  String get ltCloudNoAudio => 'without recordings';

  @override
  String get ltCloudPrivacyNote =>
      'Cloud copies are kept until you delete them. After a subscription ends you can still get and delete them.';

  @override
  String get ltCloudUnavailable =>
      'Cloud backup isn\'t available yet. Nothing was uploaded.';

  @override
  String get ltCloudSignIn => 'Sign in to use cloud backup.';

  @override
  String get ltCloudProRequired =>
      'Uploading to the cloud needs Pro. You can still get and delete your copies.';

  @override
  String get ltCloudQuotaExceeded =>
      'Not enough cloud space, so nothing was uploaded. Your existing copy is unchanged.';

  @override
  String get ltCloudDamaged =>
      'The downloaded file doesn\'t match what was uploaded, so it wasn\'t imported. Nothing changed.';

  @override
  String get ltCloudAccountChanged =>
      'The signed-in account changed during this, so it stopped. Nothing was uploaded to or added for the other account.';

  @override
  String get ltCloudFailed =>
      'Couldn\'t finish because of a connection problem. Your songs and cloud copies are unchanged. Please try again.';

  @override
  String get ltCloudGuideTitle => 'How cloud backup works';

  @override
  String get ltCloudGuideWhere =>
      'Where: a copy of the song is kept in your account\'s HumTrack cloud. The song on this device stays as it is.';

  @override
  String get ltCloudGuideUpload =>
      'Back up: song card ⋯ → ‘Back up to cloud’. Needs Pro; recordings go along only when you tick them.';

  @override
  String get ltCloudGuideRestore =>
      'Restore: tap ‘Get on this device’ below and it is added as a new song. Existing songs are never overwritten.';

  @override
  String get ltCloudGuideDelete =>
      'Delete: ‘Delete from cloud’ removes only the cloud copy. After a subscription ends you can still restore and delete.';

  @override
  String get ltCloudSignInAction => 'Sign in';

  @override
  String get ltCloudProNote =>
      'Backing up needs Pro. You can still restore or delete the copies you already have.';

  @override
  String get ltCloudProAction => 'See Pro';

  @override
  String get ltCloudRetry => 'Try again';

  @override
  String ltCloudLinkedTo(String title) {
    return 'Linked to ‘$title’ on this device';
  }

  @override
  String ltCloudUploading(int percent) {
    return 'Uploading to the cloud… $percent%';
  }

  @override
  String get ltCloudPreparing => 'Preparing the file…';

  @override
  String ltCloudLastBackup(String date) {
    return 'Last backup: $date';
  }

  @override
  String get ltCloudOpen => 'View';

  @override
  String get annTitle => 'Announcements';

  @override
  String get annOpenWeb => 'Open on the web';

  @override
  String get annSettingsSub => 'News, outages and urgent notices';

  @override
  String get annKindInfo => 'News';

  @override
  String get annKindImportant => 'Important';

  @override
  String get annKindCritical => 'Urgent';

  @override
  String get annAll => 'See all';

  @override
  String annAllWithCount(int count) {
    return 'See all ($count)';
  }

  @override
  String annHomeLink(int count) {
    return 'Announcements $count';
  }

  @override
  String get annUnread => 'New';

  @override
  String get annEmpty => 'No announcements right now.';

  @override
  String get annImageLoading => 'Loading image…';

  @override
  String get annImageUnavailable =>
      'The image couldn’t be loaded. You can still read the announcement below.';

  @override
  String annStale(String date) {
    return 'You\'re offline, so these are the announcements received on $date. They may have changed.';
  }

  @override
  String get annConfirm => 'Got it';

  @override
  String get annLater => 'Later';

  @override
  String get ltBackupMake => 'Make backup file';

  @override
  String get ltBackupOpen => 'Open backup';

  @override
  String get ltBackupOpenSub =>
      'Add a .humtrack file from another device as a new song';

  @override
  String ltBackupMade(String name) {
    return 'Backup file made: $name\nSave it to a folder you choose, or share it, from Exported files.';
  }

  @override
  String ltBackupMissingTakes(int count) {
    return '$count recording(s) were already missing and aren\'t included.';
  }

  @override
  String get ltBackupShowFiles => 'Show files';

  @override
  String get ltSongsImportMidi => 'Import MIDI';

  @override
  String get ltSongsSelect => 'Select songs';

  @override
  String ltSongsSelected(int count) {
    return '$count selected';
  }

  @override
  String get ltSongsSelectAll => 'Select all';

  @override
  String get ltSongsSelectCancel => 'Done selecting';

  @override
  String get ltSongsExportPicked => 'Export as backups';

  @override
  String get ltSongsDeletePicked => 'Delete';

  @override
  String ltSongsDeletePickedTitle(int count) {
    return 'Delete $count songs?';
  }

  @override
  String ltSongsExportedPicked(int count) {
    return 'Made $count backup files. Save or share them from Exported files.';
  }

  @override
  String get ltCardExport => 'Export';

  @override
  String get ltBackupFailed =>
      'Couldn\'t make the backup file. Check your storage. The song is unchanged.';

  @override
  String ltBackupImported(String title) {
    return 'Backup added as a new song: $title';
  }

  @override
  String ltBackupImportedMissing(int count) {
    return '$count recording(s) were already missing on the original device and stay empty (silent).';
  }

  @override
  String get ltBackupNotBackup =>
      'This isn\'t a HumTrack backup (.humtrack). Nothing was changed.';

  @override
  String get ltBackupNewer =>
      'This backup was made by a newer HumTrack. Update the app, then open it.';

  @override
  String get ltBackupUnsafe =>
      'The backup contains files that aren\'t allowed, so it wasn\'t opened. Nothing was changed.';

  @override
  String get ltBackupTooLarge => 'This backup is too large to open.';

  @override
  String get ltBackupMissingAudio =>
      'A recording the song needs is missing from the backup, so it wasn\'t imported.';

  @override
  String get ltBackupDamaged =>
      'The backup file is damaged, so it wasn\'t imported. Nothing was changed.';

  @override
  String get ltBackupImportFailed =>
      'Couldn\'t import the backup. Check your storage. Your songs are unchanged.';

  @override
  String get ltExitSaveFailedTitle => 'Couldn\'t save';

  @override
  String get ltExitSaveFailed =>
      'Your latest changes couldn\'t be saved, so the window stayed open. Check your storage, then save again. Your edits are still here.';

  @override
  String get ltExitKeepEditing => 'Keep editing';

  @override
  String get ltExitRetrySave => 'Save again';

  @override
  String get ltExitDiscardQuit => 'Quit without saving';

  @override
  String get policyNoticeTitle => 'Updated policies';

  @override
  String policyNoticeEffective(String date) {
    return 'Effective: $date';
  }

  @override
  String get policyNoticeRead => 'Read details';

  @override
  String get policyNoticeAcknowledge => 'Got it';

  @override
  String get policyNoticeBody =>
      'We are updating our Terms of Service, Privacy Policy and Refund Policy.\n\nWe are correcting Pro\'s description to reflect its actual benefits: unlimited saved songs and WAV, MIDI and stem export. The previously advertised cloud sync, permanent vocal backup and priority analysis were never provided. We are sorry for the confusion.\n\nOur Privacy Policy now discloses the tools already in use: Microsoft Clarity (session replay and heatmaps) and Sentry (error and crash diagnostics).\n\nYour work is saved on your device. Saved songs remain available to view, edit and play after your subscription expires. Read the documents below for details and contact information.';

  @override
  String get ltExportShared => 'File handed to the sharing app.';

  @override
  String get ltExportShareCancelled => 'File created. Sharing was cancelled.';

  @override
  String get ltExportShareUnconfirmed =>
      'File created. Sharing completion could not be confirmed.';

  @override
  String get ltExportShareFailed =>
      'File created, but sharing could not open. Please try again.';

  @override
  String get ltGuidedStart => 'Start with a hum';

  @override
  String get ltGuidedDirect => 'Open editor';

  @override
  String get ltGuidedTitle => 'Your voice, your first melody';

  @override
  String get ltGuidedHint =>
      'Hum a short phrase and turn it into an instrument.';

  @override
  String get ltGuidedRecord => 'Record a melody';

  @override
  String get ltGuidedMore => 'Record more melody';

  @override
  String get ltGuidedListen => 'Listen to my song';

  @override
  String get ltGuidedStop => 'Stop playback';

  @override
  String get ltGuidedSound => 'Change instrument';

  @override
  String get ltGuidedSave => 'Save my song';

  @override
  String get ltGuidedSaved =>
      'Saved. Open the editor to keep building your song.';

  @override
  String get ltGuidedReady =>
      'Your sound is ready. Try an instrument, a backing, or add your own sounds.';

  @override
  String get ltGuidedPrepare =>
      'In a quiet place, hum after the four count-in beats, then tap Convert to stop (20 s at most). Conversion needs an internet connection.';

  @override
  String get ltGuidedMelodyReady => 'Your melody is ready';

  @override
  String get ltGuidedCompareHint =>
      'Compare your hum with the converted melody. You can also try another instrument or key.';

  @override
  String get ltGuidedMelodyHint =>
      'Listen to the converted melody. You can also try another instrument or key.';

  @override
  String get ltGuidedPlayTake => 'My hum';

  @override
  String get ltHumAddTitle => 'Add a track by humming';

  @override
  String get ltHumAddSteps => '1 Instrument → 2 Hum → 3 Add';

  @override
  String get ltHumAddPrepare =>
      'Pick an instrument and hum a melody. The song plays while you record (earphones keep it clean). Tap Convert when you\'re done — the melody becomes a new track.';

  @override
  String get ltHumAddInstrument => 'New track\'s instrument';

  @override
  String get ltHumAddRecord => 'Record a hum';

  @override
  String get ltHumAddRecordDesc =>
      'The melody you hum to the song becomes a new track';

  @override
  String get ltHumAddReady => 'Your new track is ready';

  @override
  String get ltHumAddHint =>
      'Compare it with your hum or hear it with the song. Add it if you like it.';

  @override
  String get ltHumAddPlaySong => 'Hear it with the song';

  @override
  String get ltHumAddRetake => 'Hum again';

  @override
  String get ltHumAddConfirm => 'Add this track';

  @override
  String get ltGuidedPlayNewKey => 'Hear the new key';

  @override
  String get ltGuidedPlayMelody => 'Converted melody';

  @override
  String get ltGuidedKey => 'Change key';

  @override
  String get ltGuidedMakeSong => 'Make a song with this melody';

  @override
  String get ltGuidedVoiceReady => 'Recorded';

  @override
  String get ltGuidedPlayVoice => 'Listen';

  @override
  String get ltGuidedMakeSongVoice => 'Make a song with this recording';

  @override
  String get ltGuidedSteps => 'Record → Compare → Create';

  @override
  String get ltGuidedRetake => 'Hum again';

  @override
  String get ltGuidedRetakeHint =>
      'Your current melody stays until the new conversion succeeds.';

  @override
  String get ltTransportPlay => 'Play';

  @override
  String get ltTransportPause => 'Pause';

  @override
  String get ltTransportRecordStart => 'Start recording';

  @override
  String get ltTransportRecordStop => 'Stop recording';

  @override
  String get ltTransportSettings => 'Playback settings';

  @override
  String get ltTransportLoop => 'Loop · listen to a part';

  @override
  String get ltTransportBars => 'Bars';

  @override
  String get ltTransportTempoUp => 'Increase tempo';

  @override
  String get ltTransportTempoDown => 'Decrease tempo';

  @override
  String get ltGuidedHumTitle => 'Make a melody from a hum';

  @override
  String get ltGuidedHumDesc =>
      'Your hummed melody becomes notes you can play with any instrument and fix note by note. Needs an internet connection.';

  @override
  String get ltGuidedVoiceTitle => 'Record your voice as it is';

  @override
  String get ltGuidedVoiceDesc =>
      'Your singing or sound goes onto the vocal track as a recording, not notes (you can convert it later).';

  @override
  String get ltGuidedVoiceImport => 'Import a recording';

  @override
  String get ltSampleTitle => 'My sound samples';

  @override
  String get ltSampleHint =>
      'Record a sound or import a WAV, then choose a part to add to your song. PCM16 WAV, up to 60 seconds and 24 MB.';

  @override
  String get ltSampleError =>
      'Could not process the sound. Check its format and available storage, then retry.';

  @override
  String get ltSampleRecord => 'Record a sound';

  @override
  String get ltSampleImport => 'Import WAV';

  @override
  String get ltSampleEmpty => 'No samples yet. Try a clap or your voice.';

  @override
  String get ltSampleItem => 'Sample';

  @override
  String get ltSampleLoop => 'Loop selection';

  @override
  String get ltSampleSaveCut => 'Keep trimmed sound';

  @override
  String get ltSampleAdd => 'Add to song';

  @override
  String get ltSamplePreview => 'Listen to selection';

  @override
  String get ltBackingTitle => '2. Pick a backing';

  @override
  String get ltBackingHint =>
      'Pick a mood, then compare three options. Your song changes only when you apply one.';

  @override
  String get ltBackingCalm => 'Calm';

  @override
  String get ltBackingBounce => 'Bounce';

  @override
  String get ltBackingDrive => 'Drive';

  @override
  String get ltBackingCompare => 'Compare A, B and C';

  @override
  String get ltBackingPreview => 'Preview';

  @override
  String get ltBackingApply => 'Apply';

  @override
  String get ltBackingApplied => 'Applied';

  @override
  String get ltSongPlan => 'View song structure';

  @override
  String get ltSongPlanTitle => 'Song structure';

  @override
  String get ltSongPlanHint =>
      'Arrange sections and repeats, then lock the tracks that automatic arrangement must preserve.';

  @override
  String get ltSongPlanBars => 'bars';

  @override
  String get ltSongPlanLocks => 'Arrangement locks';

  @override
  String get ltSongPlanLocksHint =>
      'Locked tracks stay unchanged when you apply another option.';

  @override
  String get ltSongPlanMelody => 'My melody';

  @override
  String get ltSongPlanHarmony => 'Chords';

  @override
  String get ltSongPlanBass => 'Bass';

  @override
  String get ltSongPlanDrums => 'Drums';

  @override
  String get ltGuidedSample => 'Add sounds';

  @override
  String ltSampleLimit(String seconds) {
    return 'Choose up to $seconds seconds to add to this section. Adjust its position in the editor.';
  }

  @override
  String get ltMelodyReview => 'Review melody';

  @override
  String get ltMelodyReviewHint =>
      'Check uncertain notes first. Compare raw and corrected pitches, then fix only what needs attention.';

  @override
  String ltMelodyUncertain(int count) {
    return '$count notes need a check';
  }

  @override
  String get ltMelodyRaw => 'Hear raw pitches';

  @override
  String get ltMelodyCorrected => 'Hear corrected pitches';

  @override
  String get ltMelodyOctaveDown => 'Octave down';

  @override
  String get ltMelodyOctaveUp => 'Octave up';

  @override
  String get ltMelodySplit => 'Split in two';

  @override
  String get ltMelodyMerge => 'Merge with next';

  @override
  String ltMelodyConfidence(int percent) {
    return '$percent% confidence';
  }

  @override
  String get ltMelodyNoIssues => 'No notes need attention.';

  @override
  String get ltMelodyLocked => 'Lock my melody';

  @override
  String get ltMelodyLockedHint =>
      'Changing the backing will keep this melody.';

  @override
  String get ltFirstSongTitle => 'Make your first song';

  @override
  String get ltFirstSongHint => 'Record → save\nStart free, no sign-in needed.';

  @override
  String get ltFilesTitle => 'Exported files';

  @override
  String get ltFilesHint =>
      'Files stay here after sharing. Choose Save to files to select a folder outside HumTrack.';

  @override
  String get ltFilesIosHint =>
      'Files stay here after sharing. Tap Share again, then Save to Files in the share sheet.';

  @override
  String get ltFilesEmpty => 'No exported files yet.';

  @override
  String get ltFilesShare => 'Share again';

  @override
  String get ltFilesSave => 'Save to files';

  @override
  String get ltFilesSaved => 'Saved to the location you selected.';

  @override
  String get ltFilesSaveCancelled =>
      'Saving cancelled. Your export is still here.';

  @override
  String get ltFilesActionFailed =>
      'Could not save or share this file. Your export remains here; try again.';

  @override
  String get ltFilesLoadFailed =>
      'Could not load exported files. Tap refresh to retry.';

  @override
  String get ltMidiTitle => 'Convert to MIDI';

  @override
  String get ltMidiHint =>
      'Turn one sung melody into an instrument track. Your original vocal stays unchanged. Only this trimmed clip is sent to the server for analysis. Mixed voices or backing music may not convert accurately.';

  @override
  String get ltMidiPiano => 'Piano';

  @override
  String get ltMidiGuitar => 'Guitar';

  @override
  String get ltMidiSynth => 'Synth';

  @override
  String get ltMidiConvert => 'Convert';

  @override
  String get ltMidiAnalyzing => 'Analyzing your vocal… You can cancel safely.';

  @override
  String get ltMidiInvalidAudio =>
      'This clip has no readable audio. Try another take.';

  @override
  String get ltMidiOutsideSection =>
      'The clip extends beyond this section. Trim or move it inside the section before converting.';

  @override
  String get ltMidiFailed =>
      'Could not analyze the vocal. Your original is safe. Check your connection and retry.';

  @override
  String get ltMidiPreviewFailed =>
      'Could not play the preview. You can retry.';

  @override
  String get ltMidiRawPitch => 'Use original pitches';

  @override
  String get ltMidiOctaveDown => 'Lower octave';

  @override
  String get ltMidiOctaveUp => 'Raise octave';

  @override
  String ltMidiOctave(int value) {
    return 'Octave: $value';
  }

  @override
  String get ltMidiOriginal => 'Listen to vocal';

  @override
  String get ltMidiInstrument => 'Listen to instrument';

  @override
  String get ltMidiStop => 'Stop preview';

  @override
  String get ltMidiAddTrack => 'Add instrument track';

  @override
  String get ltMidiSelectedClip => 'Convert this trimmed take';

  @override
  String get ltMidiTargetSound => 'Dropped track sound';

  @override
  String get ltGuidedKeepVocal => 'Keep my voice recording';

  @override
  String get ltVocalEditorClearFx => 'Remove all effects';

  @override
  String get ltVocalEditorRestoreOriginal => 'Restore original';

  @override
  String get ltVocalEditorFxSourceMissing =>
      'The source recording is missing. Existing audio and effects have been kept.';

  @override
  String get ltVocalFxPresets => 'Vocal presets';

  @override
  String get ltVocalFxPresetHint =>
      'Presets keep autotune and replace the other effects.';

  @override
  String get ltVocalFxLocal => 'Add effects · on device';

  @override
  String get ltVocalFxAmount => 'Amount';

  @override
  String get ltVocalFxAmountHint =>
      'Applies to the next individual effect you add.';

  @override
  String get ltVocalFxServer => 'Existing effects · internet required';

  @override
  String get ltVocalPreviewOriginal => 'Hear original';

  @override
  String get ltVocalPreviewProcessed => 'Hear effects';

  @override
  String get ltVocalPreviewOriginalPlaying => 'Playing original';

  @override
  String get ltVocalPreviewProcessedPlaying => 'Playing effects';

  @override
  String get ltVocalPreviewStopped => 'Stopped';

  @override
  String get ltVocalPreviewLoading => 'Preparing comparison…';

  @override
  String get ltVocalPreviewNoEffects => 'No effects applied';

  @override
  String get ltVocalPreviewEffects => 'Applied effects';

  @override
  String get ltVocalPreviewLoop => 'Loop section';

  @override
  String get ltVocalPreviewLevel => 'Match volume';

  @override
  String get ltVocalPreviewAuto => 'Hear after applying';

  @override
  String get ltVocalPreviewFailed =>
      'Audio could not play. Check the file and output device.';

  @override
  String get topBarBackToSongs => 'Back to songs';

  @override
  String topBarAutoSaved(String time) {
    return 'Auto-saved $time';
  }

  @override
  String get topBarBpmTap => 'Click to type a BPM';

  @override
  String get topBarKeyTap => 'Change key';

  @override
  String get topBarMore => 'More';

  @override
  String get topBarShortcuts => 'Keyboard shortcuts';

  @override
  String get topBarProBadge => 'PRO';

  @override
  String get topPlaySection => 'Play this section';

  @override
  String get topPlayAll => 'Play whole song (ALL)';

  @override
  String get topMetroOn => 'Metronome on · click to turn off';

  @override
  String get topMetroOff => 'Metronome off · click to turn on';

  @override
  String get topCountInOn => 'Count-in on · click to turn off';

  @override
  String get topCountInOff => 'Count-in off · click to turn on';

  @override
  String get topLoopOn => 'Range loop on · click to turn off';

  @override
  String get topLoopOff => 'Range loop off · click to turn on';

  @override
  String get bpmPopoverHint => 'Type a number or use − / + · 40–220';

  @override
  String get keyMoveNotes => 'Move my notes to the new key';

  @override
  String get keyMoveNotesHint =>
      'When off, the notes stay and only the key changes. Some notes may fall outside the key.';

  @override
  String keyApply(String from, String to, String scale) {
    String _temp0 = intl.Intl.selectLogic(scale, {
      'other': 'Change $from → $to',
    });
    return '$_temp0';
  }

  @override
  String get scaleChromatic => 'Chromatic';

  @override
  String get topMixer => 'Mixer';

  @override
  String get mixerPanelHint => 'Adjust the volumes while it plays';

  @override
  String get mixerSolo => 'Solo';

  @override
  String get mixerMute => 'Mute';

  @override
  String sectionToolTitle(String name) {
    return 'Section $name';
  }

  @override
  String get sectionToolRename => 'Name';

  @override
  String get sectionToolRenameTip => 'Rename this section';

  @override
  String get sectionToolBars => 'bars';

  @override
  String get sectionToolRepeat => 'Repeat';

  @override
  String get sectionToolRepeatLess => 'Fewer repeats';

  @override
  String get sectionToolRepeatMore => 'More repeats';

  @override
  String get sectionToolDuplicate => 'Duplicate';

  @override
  String get sectionToolDuplicateTip => 'Duplicate this section right after it';

  @override
  String get sectionToolDelete => 'Delete';

  @override
  String get sectionToolDeleteTip => 'Delete this section';

  @override
  String get sectionToolDeleteOnly => 'The only section cannot be deleted';

  @override
  String get sectionAddAfter => 'Add a section after the selected one';

  @override
  String sectionChipBars(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n bars',
      one: '1 bar',
    );
    return '$_temp0';
  }

  @override
  String get sectionDragHint => 'Drag to reorder';

  @override
  String get sectionResizeHint => 'Drag to change the length';

  @override
  String sectionDeleteConfirm(String name) {
    return 'Delete section $name? Its notes are deleted too.';
  }

  @override
  String get sectionMenuRename => 'Rename';

  @override
  String get timelineZoomOut => 'Zoom out';

  @override
  String get timelineZoomIn => 'Zoom in';

  @override
  String get timelineZoomFit => 'Double-click to fit the whole song';

  @override
  String get trackKindMelody => 'Melody';

  @override
  String get trackKindBass => 'Bass';

  @override
  String get trackKindDrums => 'Drums';

  @override
  String get trackKindSamplePad => 'Sample Pad';

  @override
  String get trackKindVocal => 'Vocal';

  @override
  String get trackKindInstrument => 'Instrument';

  @override
  String get trackMenuTip => 'Track menu';

  @override
  String get trackMenuRename => 'Rename';

  @override
  String get trackMenuInstrument => 'Change instrument';

  @override
  String get trackMenuDuplicate => 'Duplicate track';

  @override
  String get trackMenuClear => 'Clear all notes';

  @override
  String get trackMenuDelete => 'Delete track';

  @override
  String trackDeleteConfirm(String name) {
    return 'Delete the $name track? Its notes in every section are deleted too.';
  }

  @override
  String get trackRowHint =>
      'Double-click or press Enter to open the note editor';

  @override
  String get trackLimitReached => 'No more tracks of this kind can be added.';

  @override
  String get shortcutRenameTrack => 'Rename the selected track';

  @override
  String get inspectorAdvanced => 'Advanced';

  @override
  String get inspectorBalance => 'Left–right';

  @override
  String get balanceCenter => 'Center';

  @override
  String balanceLeft(int n) {
    return 'Left $n';
  }

  @override
  String balanceRight(int n) {
    return 'Right $n';
  }

  @override
  String get balanceLeftEnd => 'Left';

  @override
  String get balanceRightEnd => 'Right';

  @override
  String get inspectorBalanceHint => 'Double-click or Alt+click to centre';

  @override
  String get editTracksLabel => 'Tracks';

  @override
  String get editTracksFold => 'Hide the track list';

  @override
  String get editTracksUnfold => 'Show the track list';

  @override
  String get editTrackPick => 'Choose the track to edit';

  @override
  String editSectionChip(String name, String bars) {
    return '$name · $bars';
  }

  @override
  String get addTrackTitleDesktop => 'Which track do you want to add?';

  @override
  String get addTrackDescMelody => 'Piano, guitar, synth and more';

  @override
  String get addTrackDescBass => 'Holds down the low notes';

  @override
  String get addTrackDescDrums => 'Kick, snare, hi-hat';

  @override
  String get addTrackDescSamplePad => 'Extra sounds and your own recordings';

  @override
  String get addTrackDescVocal => 'Record your voice';

  @override
  String get addTrackDescInstrument => 'Plug in a guitar and record';

  @override
  String get shortcutRecord => 'Record';

  @override
  String get shortcutSave => 'Save';

  @override
  String get shortcutUndo => 'Undo';

  @override
  String get shortcutRedo => 'Redo';

  @override
  String get shortcutDuplicateLinked => 'Linked section duplicate';

  @override
  String get shortcutRangeLoop => 'Toggle range loop';

  @override
  String get shortcutMixer => 'Mixer';

  @override
  String get shortcutHelp => 'Keyboard shortcuts';

  @override
  String get shortcutHelpLegatoNote =>
      'With the piano roll (select/edit) focused and notes to edit, Ctrl/⌘+L keeps doing legato (the whole track when nothing is selected); elsewhere it toggles the range loop.';

  @override
  String get shortcutHelpTypingNote =>
      'Shortcuts are off while you type in a text field.';

  @override
  String get shortcutSectionWorkspace => 'Workspace';

  @override
  String get shortcutSectionPianoRoll => 'Piano roll (grid · select/edit)';

  @override
  String get shortcutSectionGuitar => 'Guitar track piano roll';

  @override
  String get shortcutSectionDrums => 'Drum grid (select mode)';

  @override
  String get shortcutEditDeselect => 'Clear selection';

  @override
  String get shortcutEditSelectAll => 'Select all';

  @override
  String get shortcutEditArpeggiate => 'Arpeggiate';

  @override
  String get shortcutEditCopy => 'Copy (selected notes)';

  @override
  String get shortcutEditPaste => 'Paste (also while drawing)';

  @override
  String get shortcutEditDuplicate => 'Duplicate';

  @override
  String get shortcutEditSplitPlayhead => 'Split at playhead';

  @override
  String get shortcutEditSplitSheet => 'Split options';

  @override
  String get shortcutEditGlue => 'Glue';

  @override
  String get shortcutEditLegato =>
      'Legato (selection, or the whole track when nothing is selected)';

  @override
  String get shortcutEditQuantize => 'Quantize (selection, or the whole track)';

  @override
  String get shortcutEditQuantizeSettings => 'Quantize options';

  @override
  String get shortcutEditHumanize => 'Humanize (selection, or the whole track)';

  @override
  String get shortcutEditFitScale => 'Fit to scale (when the song has a scale)';

  @override
  String get shortcutEditChordStampMode => 'Chord stamp mode on/off (any tool)';

  @override
  String get shortcutEditDelete => 'Delete';

  @override
  String get shortcutEditMute => 'Mute / unmute';

  @override
  String get shortcutEditChordBelow => 'Chord below the selected notes';

  @override
  String get shortcutEditChordType => 'Pick the chord type';

  @override
  String get shortcutEditMove => 'Move earlier/later';

  @override
  String get shortcutEditLength => 'Shorter/longer';

  @override
  String get shortcutEditSemitone => 'Semitone up/down';

  @override
  String get shortcutEditOctave => 'Octave up/down';

  @override
  String get shortcutGuitarStroke => 'Down/up stroke';

  @override
  String get shortcutGuitarStrings => 'Assign strings';

  @override
  String get shortcutGuitarRing => 'Ringing arpeggio';

  @override
  String get shortcutDrumToggleSelect => 'Draw ⇄ select mode (any mode)';

  @override
  String get shortcutDrumMoveFine => 'Nudge';

  @override
  String get shortcutDrumVelocity => 'Velocity up/down';

  @override
  String get shortcutDrumVelocityBig => 'Velocity up/down (big steps)';

  @override
  String get bandAddSection => 'Add section';

  @override
  String get bandChipTooltip =>
      'Click: select · Double-click / F2: rename · Right-click / Shift+F10: menu · Wheel: repeats';

  @override
  String bandLinkedNotice(int count) {
    return 'Edits apply to $count linked sections';
  }

  @override
  String get bandRenameTitle => 'Section name';

  @override
  String get bandRepeats => 'Repeats';

  @override
  String get bandDeleteSection => 'Delete section';

  @override
  String get rulerTooltip =>
      'Drag to set the loop range · drag its ends to adjust · click to move the playhead';

  @override
  String get auditionRestart => 'Restart this phrase';

  @override
  String soloCompareFull(int count) {
    return 'Solo $count · compare full mix';
  }

  @override
  String get soloCompareBack => 'Full mix · compare Solo';

  @override
  String get soloClear => 'Clear';

  @override
  String get soloOpenVelocity => 'View velocity';

  @override
  String get soloIssueMuted => 'Mute is on';

  @override
  String get soloIssueZeroVolume => 'Track volume is zero';

  @override
  String get soloIssueNoNotes => 'No notes or audio in this range';

  @override
  String soloIssueVeryQuiet(int min, int max) {
    return 'Velocity $min–$max/127 · may be very quiet';
  }

  @override
  String get soloIssueOpenHint => 'Click to view velocity';

  @override
  String get shortcutViewToggle => 'Arrange ↔ edit view';

  @override
  String get shortcutOpenEditor => 'Edit the selected track (arrange view)';

  @override
  String get viewArrange => 'Arrange';

  @override
  String get viewEdit => 'Edit';

  @override
  String get viewLocked => 'Views can\'t change while recording';

  @override
  String minimapEditing(String track) {
    return 'Editing $track';
  }

  @override
  String get minimapToArrange => 'Back to the arrange view';

  @override
  String get minimapOverviewTooltip =>
      'Whole song · click: move the playhead · drag the box: scroll the piano roll';

  @override
  String get shortcutInspector => 'Show / hide the inspector';

  @override
  String get inspectorTrack => 'Track';

  @override
  String inspectorNotes(int count) {
    return 'Notes $count';
  }

  @override
  String get inspectorCollapse => 'Hide the inspector';

  @override
  String get inspectorExpand => 'Show the inspector';

  @override
  String inspectorSummary(int notes, int bars) {
    return '$notes notes · $bars bars';
  }

  @override
  String get inspectorInstrument => 'Instrument';

  @override
  String get inspectorOctave => 'Octave';

  @override
  String get inspectorVolume => 'Volume';

  @override
  String get inspectorMute => 'Mute';

  @override
  String get inspectorMidiImport => 'Import from a MIDI file';

  @override
  String get inspectorClear => 'Delete all notes';

  @override
  String get inspectorNoNotes =>
      'Switch to Grid and select notes to edit them here';

  @override
  String get inspectorArrangeOnly => 'The arrange view shows the Track tab';

  @override
  String inspectorSelectedNotes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes selected',
      one: '1 note selected',
    );
    return '$_temp0';
  }

  @override
  String get inspectorPosition => 'Position';

  @override
  String get inspectorLength => 'Length';

  @override
  String get inspectorGuitar => 'Guitar stroke · strings';

  @override
  String get inspectorSettings => 'Settings';

  @override
  String get inspectorDrumSelectHint => 'Pick hits in Select mode';

  @override
  String get velocityLaneRow => 'Velocity';

  @override
  String get velocityLaneFold => 'Fold the velocity lane';

  @override
  String get velocityLaneUnfold => 'Show the velocity lane';

  @override
  String gridOutOfKeyCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes out of key',
      one: '1 note out of key',
    );
    return '$_temp0';
  }

  @override
  String get humPrimary => 'Add by humming';

  @override
  String get shortcutHum => 'Add notes by humming';

  @override
  String get shortcutHelpHumNote =>
      'With the piano roll or drum grid focused and notes to edit, Ctrl/⌘+Shift+H keeps doing humanize; elsewhere it opens humming for the active track.';

  @override
  String get gridToolAdd => 'Add';

  @override
  String get gridToolPick => 'Select';

  @override
  String get gridToolErase => 'Erase';

  @override
  String get gridAddSingle => 'Note';

  @override
  String get gridAddChord => 'Chord';

  @override
  String gridPickedCount(int count) {
    return '$count selected';
  }

  @override
  String get gridKeyButton => 'Key';

  @override
  String get gridKeyOnlyTitle => 'Only notes in the key';

  @override
  String gridKeyOnlyHint(String key) {
    return 'Hides the rows that are not in $key';
  }

  @override
  String get gridKeySnapTitle => 'Snap to the key';

  @override
  String get gridKeySnapHint => 'Notes outside the key move to the nearest one';

  @override
  String get gridKeyChromatic => 'Every note is in the key in chromatic';

  @override
  String get gridHum => 'Hum';

  @override
  String sectionGrew(int bars) {
    return 'The section is $bars bars now';
  }

  @override
  String get sectionGrowMax => '16 bars is the longest';

  @override
  String get inspectorVelocity => 'Velocity';

  @override
  String get inspectorVariation => 'Variation';

  @override
  String get inspectorRename => 'Rename';

  @override
  String get inspectorDrumKit => 'Drum kit';

  @override
  String get inspectorClearTake => 'Delete the recording';

  @override
  String get inspectorNotesCleared => 'All notes deleted';

  @override
  String get inspectorTakeCleared => 'Recording deleted';

  @override
  String inspectorHasTake(int bars) {
    return 'Recorded · $bars bars';
  }

  @override
  String get inspectorNoTake => 'No recording';

  @override
  String get noteQuantize => 'Fix timing';

  @override
  String get noteAddChord => 'Add chord';

  @override
  String get noteArpeggio => 'Arpeggio';

  @override
  String get noteSplit => 'Split';

  @override
  String get noteGlue => 'Glue';

  @override
  String get noteLegato => 'Legato';

  @override
  String get noteFitScale => 'Fit to scale';

  @override
  String get noteHumanize => 'Humanize';

  @override
  String get noteHumanizeTip =>
      'Humanize · long press or right click for settings';

  @override
  String get noteDuplicate => 'Duplicate';

  @override
  String get noteMute => 'Mute';

  @override
  String get noteUnmute => 'Unmute';

  @override
  String get noteLock => 'Lock';

  @override
  String get noteUnlock => 'Unlock';

  @override
  String get noteDelete => 'Delete';

  @override
  String get drumToolAdd => 'Add';

  @override
  String get drumToolPick => 'Select';

  @override
  String get drumHandLeft => 'Left hand';

  @override
  String get drumHandRight => 'Right hand';

  @override
  String get drumKeys => 'Play keys';

  @override
  String get drumKeysTitle => 'Play keys';

  @override
  String get drumKeysHint =>
      'Up to four a hand. Pick a box, then press the new key.';

  @override
  String get drumKeysTaken => 'That key is already used';

  @override
  String get drumKeysNotAllowed =>
      'Only letter, number and punctuation keys can be used';

  @override
  String get drumKeysReset => 'Defaults';

  @override
  String get drumSoundsAdd => 'Sound';

  @override
  String get drumSoundsTitle => 'Drum sounds';

  @override
  String get drumSoundsSoon => 'Coming later';

  @override
  String drumSoundsRemoveAsk(int count) {
    return 'This also deletes the $count notes on the row';
  }

  @override
  String get drumOpenHihat => 'Open hi-hat';

  @override
  String get drumTomHigh => 'Tom (high)';

  @override
  String get beatbox => 'Beatbox';

  @override
  String get beatboxTitle => 'Add by beatboxing';

  @override
  String get beatboxHint => 'Make the sounds with your mouth, in time';

  @override
  String get beatboxKick => '\"boom\" → kick';

  @override
  String get beatboxSnare => '\"ka\" → snare';

  @override
  String get beatboxHihat => '\"ts\" → hi-hat';

  @override
  String get beatboxOnly => 'Only these three sounds are understood';

  @override
  String get noTracksTitle => 'No tracks yet';

  @override
  String get noTracksHint =>
      'Which track first? You can add and delete tracks any time.';

  @override
  String get noTracksHum => 'You can also make a track by humming';

  @override
  String get noTracksInspector => 'Add a track and its settings show here';

  @override
  String get noTracksEditDisabled => 'Add a track first';

  @override
  String get firstTrackHint =>
      'Double-click the row or press Enter to open the screen where you put the notes in';

  @override
  String get emptyGridTitle => 'Shall we put the first note in?';

  @override
  String get emptyGridTip1 =>
      'Click a cell to put a note in; drag to make it longer';

  @override
  String get emptyGridTip2 =>
      'The bright rows are the notes that fit the song\'s key';

  @override
  String get emptyGridTip3 =>
      'You can also hum them in with \"Hum\" at the top right';

  @override
  String get newSongTitle => 'How do you want to start the new song?';

  @override
  String get newSongHum => 'Start by humming';

  @override
  String get newSongHumDesc =>
      'Hum a melody, hear it as an instrument, and put it in the song.';

  @override
  String get newSongMidi => 'Start from a MIDI file';

  @override
  String get newSongMidiDesc =>
      'Pick a .mid file you have and open the editor with that song in it.';

  @override
  String get newSongBlank => 'Start with an empty editor';

  @override
  String get newSongBlankDesc =>
      'Open the editor right away, with no tracks in it.';

  @override
  String get firstSongCardCta => 'Start a new song';

  @override
  String get midiPickFilter => 'MIDI files';

  @override
  String midiOpenedToast(String name, int tracks, int bars) {
    String _temp0 = intl.Intl.pluralLogic(
      tracks,
      locale: localeName,
      other: '$tracks tracks',
      one: '1 track',
    );
    String _temp1 = intl.Intl.pluralLogic(
      bars,
      locale: localeName,
      other: '$bars bars',
      one: '1 bar',
    );
    return 'Opened $name · $_temp0 · $_temp1';
  }

  @override
  String get midiOpenFailedTitle => 'Could not read this MIDI file';

  @override
  String get midiOpenFailedBody =>
      'The file may be damaged or in a format that is not supported. Try again with another file.';

  @override
  String get midiPickAnother => 'Pick another file';

  @override
  String get midiFailTempo => 'Files whose tempo changes cannot be opened yet';

  @override
  String get midiFailMeter => 'Files that are not in 4/4 cannot be opened yet';

  @override
  String get midiFailBpm =>
      'Files whose tempo is not a whole number from 40 to 240 BPM cannot be opened yet';

  @override
  String get midiFailLong => 'Files longer than 128 bars cannot be opened yet';

  @override
  String get midiFailLanes =>
      'Files with too many instrument parts cannot be opened yet';

  @override
  String get midiFailEmpty => 'The file has no notes';

  @override
  String get humStartTitle => 'Start with a hum';

  @override
  String get humReviewSteps1 => 'Record';

  @override
  String get humReviewSteps2 => 'Listen';

  @override
  String get humReviewSteps3 => 'Editor';

  @override
  String get humReadyTitle => 'Hum your melody';

  @override
  String get humReadyTip1 =>
      'In a quiet place: it starts after four count-in beats';

  @override
  String get humReadyTip2 => 'Up to 20 seconds are recorded';

  @override
  String get humReadyTip3 =>
      'Turning it into notes needs an internet connection';

  @override
  String get humReadyMicOk => 'Sound is coming in';

  @override
  String get humReadyMicSilent => 'No sound is coming in';

  @override
  String get humReadyStart => 'Start recording';

  @override
  String humReadyTempo(int bpm) {
    return 'Tempo $bpm BPM · sing along with the metronome';
  }

  @override
  String get humMicDefault => 'Default microphone';

  @override
  String get humMicPick => 'Choose a microphone';

  @override
  String get humCountInHint => 'Count-in · starting soon';

  @override
  String get humRecording => 'Recording';

  @override
  String get humRecRestart => 'Start over';

  @override
  String get humRecDone => 'I\'m done';

  @override
  String get humConvertingTitle => 'Turning it into notes';

  @override
  String get humConvertingHint =>
      'It usually takes a few seconds. Your recording is safe.';

  @override
  String get humFailTitle => 'Could not turn the hum into notes';

  @override
  String get humFailKept =>
      'The recording is still here, so you do not have to sing again.';

  @override
  String get humFailRetry => 'Try again with the same recording';

  @override
  String get humLeave => 'Leave';

  @override
  String get humReviewTitle => 'This is how your hum sounds';

  @override
  String get humReviewHint =>
      'Listen with different instruments and add it to the song when you like it. You can still undo it afterwards.';

  @override
  String humReviewPlay(String instrument) {
    return 'Listen with $instrument';
  }

  @override
  String humReviewPlaying(String instrument) {
    return 'Playing with $instrument';
  }

  @override
  String get humReviewPlayTake => 'Hear my original hum';

  @override
  String humReviewKey(String key) {
    return 'Key $key';
  }

  @override
  String get humReviewPickInstrument => 'Which instrument?';

  @override
  String get humInstPiano => 'Piano';

  @override
  String get humInstAcoustic => 'Acoustic guitar';

  @override
  String get humInstElectric => 'Electric guitar';

  @override
  String get humInstSynth => 'Synth';

  @override
  String get humInstOrgan => 'Organ';

  @override
  String get humInstStrings => 'Strings';

  @override
  String get humReviewDiscard => 'Don\'t add';

  @override
  String get humReviewRetake => 'Record again';

  @override
  String get humReviewApply => 'Add this melody';

  @override
  String get humDiscardTitle => 'Discard this recording?';

  @override
  String get humDiscardBody =>
      'No song is made, and you go back to the song list.';

  @override
  String get humDiscardStay => 'Keep listening';

  @override
  String get humDiscardLeave => 'Discard and leave';

  @override
  String get humAppliedToast => 'Melody added';

  @override
  String get humAppliedUndo => 'Undo';

  @override
  String get padAdd => 'Pad';

  @override
  String padSoundTitle(String key) {
    return 'Pad sound · $key';
  }

  @override
  String get padSoundOpen => 'Change the pad\'s sound';

  @override
  String get padSoundBasic => 'Built-in sounds';

  @override
  String get padSoundMine => 'My sounds';

  @override
  String get padSoundSoon => 'Coming later';

  @override
  String get padSoundUsed => 'Another pad has this sound';

  @override
  String get padRemove => 'Remove this pad';

  @override
  String get vocalRec => 'Record';

  @override
  String get vocalRecStop => 'Stop';

  @override
  String get vocalRecAgain => 'Record again';

  @override
  String get vocalRecHint => 'Press record: it starts after the count-in';

  @override
  String get vocalRecNoBacking => 'Recorded without the backing and the click';

  @override
  String get vocalRangeSection => 'This section';

  @override
  String get vocalRangeSong => 'Whole song';

  @override
  String get vocalRangeSongOff => 'For songs with more than one section';

  @override
  String get vocalSoundNone => 'No effects';

  @override
  String vocalSoundEffects(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n effects',
      one: '1 effect',
    );
    return '$_temp0';
  }

  @override
  String vocalSongBars(String name, int bars) {
    String _temp0 = intl.Intl.pluralLogic(
      bars,
      locale: localeName,
      other: '$bars bars',
      one: '1 bar',
    );
    return '$name $_temp0';
  }

  @override
  String get vocalViewSound => 'Sound';

  @override
  String get vocalViewRecord => 'Record';

  @override
  String get vocalPresets => 'Presets';

  @override
  String get vocalPresetsHint => 'Pick one: the effects change at once';

  @override
  String get vocalSoundNextTake => 'The next recording gets this sound';

  @override
  String get vocalAutotuneSub => 'Tunes the pitch';

  @override
  String get vocalAutotuneOff => 'Off';

  @override
  String get vocalAutotuneOffSub => 'The pitch is left as it is';

  @override
  String get vocalNeedsInternet => 'needs an internet connection';

  @override
  String get vocalEffects => 'Effects';

  @override
  String get vocalFxAdd => 'Add effect';

  @override
  String get vocalFxAddTaken => 'The dimmed ones are already on.';

  @override
  String vocalFxRemove(String name) {
    return 'Remove $name';
  }

  @override
  String get vocalFxReset => 'Back to the original take';

  @override
  String get vocalFxAmountHint => 'For the next effect you add';

  @override
  String get vocalPreview => 'Listen';

  @override
  String get vocalPreviewFx => 'Processed';

  @override
  String get vocalGoRecord => 'Go and record';

  @override
  String get vocalSoundBusy => 'Changing the sound';

  @override
  String get vocalSoundFailed => 'Could not change the sound';

  @override
  String get vocalSoundNotApplied =>
      'The sound could not be put on; the recording is in without it';

  @override
  String get vocalDevice => 'Device settings';

  @override
  String get vocalDeviceMic => 'Microphone';

  @override
  String get vocalDeviceBacking => 'I am listening on headphones';

  @override
  String get vocalDeviceBackingHint =>
      'On: the backing and the click play while you record. Through speakers they get into the recording.';

  @override
  String get guitarViewSound => 'Sound';

  @override
  String get guitarViewRecord => 'Record';

  @override
  String get guitarConnected => 'Instrument';

  @override
  String get guitarNoDevice => 'Choose your instrument';

  @override
  String get guitarListen => 'Listen';

  @override
  String get guitarListenOn => 'Listening';

  @override
  String get guitarDevice => 'Device settings';

  @override
  String get guitarPickFirst => 'Choose your instrument first.';

  @override
  String get guitarNothingRecorded => 'Nothing was recorded';

  @override
  String get guitarAudioLost =>
      'The audio connection was lost; the recording stopped';

  @override
  String get guitarOutputSound => 'Output sound';

  @override
  String get guitarOutputAmp => 'Guitar amp';

  @override
  String get guitarOutputAmpSub => 'Through the pedalboard';

  @override
  String get guitarOutputHint =>
      'You hear this sound while you play, and it is what gets recorded.';

  @override
  String get guitarOutputBass => 'Bass';

  @override
  String get guitarOutputViolin => 'Violin';

  @override
  String get guitarOutputCello => 'Cello';

  @override
  String get guitarOutputSoon => 'Coming later';

  @override
  String get guitarGoRecord => 'Go and record';

  @override
  String guitarSoundChip(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Guitar amp · $n pedals',
      one: 'Guitar amp · 1 pedal',
    );
    return '$_temp0';
  }

  @override
  String get guitarSongRangeOff =>
      'Instrument takes are a section each for now';

  @override
  String get saveStateDirty => 'Not saved';

  @override
  String saveStateSaved(String time) {
    return 'Saved · $time';
  }

  @override
  String get saveStateSavedPlain => 'Saved';

  @override
  String saveStateAuto(String time) {
    return 'Auto-saved · $time';
  }

  @override
  String get saveStateFailed => 'Could not save';

  @override
  String get saveStateRetry => 'Save again';

  @override
  String get backupMake => 'Make a backup file';

  @override
  String get backupMakeHint => 'A working file you can open again later';

  @override
  String get backupOpen => 'Open a backup file';

  @override
  String get cardExportHint => 'As music files (audio · MIDI · stems)';

  @override
  String get songsSelectTip => 'Select several songs';

  @override
  String get songsAccountTip => 'Account';

  @override
  String get settingsLegal => 'Terms and policies';

  @override
  String get exportScope => 'Range';

  @override
  String get exportScopeSong => 'Whole song';

  @override
  String exportScopeSection(String name) {
    return 'This section only ($name)';
  }

  @override
  String get exportAudio => 'Audio';

  @override
  String get exportAudioDesc =>
      'A music file you can play right away. Use it to send to a friend or to upload.';

  @override
  String get exportWavHint => 'WAV sounds best and makes a big file.';

  @override
  String get exportMp3Hint => 'MP3 makes a small file that is easy to send.';

  @override
  String get exportMidi => 'MIDI file';

  @override
  String get exportMidiDesc =>
      'A file with the notes only, not the sound. Use it to carry on in another music program (DAW). Recorded sound is not included.';

  @override
  String get exportStems => 'Stems';

  @override
  String get exportStemsDesc =>
      'One audio file for each track. Use them to shape each track\'s sound in another program.';

  @override
  String get exportGo => 'Export';

  @override
  String get exportRetry => 'Try again';

  @override
  String get exportCancel => 'Cancel';

  @override
  String get exportMakingAudio => 'Making the audio';

  @override
  String get exportMakingMp3 => 'Turning it into MP3';

  @override
  String get exportMakingMidi => 'Making the MIDI file';

  @override
  String get exportMakingStems => 'Making the stems';

  @override
  String exportDone(String name) {
    return 'Exported · $name';
  }

  @override
  String exportDoneStems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Exported · $count stems',
      one: 'Exported · 1 stem',
    );
    return '$_temp0';
  }

  @override
  String get exportOpenFolder => 'Open folder';

  @override
  String get exportProOnly => 'Export is part of PRO';

  @override
  String get exportFailedWrite => 'Could not save there. Pick another folder.';

  @override
  String get exportFailedMp3 =>
      'This PC cannot make MP3 files. Export as WAV instead.';

  @override
  String get exportFailedNothing => 'There is no track to export.';

  @override
  String get exportWavType => 'WAV audio';

  @override
  String get exportMp3Type => 'MP3 audio';

  @override
  String get exportMidiType => 'MIDI file';

  @override
  String get backupType => 'HumTrack backup file';

  @override
  String backupMadeAt(String name) {
    return 'Backup file made · $name';
  }

  @override
  String backupMadeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Made $count backup files',
      one: 'Made 1 backup file',
    );
    return '$_temp0';
  }

  @override
  String get mySoundEmpty => 'Nothing here yet. Record a clap or your voice.';

  @override
  String get mySoundRecord => 'Record';

  @override
  String get mySoundFromFile => 'From a file';

  @override
  String get mySoundExportKit => 'Export my sounds (.sf2)';

  @override
  String mySoundSeconds(String seconds) {
    return '$seconds s';
  }

  @override
  String get mySoundPlay => 'Listen';

  @override
  String get mySoundOnlyInSong => 'Only in this song';

  @override
  String get mySoundAdopt => 'Add to my sounds';

  @override
  String get mySoundMissing => 'The sound is missing';

  @override
  String mySoundFull(int count) {
    return 'My sounds are full ($count)';
  }

  @override
  String get mySoundRecording => 'Recording';

  @override
  String get mySoundStarting => 'Getting the microphone ready';

  @override
  String get mySoundRecordHint =>
      'Make the sound for the pad. It records up to 5 seconds.';

  @override
  String get mySoundStop => 'Stop';

  @override
  String get mySoundMicDenied =>
      'The microphone can\'t be used. Allow microphone access in Windows settings.';

  @override
  String get mySoundMicFailed =>
      'The recording failed. Check that a microphone is connected.';

  @override
  String get mySoundReviewTitle => 'Listen, change it, put it on the pad';

  @override
  String mySoundTrimmed(String seconds) {
    return 'The quiet ends were cut off · $seconds s';
  }

  @override
  String get mySoundTooQuiet => 'That was too quiet. Please record it again.';

  @override
  String get mySoundName => 'Name';

  @override
  String get mySoundDefaultName => 'My sound';

  @override
  String get mySoundAgain => 'Record again';

  @override
  String get mySoundKeep => 'Put on the pad';

  @override
  String get mySoundSaveFailed =>
      'The sound could not be saved. Check the free space.';

  @override
  String get mySoundAgainTitle => 'Change the sound again';

  @override
  String mySoundLength(String seconds) {
    return 'Length · $seconds s';
  }

  @override
  String get mySoundDragHint => 'Drag the lines to cut';

  @override
  String get mySoundChange => 'Change the sound';

  @override
  String get mySoundReset => 'Reset';

  @override
  String get mySoundPitch => 'Pitch';

  @override
  String get mySoundSpeed => 'Speed';

  @override
  String get mySoundTone => 'Tone';

  @override
  String get mySoundLevel => 'Level';

  @override
  String get mySoundToneMuffled => 'Muffled';

  @override
  String get mySoundToneNormal => 'Normal';

  @override
  String get mySoundToneClear => 'Clear';

  @override
  String get mySoundReverse => 'Reverse';

  @override
  String get mySoundFadeOut => 'Fade out';

  @override
  String get mySoundReverb => 'Reverb';

  @override
  String get mySoundReplace => 'Change it';

  @override
  String get mySoundOtherFile => 'Another file';

  @override
  String get mySoundFileCut =>
      'Only the first 5 seconds of the file were taken';

  @override
  String get mySoundFileBad =>
      'This file can\'t be read. Pick a 16-bit WAV or an MP3.';

  @override
  String get mySoundFileType => 'Sound files';

  @override
  String get mySoundMore => 'More';

  @override
  String get mySoundEditAgain => 'Change again';

  @override
  String get mySoundDelete => 'Delete';

  @override
  String mySoundDeleteAsk(String name) {
    return 'Delete \"$name\" from my sounds? Songs that use it keep playing it.';
  }

  @override
  String get mySoundLibrary => 'My sounds';

  @override
  String mySoundCount(int count) {
    return '$count';
  }

  @override
  String get mySoundKitName => 'HumTrack my sounds';

  @override
  String get mySoundKitType => 'SoundFont';

  @override
  String get mySoundKitFailed =>
      'The export failed. Check the place you are saving to.';

  @override
  String get payTitlePro => 'HumTrack PRO';

  @override
  String get payBenefitSongs => 'As many songs as you like';

  @override
  String payBenefitSongsSub(int n) {
    return 'The free plan stops at $n songs';
  }

  @override
  String get payBenefitExport => 'Export';

  @override
  String get payBenefitExportSub => 'Audio (WAV · MP3) · MIDI · stems';

  @override
  String get payBenefitCloud => 'Automatic cloud backup';

  @override
  String get payBenefitCloudSub =>
      'Sign in on another computer or phone and your songs are there';

  @override
  String get payWebSoon =>
      'Paying on the PC is not ready yet. Subscribe in the phone app and the same account is PRO on the PC too.';

  @override
  String get payHaveSub => 'I already subscribed on my phone · Sign in';

  @override
  String get payCheckAgain => 'Check my subscription again';

  @override
  String get payNoSub => 'This account has no subscription.';

  @override
  String get payCheckFailed =>
      'That could not be checked. Check your internet connection.';

  @override
  String get payNowPro => 'You are on PRO.';

  @override
  String get acctTitleDesktop => 'Account';

  @override
  String get acctSubscribeTitle => 'Sign in to subscribe';

  @override
  String get acctSubscribeSub =>
      'The subscription belongs to your account. Signed in, you are PRO on other computers and phones too.';

  @override
  String get acctPlanYearly => 'PRO · yearly';

  @override
  String get acctPlanMonthly => 'PRO · monthly';

  @override
  String get acctPlanPro => 'PRO';

  @override
  String get acctPlanTrial => 'PRO · free trial';

  @override
  String get acctPlanCancelled => 'PRO · cancelled';

  @override
  String acctPlanFree(int n) {
    return 'Free · up to $n songs';
  }

  @override
  String acctNextBilling(String date) {
    return 'Next payment $date';
  }

  @override
  String acctTrialBilling(String date) {
    return 'Payment starts on $date';
  }

  @override
  String acctUntil(String date) {
    return 'Yours until $date';
  }

  @override
  String acctEnded(String date) {
    return 'PRO ended on $date';
  }

  @override
  String get acctManage => 'Manage subscription';

  @override
  String get acctManageNote =>
      'Manage it in the store you subscribed in (App Store · Google Play).';

  @override
  String get acctResubscribe => 'Subscribe again';

  @override
  String get acctLearnPro => 'See what PRO gives';

  @override
  String get acctChecked => 'Subscription last checked';

  @override
  String acctCheckedToday(String time) {
    return 'Today $time';
  }

  @override
  String get acctCheckedNever => 'Not checked yet';

  @override
  String proOfflineLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days more days',
      one: '1 more day',
    );
    return 'Your subscription could not be checked (no internet). PRO keeps working for $_temp0.';
  }

  @override
  String get proOfflineLapsed =>
      'Your subscription could not be checked for 7 days, so the app is on the free plan. Connect to the internet and check again.';

  @override
  String get proOfflineRetry => 'Check again';

  @override
  String get exportFreeOnce => 'You can export once for free';

  @override
  String get exportFreeUsed => 'You have used your free export';

  @override
  String get exportFreeSignIn => 'Sign in to export once for free';

  @override
  String get acctFreeExportTitle => 'Sign in to export for free';

  @override
  String get acctFreeExportSub =>
      'The free export is once per account. Sign in and it is yours.';

  @override
  String get cloudAutoTitle => 'Automatic cloud backup';

  @override
  String cloudAutoAllDone(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'All $n songs are backed up',
      one: 'Your song is backed up',
    );
    return '$_temp0';
  }

  @override
  String get cloudAutoNone => 'No songs to back up yet';

  @override
  String cloudAutoWorking(int n) {
    return 'Uploading $n';
  }

  @override
  String cloudAutoFailedCount(int n) {
    return '$n could not be uploaded';
  }

  @override
  String cloudAutoElsewhereCount(int n) {
    return '$n changed on another device';
  }

  @override
  String get cloudAutoOff =>
      'Off. You can back up songs one by one from the song menu.';

  @override
  String get cloudAutoOpen => 'See cloud songs';

  @override
  String get cloudBadgeDone => 'Backed up to the cloud';

  @override
  String get cloudBadgeUploading => 'Uploading to the cloud';

  @override
  String get cloudBadgeWaiting => 'Will upload to the cloud soon';

  @override
  String get cloudBadgeRetry => 'Click to try again';

  @override
  String get cloudElsewhereTitle => 'This song was changed on another device';

  @override
  String get cloudElsewhereBody =>
      'This PC\'s song stays as it is, and the song from the other device arrives as a new song. Both stay in the cloud.';

  @override
  String get cloudElsewhereGet => 'Get it as a new song';

  @override
  String get cloudElsewhereLater => 'Later';

  @override
  String get gridLockedNotes => 'Locked notes';

  @override
  String get gridOctaveDown => 'Octave −';

  @override
  String get gridOctaveUp => 'Octave +';

  @override
  String get gridLengthShorter => 'Length −';

  @override
  String get gridLengthLonger => 'Length +';

  @override
  String get gridMixedValues => 'Mixed';

  @override
  String get gridPitch => 'Pitch';

  @override
  String get gridPalmMute => 'Palm mute';

  @override
  String get gridHarmonics => 'Harmonics';

  @override
  String get gridVelocity => 'Velocity';

  @override
  String get gridEditingTools => 'Editing tools';

  @override
  String get gridPaste => 'Paste';

  @override
  String get gridScaleSnap => 'Scale snap';

  @override
  String get gridChordStamp => 'Chord stamp';

  @override
  String get gridMoveOnTheGrid => 'Move on the grid';

  @override
  String get gridMoveFreely => 'Move freely';

  @override
  String get gridSelectedNotes => 'Selected notes';

  @override
  String get gridNoNotesToAdd => 'No notes to add.';

  @override
  String get gridNoNotesToSplit => 'No notes to split.';

  @override
  String get gridNoNotesToGlue => 'No notes to glue.';

  @override
  String get gridSplit => 'Split';

  @override
  String get gridAtPlayhead => 'At playhead';

  @override
  String get gridAtMiddle => 'At middle';

  @override
  String get gridChop => 'Chop';

  @override
  String get gridNoChordsToArpeggiate => 'No chords to arpeggiate.';

  @override
  String get gridNoChordsToConvert => 'No chords to convert.';

  @override
  String get gridStringsAssigned => 'Strings assigned.';

  @override
  String get gridNothingToRing => 'Nothing to ring. Assign strings first.';

  @override
  String get gridNoRoomToDuplicate =>
      'Not enough room to duplicate in this section.';

  @override
  String get gridNoRoomToPaste =>
      'Not enough room. Click an earlier empty position.';

  @override
  String get gridEnlargeEditor => 'Enlarge editor';

  @override
  String get gridGuitarTool => 'Guitar';

  @override
  String get gridDrawTool => 'Draw';

  @override
  String get gridSelectTool => 'Select';

  @override
  String get gridEraserTool => 'Eraser';

  @override
  String get gridMultiSelect => 'Multi';

  @override
  String get gridSelectHint => 'Click notes · drag empty space to select';

  @override
  String get gridVelocityLane => 'Velocity lane';

  @override
  String get gridToolsOneRow => 'One tool row ▴';

  @override
  String get gridToolsTwoRows => 'Two tool rows ▾';

  @override
  String get gridGridSnap => 'Grid snap';

  @override
  String get gridFreeMove => 'Free move';

  @override
  String get gridDefaultValue => 'Default';

  @override
  String get gridQuantize => 'Quantize';

  @override
  String get gridChordBelow => 'Chord below';

  @override
  String get gridGuitarStroke => 'Guitar stroke';

  @override
  String get gridArpeggiate => 'Arpeggiate';

  @override
  String get gridLegato => 'Legato';

  @override
  String get gridChance => 'Chance';

  @override
  String get gridVariation => 'Variation';

  @override
  String get gridUnlockNotes => 'Unlock';

  @override
  String get chordTypeDiatonic => 'Diatonic';

  @override
  String get chordTypeDiatonic7 => 'Diatonic 7';

  @override
  String get chordTypePower => '5';

  @override
  String get chordTypeMajor => 'Maj';

  @override
  String get chordTypeMinor => 'm';

  @override
  String get arpStyleUp => 'Up';

  @override
  String get arpStyleDown => 'Down';

  @override
  String get arpStyleUpDown => 'Up-Down';

  @override
  String get arpStyleDownUp => 'Down-Up';

  @override
  String get arpStyleRandom => 'Random';

  @override
  String get vocalFxGate => 'Noise gate';

  @override
  String get vocalFxDeess => 'De-esser';

  @override
  String get vocalFxSaturation => 'Warm saturation';

  @override
  String get vocalFxChorus => 'Chorus';

  @override
  String get vocalFxDoubler => 'Doubler';

  @override
  String get vocalFxFlanger => 'Flanger';

  @override
  String get vocalFxTelephone => 'Telephone';

  @override
  String get vocalFxLofi => 'Lo-fi';

  @override
  String get vocalFxTremolo => 'Tremolo';

  @override
  String get vocalFxRobot => 'Robot tone';

  @override
  String get vocalPresetClean => 'Clean vocal';

  @override
  String get vocalPresetWarm => 'Warm vocal';

  @override
  String get vocalPresetDouble => 'Thick double';

  @override
  String get vocalPresetChoral => 'Rich chorus';

  @override
  String get vocalPresetPhone => 'Phone call';

  @override
  String get vocalPresetCassette => 'Old tape';

  @override
  String get vocalPresetRobot => 'Robot vocal';

  @override
  String get vocalPresetUnderwater => 'Underwater';

  @override
  String get sustainReasonChordChange => 'chord change';

  @override
  String get sustainReasonRest => 'rest/cut';

  @override
  String get sustainReasonNoStroke => 'no stroke';

  @override
  String get sustainReasonArticulation => 'technique';

  @override
  String get sustainReasonLockedMuted => 'locked/muted';

  @override
  String get sustainReasonNoString => 'no string';

  @override
  String get sustainReasonConflict => 'conflict';

  @override
  String get sustainReasonAlreadyConnected => 'already connected';

  @override
  String get sustainReasonSectionEnd => 'section end';

  @override
  String get sustainReasonPartialSelection => 'partial selection';

  @override
  String get sustainReasonSelectionBoundary => 'selection boundary';

  @override
  String sustainSummaryHead(int extended, int kept) {
    return 'Extended $extended · kept $kept';
  }

  @override
  String sustainSummaryWithReasons(String head, String reasons) {
    return '$head ($reasons)';
  }

  @override
  String sustainReasonCount(String reason, int count) {
    return '$reason $count';
  }

  @override
  String gridSelectedCount(int count) {
    return '$count selected';
  }

  @override
  String gridTechniqueCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes left their technique range and are normal now.',
      one: '1 note left its technique range and is normal now.',
    );
    return '$_temp0';
  }

  @override
  String gridStackedNotes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count same-pitch notes now share a start (not merged).',
      one: '1 same-pitch note now shares a start (not merged).',
    );
    return '$_temp0';
  }

  @override
  String gridSplitParts(int parts) {
    return '$parts parts';
  }

  @override
  String gridArticulationResult(int applied, int outOfRange, int noChannel) {
    return 'Applied $applied, out of range $outOfRange, no channel $noChannel';
  }

  @override
  String gridHarmonicSpot(int string, int fret) {
    return 'string $string fret $fret';
  }

  @override
  String get gridHarmonicNotNatural =>
      'Not a natural-harmonic position / unknown (the tone approximation still applies)';

  @override
  String gridHarmonicSpots(String list) {
    return 'Natural-harmonic position: $list (information only)';
  }

  @override
  String gridStringsUnassigned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes could not be placed (marked, not moved).',
      one: '1 note could not be placed (marked, not moved).',
    );
    return '$_temp0';
  }

  @override
  String gridSustainNothing(String summary) {
    return 'Nothing to extend. Only stroked chords struck again with the same notes on the same strings are joined. $summary';
  }

  @override
  String gridStringRefused(int string, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count notes kept their string: string $string cannot play them, or another note of the chord uses it.',
      one:
          '1 note kept its string: string $string cannot play it, or another note of the chord uses it.',
    );
    return '$_temp0';
  }

  @override
  String gridVelocityValue(String value) {
    return 'Velocity $value';
  }

  @override
  String gridQuantizeValue(String value) {
    return 'Quantize $value';
  }

  @override
  String gridChordBelowType(String type) {
    return 'Chord below $type';
  }

  @override
  String gridNoString(int count) {
    return 'No string $count';
  }

  @override
  String gridChanceValue(int percent) {
    return 'Chance $percent%';
  }

  @override
  String gridVariationValue(String value) {
    return 'Variation $value';
  }

  @override
  String strokeScopeSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Applies to $count selected notes',
      one: 'Applies to 1 selected note',
    );
    return '$_temp0';
  }

  @override
  String get strokeScopeTrack => 'Nothing selected = whole track';

  @override
  String get strokeSpreadDown => '↓ Spread';

  @override
  String get strokeSpreadUp => '↑ Spread';

  @override
  String get strokeFalloff => 'Falloff';

  @override
  String get strokeAccentDown => '↓ Accent';

  @override
  String get strokeAccentUp => '↑ Accent';

  @override
  String get strokeSpreadNote =>
      'Spread is stored in beats at the current BPM. Re-apply after a tempo change to recompute it.';

  @override
  String get strokeBackToNormal => 'Back to normal';

  @override
  String get strokeApplyDown => 'Apply ↓';

  @override
  String get strokeApplyUp => 'Apply ↑';

  @override
  String get strokeApplyPattern => 'Apply pattern';

  @override
  String get strokeTechnique => 'Technique';

  @override
  String get strokeTechniqueNormal => 'Normal';

  @override
  String get strokeTechniqueShort => 'Short';

  @override
  String get strokeTechniquePalmTone => 'Palm-mute tone (approx.)';

  @override
  String get strokeTechniqueHarmonicTone => 'Harmonic tone (approx.)';

  @override
  String strokeTechniqueNote(
    int ms,
    int palmLo,
    int palmHi,
    int harmonicLo,
    int harmonicHi,
  ) {
    return 'Short: the same guitar sound, cut to $ms ms (not palm mute).\nPalm-mute tone: approximation with the GM muted (electric) guitar tone, not a recorded nylon palm mute. Range MIDI $palmLo–$palmHi.\nHarmonic tone: approximation with the GM harmonics tone, sounding pitch MIDI $harmonicLo–$harmonicHi only (others are not changed).';
  }

  @override
  String get strokeStringsTitle =>
      'Guitar strings (standard tuning, 1 = high E)';

  @override
  String get strokeKeepStringsRinging => 'Keep strings ringing';

  @override
  String get strokeUndoRinging => 'Undo ringing';

  @override
  String get strokeHideStringNumbers => 'Hide string numbers';

  @override
  String get strokeShowStringNumbers => 'Show string numbers';

  @override
  String get strokeKeepRingingNote =>
      'Keep strings ringing: each string rings until the same chord is struck again. Chord changes and rests are left as they are.';

  @override
  String get strokeSetString => 'Set string';

  @override
  String get strokeStringAuto => 'Auto';

  @override
  String get strokeStringRulesNote =>
      'Striking a string again stops its previous note; other strings keep ringing. The same pitch on two strings (unison) cannot overlap on one MIDI channel, so the earlier note ends where the later one starts. Notes that do not fit are marked, never moved.';

  @override
  String get strokeGrooveNote =>
      'This track has a groove. Ring and string stops are computed on the note data, and the groove moves onsets at playback and export, so a stop can shift by up to the groove\'s offset.';

  @override
  String strokeToneUnavailable(String techniques) {
    return 'Tone approximation unavailable (no free channel): those notes play as normal.';
  }

  @override
  String strokeTechniqueJoin(String first, String second) {
    return '$first · $second';
  }

  @override
  String strokeApplyPatternNamed(String pattern) {
    return 'Apply pattern $pattern';
  }

  @override
  String get guitarBoardCouldNotSaveTryAgain => 'Could not save. Try again.';

  @override
  String get guitarBoardOutputDevice => 'Output device';

  @override
  String get guitarBoardGuitarInput => 'Guitar input';

  @override
  String get guitarBoardNoDevices => 'No devices';

  @override
  String get guitarBoardSelectDevice => 'Select device';

  @override
  String get guitarBoardBackToPedalboard => 'Back to pedalboard';

  @override
  String get guitarBoardRefreshDevices => 'Refresh devices';

  @override
  String get guitarBoardCheckInput => 'Check input';

  @override
  String get guitarBoardListenOnSelectedOutput => 'Listen on selected output';

  @override
  String get guitarBoardStopAudio => 'Stop audio';

  @override
  String get guitarBoardGuitarInputLevel => 'Guitar input level';

  @override
  String get guitarBoardAppOutputLevel => 'App output level';

  @override
  String get guitarBoardAudioStoppedCheckYourDevicesBefore =>
      'Audio stopped. Check your devices before listening again.';

  @override
  String guitarBoardFinishRecording(String seconds) {
    return 'Finish recording  ${seconds}s';
  }

  @override
  String get guitarBoardRecordThisSection => 'Record this section';

  @override
  String guitarBoardSaveTake(String seconds) {
    return 'Save to song  ${seconds}s';
  }

  @override
  String get guitarBoardDiscardTake => 'Discard take';

  @override
  String get guitarBoardMonitorGain => 'Monitor gain';

  @override
  String get guitarPedalOverdrive => 'Overdrive';

  @override
  String get guitarPedalDistortion => 'Distortion';

  @override
  String get guitarPedalAmp => 'Amp';

  @override
  String get guitarDetailEchoMix => 'Echo mix';

  @override
  String get guitarDetailDrive => 'Drive';

  @override
  String get guitarDetailLevel => 'Level';

  @override
  String get guitarDetailDelayTime => 'Delay time';

  @override
  String get guitarDetailFeedback => 'Feedback';

  @override
  String get guitarDetailThreshold => 'Threshold';

  @override
  String get guitarDetailRelease => 'Release';

  @override
  String get guitarDetailGain => 'Gain';

  @override
  String get guitarDetailBass => 'Bass';

  @override
  String get guitarDetailMiddle => 'Middle';

  @override
  String get guitarDetailTreble => 'Treble';

  @override
  String get guitarDetailMaster => 'Master';

  @override
  String get guitarDetailHold => 'Hold';

  @override
  String get guitarDetailRate => 'Rate';

  @override
  String get guitarDetailDepth => 'Depth';

  @override
  String get guitarDetailMix => 'Mix';

  @override
  String get guitarDetailDecay => 'Decay';

  @override
  String get guitarDetailDamping => 'Damping';

  @override
  String get guitarBoardTurnOff => 'Turn off';

  @override
  String get guitarBoardTurnOn => 'Turn on';

  @override
  String get guitarBoardControls => 'controls';

  @override
  String get guitarBoardPedalLibrary => 'Pedal library';

  @override
  String get guitarBoardRemoveFromBoard => 'Remove from board';

  @override
  String get guitarBoardAddToBoard => 'Add to board';

  @override
  String get guitarBoardOn => 'On';

  @override
  String get guitarBoardOff => 'Off';

  @override
  String get guitarBoardAmpControls => 'Amp controls';

  @override
  String get guitarBoardAmpPower => 'Amp power';

  @override
  String get guitarBoardAddAPedalFromTheLibrary =>
      'Add a pedal from the library.';

  @override
  String get guitarBoardGuitarPedalboard => 'Guitar pedalboard';

  @override
  String get guitarBoardLibrary => 'Library';

  @override
  String get guitarBoardAudioStoppedCheckDevicesInInstrument =>
      'Audio stopped. Check devices in Instrument.';

  @override
  String guitarPedalTurnOff(String pedal) {
    return '$pedal · Turn off';
  }

  @override
  String guitarPedalTurnOn(String pedal) {
    return '$pedal · Turn on';
  }

  @override
  String guitarPedalControls(String pedal) {
    return '$pedal controls';
  }

  @override
  String guitarPedalRemove(String pedal) {
    return '$pedal · Remove from board';
  }

  @override
  String guitarPedalAdd(String pedal) {
    return '$pedal · Add to board';
  }

  @override
  String get midiImportCouldNotOpenMidi => 'Could not open MIDI';

  @override
  String get midiImportNewTrack => 'New track';

  @override
  String get midiImportSkipPart => 'Skip';

  @override
  String get midiImportNoTrackArticulation =>
      'New track unavailable: the free channel is used by a guitar articulation voice.';

  @override
  String get midiImportNoTrackSections =>
      'New track unavailable: sections have different added tracks.';

  @override
  String get midiImportNoTrackChannels =>
      'New track unavailable: every independent instrument channel is in use.';

  @override
  String get midiImportNotInsertable =>
      'Files with tempo changes or non-4/4 meter cannot be added (inspection only).';

  @override
  String midiImportTempoKept(int bpm) {
    return 'The song tempo ($bpm) is kept. Bar positions stay the same; only the speed follows the song.';
  }

  @override
  String midiImportAllInKey(String root, String scale) {
    return 'Every note fits the song key ($root $scale).';
  }

  @override
  String midiImportOutsideKey(String root, String scale, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count notes are outside the song key ($root $scale) — not changed automatically. Use [Fit to scale] in the grid if needed.',
      one:
          '1 note is outside the song key ($root $scale) — not changed automatically. Use [Fit to scale] in the grid if needed.',
    );
    return '$_temp0';
  }

  @override
  String get midiImportInstrumentsNote =>
      'Existing track instruments are not changed. The file\'s GM instruments are for reference.';

  @override
  String get midiImportUseFileInstrument =>
      'Use the file instrument for new tracks';

  @override
  String get midiImportTitleSection => 'MIDI passage as new section';

  @override
  String get midiImportTitlePassage => 'Import MIDI passage';

  @override
  String get midiImportStartBar => 'Start bar (1-based)';

  @override
  String midiImportBars(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bars',
      one: '1 bar',
    );
    return '$_temp0';
  }

  @override
  String get midiImportPartToTrack => 'Part → track';

  @override
  String get midiImportPartsToImport => 'Parts to import';

  @override
  String get midiImportWhatComes =>
      'Imports pitch, velocity and timing. Source automation, effects and timbres are not reproduced exactly.';

  @override
  String get midiImportViewDifferences => 'View differences';

  @override
  String get midiImportAddAsNewSection => 'Add as new section';

  @override
  String get midiImportImportAsNewSong => 'Import as new song';

  @override
  String midiImportOpenFailed(String error) {
    return 'Could not open MIDI: $error';
  }

  @override
  String grooveTitleFor(String track) {
    return 'Groove — $track';
  }

  @override
  String grooveAmountValue(int percent) {
    return 'Amount $percent%';
  }

  @override
  String grooveTimingValue(int percent) {
    return 'Timing $percent%';
  }

  @override
  String grooveVelocityValue(int percent) {
    return 'Velocity $percent%';
  }

  @override
  String grooveQuantizeValue(int percent) {
    return 'Quantize $percent%';
  }

  @override
  String get grooveSwingNote =>
      'The Swing knob applies to tracks without a groove. Grooves change playback only; notes stay as written.';

  @override
  String get grooveGrooveName => 'Groove name';

  @override
  String get grooveScopeSection => 'This section';

  @override
  String get grooveNone => 'None (Swing)';

  @override
  String get grooveClearOverride => 'Use the song groove here';

  @override
  String get grooveMakeLength => 'Length';

  @override
  String get grooveFromLastTake => 'From the last take';

  @override
  String get grooveFromTrack => 'From this track';

  @override
  String get editGuitarInputLabel => 'Guitar IN';

  @override
  String get editRecordFullSection =>
      'Recording uses the full section. Audition range loop turned off.';

  @override
  String get editLoopListenTitle => 'Loop · listen to a part';

  @override
  String get grooveTooFewBeats => 'Too few beats.';

  @override
  String grooveDefaultName(int number) {
    return 'My groove $number';
  }

  @override
  String get editTimelineHidden => 'Timeline hidden';

  @override
  String get editEditorEnlarged => 'Editor enlarged';

  @override
  String get editShowTimeline => 'Show timeline';

  @override
  String midiSectionAdded(String name, int notes, int skipped, int outOfScale) {
    return 'Added section \'$name\' · $notes notes · $skipped skipped · $outOfScale out of scale';
  }

  @override
  String get sectionDuplicateLinked => 'Duplicate (edits together)';

  @override
  String get sectionMakeUnique => 'Make unique';

  @override
  String get editRecordGuitar => 'Record guitar';

  @override
  String drumStackedHits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hits now share a row and position (not merged).',
      one: '1 hit now shares a row and position (not merged).',
    );
    return '$_temp0';
  }

  @override
  String drumVelocityValue(int value) {
    return 'Velocity $value';
  }

  @override
  String laneNoteChance(String note, int percent) {
    return '$note · $percent%';
  }

  @override
  String laneNoteVelocity(String note, String velocity) {
    return '$note · $velocity';
  }

  @override
  String laneLocked(String detail) {
    return '$detail · Locked';
  }

  @override
  String get drumToolDraw => 'Draw';

  @override
  String get drumToolSelect => 'Select';

  @override
  String get laneHintSimple => 'Drag a bar up or down';

  @override
  String get laneHintSelect => 'Select notes, then drag a bar up/down';

  @override
  String get lanePlayChance => 'Play chance';

  @override
  String get laneHelp =>
      'Hollow heads use default velocity. For chords, select notes in the roll first. Group edits keep relative velocities.';

  @override
  String get workspaceTimeline => 'Timeline';

  @override
  String get workspaceFitLoop => 'Fit loop';

  @override
  String get workspaceFitAll => 'Fit';

  @override
  String get workspaceHideTimeline => 'Hide timeline';

  @override
  String get workspaceResizeTracks => 'Resize tracks and editor';

  @override
  String get workspaceResizeTracksHint =>
      'Drag up or down · double-tap to reset';

  @override
  String get workspaceResize => 'Resize workspace';

  @override
  String get workspaceResizeHint => 'Drag to resize · Double-click to reset';

  @override
  String get auditionRangeLoopOn => 'Range loop on';

  @override
  String get auditionFullLoop => 'Full loop';

  @override
  String get auditionBarsLabel => 'Bars';

  @override
  String quantizeStrengthValue(int percent) {
    return 'Strength $percent%';
  }

  @override
  String humanizeTimingValue(int percent) {
    return 'Timing $percent%';
  }

  @override
  String humanizeVelocityValue(int value) {
    return 'Velocity ±$value';
  }

  @override
  String arpOctavesValue(int count) {
    return 'Octaves $count';
  }

  @override
  String get auditionFirstBar => 'First bar';

  @override
  String get auditionLastBar => 'Last bar (inclusive)';

  @override
  String auditionSoloCompare(int count) {
    return 'Solo $count · compare full mix';
  }

  @override
  String get auditionClearSolo => 'Clear Solo';

  @override
  String get instrumentKeysPickAllowed =>
      'Choose a letter, number or punctuation key.';

  @override
  String get instrumentKeysTaken => 'This key is already assigned.';

  @override
  String get instrumentKeysTitle => 'Instrument keys';

  @override
  String get instrumentKeysHelp =>
      'Select a button, then press a new key. Bindings follow physical keyboard positions.';

  @override
  String get instrumentKeysReset => 'Reset';

  @override
  String get quantizeEndsToo => 'Quantize ends';

  @override
  String soloIssueQuiet(int min, int max) {
    return 'Velocity $min–$max/127 · may be very quiet';
  }

  @override
  String get arrangeHeaderTracks => 'Track · instrument';

  @override
  String get arrangeResizeLabels => 'Drag to resize track labels';

  @override
  String get arpSheetTitle => 'Arpeggiate';

  @override
  String get arpKeepChord => 'Keep the chord (muted)';

  @override
  String get chordSheetTitle => 'Chord type';

  @override
  String get chordSheetInversion => 'Inversion (click stamp)';

  @override
  String get gridZoomOutWheel => 'Zoom out (Ctrl+wheel)';

  @override
  String get gridZoomInWheel => 'Zoom in (Ctrl+wheel)';

  @override
  String sectionLinkedNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Edits apply to $count linked sections',
      one: 'Edits apply to 1 linked section',
    );
    return '$_temp0';
  }

  @override
  String get mixerGrooveChip => 'Groove';

  @override
  String get exportMidiTechniqueNote =>
      'The MIDI file keeps the sounding pitch and length of guitar techniques. Palm-mute and harmonic notes go on a separate channel so overlapping notes are not cut, but they use the track\'s GM sound. The tone approximations are only in WAV and stems.';

  @override
  String get editInstrumentLimit => 'Independent instrument limit reached.';
}
