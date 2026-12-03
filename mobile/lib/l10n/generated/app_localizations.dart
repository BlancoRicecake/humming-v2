import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ko.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L10n
/// returned by `L10n.of(context)`.
///
/// Applications need to include `L10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L10n.localizationsDelegates,
///   supportedLocales: L10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the L10n.supportedLocales
/// property.
abstract class L10n {
  L10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L10n of(BuildContext context) {
    return Localizations.of<L10n>(context, L10n)!;
  }

  static const LocalizationsDelegate<L10n> delegate = _L10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ko'),
  ];

  /// No description provided for @ok.
  ///
  /// In ko, this message translates to:
  /// **'확인'**
  String get ok;

  /// No description provided for @cancel.
  ///
  /// In ko, this message translates to:
  /// **'취소'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In ko, this message translates to:
  /// **'저장'**
  String get save;

  /// No description provided for @delete.
  ///
  /// In ko, this message translates to:
  /// **'삭제'**
  String get delete;

  /// No description provided for @rename.
  ///
  /// In ko, this message translates to:
  /// **'이름 바꾸기'**
  String get rename;

  /// No description provided for @retry.
  ///
  /// In ko, this message translates to:
  /// **'다시 시도'**
  String get retry;

  /// No description provided for @close.
  ///
  /// In ko, this message translates to:
  /// **'닫기'**
  String get close;

  /// No description provided for @done.
  ///
  /// In ko, this message translates to:
  /// **'완료'**
  String get done;

  /// No description provided for @apply.
  ///
  /// In ko, this message translates to:
  /// **'적용'**
  String get apply;

  /// No description provided for @menuLanguage.
  ///
  /// In ko, this message translates to:
  /// **'언어'**
  String get menuLanguage;

  /// No description provided for @accountSignIn.
  ///
  /// In ko, this message translates to:
  /// **'로그인'**
  String get accountSignIn;

  /// No description provided for @accountMenuManage.
  ///
  /// In ko, this message translates to:
  /// **'구독 관리'**
  String get accountMenuManage;

  /// No description provided for @withdrawHint.
  ///
  /// In ko, this message translates to:
  /// **'계정을 삭제하면 계정 데이터가 영구 삭제돼요.\nApp Store / Google Play 구독은 계정 삭제로 해지되지 않으니, 계속 결제되지 않도록 스토어에서 별도로 해지해 주세요.'**
  String get withdrawHint;

  /// No description provided for @looptapPaywallTriggerExport.
  ///
  /// In ko, this message translates to:
  /// **'내보내기는 Pro 전용 기능입니다 — 구독하시면 MIDI / 오디오를 저장할 수 있어요.'**
  String get looptapPaywallTriggerExport;

  /// No description provided for @looptapPaywallTriggerSongQuota.
  ///
  /// In ko, this message translates to:
  /// **'무료 플랜의 곡 개수 한도에 도달했어요. Pro 로 업그레이드하면 무제한으로 만들 수 있습니다.'**
  String get looptapPaywallTriggerSongQuota;

  /// No description provided for @loginFailedTitle.
  ///
  /// In ko, this message translates to:
  /// **'로그인 실패'**
  String get loginFailedTitle;

  /// No description provided for @appleSignInCta.
  ///
  /// In ko, this message translates to:
  /// **'Apple로 계속하기'**
  String get appleSignInCta;

  /// No description provided for @googleSignInCta.
  ///
  /// In ko, this message translates to:
  /// **'Google로 계속하기'**
  String get googleSignInCta;

  /// No description provided for @projectOptionRename.
  ///
  /// In ko, this message translates to:
  /// **'이름 바꾸기'**
  String get projectOptionRename;

  /// No description provided for @projectOptionDuplicate.
  ///
  /// In ko, this message translates to:
  /// **'복제'**
  String get projectOptionDuplicate;

  /// No description provided for @projectOptionExport.
  ///
  /// In ko, this message translates to:
  /// **'내보내기'**
  String get projectOptionExport;

  /// No description provided for @projectOptionDelete.
  ///
  /// In ko, this message translates to:
  /// **'삭제'**
  String get projectOptionDelete;

  /// No description provided for @projectDeleteTitle.
  ///
  /// In ko, this message translates to:
  /// **'\"{title}\" 삭제'**
  String projectDeleteTitle(String title);

  /// No description provided for @projectDeleteBody.
  ///
  /// In ko, this message translates to:
  /// **'로컬 파일이 영구 삭제돼요. 이 작업은 되돌릴 수 없어요.'**
  String get projectDeleteBody;

  /// No description provided for @termsTitle.
  ///
  /// In ko, this message translates to:
  /// **'서비스 약관'**
  String get termsTitle;

  /// No description provided for @privacyTitle.
  ///
  /// In ko, this message translates to:
  /// **'개인정보처리방침'**
  String get privacyTitle;

  /// No description provided for @refundScreenTitle.
  ///
  /// In ko, this message translates to:
  /// **'환불 정책'**
  String get refundScreenTitle;

  /// No description provided for @editMicPermNeededTitle.
  ///
  /// In ko, this message translates to:
  /// **'마이크 권한이 필요해요'**
  String get editMicPermNeededTitle;

  /// No description provided for @editOpenSettings.
  ///
  /// In ko, this message translates to:
  /// **'설정 열기'**
  String get editOpenSettings;

  /// No description provided for @editTransportOriginal.
  ///
  /// In ko, this message translates to:
  /// **'원본'**
  String get editTransportOriginal;

  /// No description provided for @editSaveSaving.
  ///
  /// In ko, this message translates to:
  /// **'저장 중...'**
  String get editSaveSaving;

  /// No description provided for @ctxActionCopy.
  ///
  /// In ko, this message translates to:
  /// **'복사'**
  String get ctxActionCopy;

  /// No description provided for @pendingStop.
  ///
  /// In ko, this message translates to:
  /// **'정지'**
  String get pendingStop;

  /// No description provided for @addTrackTitle.
  ///
  /// In ko, this message translates to:
  /// **'트랙 추가'**
  String get addTrackTitle;

  /// No description provided for @chordModeChord.
  ///
  /// In ko, this message translates to:
  /// **'코드'**
  String get chordModeChord;

  /// No description provided for @keyPickerMajor.
  ///
  /// In ko, this message translates to:
  /// **'메이저'**
  String get keyPickerMajor;

  /// No description provided for @keyPickerMinor.
  ///
  /// In ko, this message translates to:
  /// **'마이너'**
  String get keyPickerMinor;

  /// No description provided for @exportFailed.
  ///
  /// In ko, this message translates to:
  /// **'내보내기 실패: {err}'**
  String exportFailed(String err);

  /// No description provided for @metronomeTitle.
  ///
  /// In ko, this message translates to:
  /// **'메트로놈'**
  String get metronomeTitle;

  /// No description provided for @quantizeStrength.
  ///
  /// In ko, this message translates to:
  /// **'강도'**
  String get quantizeStrength;

  /// No description provided for @cardInstrumentFallback.
  ///
  /// In ko, this message translates to:
  /// **'악기'**
  String get cardInstrumentFallback;

  /// No description provided for @authErrIdentityBlockedGeneric.
  ///
  /// In ko, this message translates to:
  /// **'이미 다른 방법으로 가입된 이메일이에요.\n처음 가입했던 방법으로 로그인해 주세요.'**
  String get authErrIdentityBlockedGeneric;

  /// No description provided for @authErrIdentityBlockedSpecific.
  ///
  /// In ko, this message translates to:
  /// **'이미 {providers} 로 가입된 이메일이에요.\n{providers} 로 로그인해 주세요.'**
  String authErrIdentityBlockedSpecific(String providers);

  /// No description provided for @payTitle.
  ///
  /// In ko, this message translates to:
  /// **'HumTrack Pro'**
  String get payTitle;

  /// No description provided for @payBenefits.
  ///
  /// In ko, this message translates to:
  /// **'무제한 곡 만들기 (무료 플랜은 {n}곡까지) · WAV / MIDI / 스템 내보내기.'**
  String payBenefits(int n);

  /// 체험 만료 후 결제창/계정 시트 안내 — 왜 결제창이 뗴는지
  ///
  /// In ko, this message translates to:
  /// **'무료 체험이 {date}에 끝났어요. 계속 쓰려면 구독이 필요해요.'**
  String payLapsedTrial(String date);

  /// 구독 만료 후 결제창/계정 시트 안내
  ///
  /// In ko, this message translates to:
  /// **'구독이 {date}에 만료됐어요. 다시 구독하면 바로 이어서 쓸 수 있어요.'**
  String payLapsedSub(String date);

  /// No description provided for @payPlanYearly.
  ///
  /// In ko, this message translates to:
  /// **'연간'**
  String get payPlanYearly;

  /// No description provided for @payPlanMonthly.
  ///
  /// In ko, this message translates to:
  /// **'월간'**
  String get payPlanMonthly;

  /// No description provided for @payPerMonthEquiv.
  ///
  /// In ko, this message translates to:
  /// **'월 {price} 꼴'**
  String payPerMonthEquiv(String price);

  /// No description provided for @payBilledMonthly.
  ///
  /// In ko, this message translates to:
  /// **'매월 결제'**
  String get payBilledMonthly;

  /// No description provided for @payPeriodYear.
  ///
  /// In ko, this message translates to:
  /// **'년'**
  String get payPeriodYear;

  /// No description provided for @payPeriodMonth.
  ///
  /// In ko, this message translates to:
  /// **'월'**
  String get payPeriodMonth;

  /// No description provided for @payPerPeriod.
  ///
  /// In ko, this message translates to:
  /// **' / {period}'**
  String payPerPeriod(String period);

  /// No description provided for @payDisclosureTrial.
  ///
  /// In ko, this message translates to:
  /// **'신규 구독자에 한해 {days}일 무료 체험 후 {period} {price} 결제. 해지 전까지 자동 갱신되며, 갱신 24시간 전까지 설정에서 언제든 해지할 수 있어요.'**
  String payDisclosureTrial(int days, String price, String period);

  /// No description provided for @payDisclosureNoTrial.
  ///
  /// In ko, this message translates to:
  /// **'{period} {price} 결제. 해지 전까지 자동 갱신되며, 갱신 24시간 전까지 설정에서 언제든 해지할 수 있어요.'**
  String payDisclosureNoTrial(String price, String period);

  /// No description provided for @paySubscribe.
  ///
  /// In ko, this message translates to:
  /// **'구독하기'**
  String get paySubscribe;

  /// No description provided for @payPendingButton.
  ///
  /// In ko, this message translates to:
  /// **'승인 대기 중…'**
  String get payPendingButton;

  /// No description provided for @payDesktopInfo.
  ///
  /// In ko, this message translates to:
  /// **'휴대폰 HumTrack 앱에서 Pro를 구독한 뒤 같은 계정으로 로그인해 주세요. 이 프로그램에서는 결제하지 않으며, 서버에서 계정의 구독 상태를 확인합니다.'**
  String get payDesktopInfo;

  /// No description provided for @payDesktopRefresh.
  ///
  /// In ko, this message translates to:
  /// **'계정 Pro 상태 확인'**
  String get payDesktopRefresh;

  /// No description provided for @payRestore.
  ///
  /// In ko, this message translates to:
  /// **'구매 복원'**
  String get payRestore;

  /// No description provided for @payStoreUnavailable.
  ///
  /// In ko, this message translates to:
  /// **'스토어를 사용할 수 없어요'**
  String get payStoreUnavailable;

  /// No description provided for @payStoreUnavailableDevice.
  ///
  /// In ko, this message translates to:
  /// **'이 기기에서는 스토어를 사용할 수 없어요.'**
  String get payStoreUnavailableDevice;

  /// No description provided for @payAccountProOnly.
  ///
  /// In ko, this message translates to:
  /// **'이 버전에서는 앱 안에서 구독할 수 없어요. App Store나 Google Play에서 구독한 계정으로 로그인하면 Pro가 자동으로 적용돼요.'**
  String get payAccountProOnly;

  /// No description provided for @payPurchaseFailed.
  ///
  /// In ko, this message translates to:
  /// **'구매를 완료하지 못했어요. 다시 시도해 주세요.'**
  String get payPurchaseFailed;

  /// No description provided for @payPendingApproval.
  ///
  /// In ko, this message translates to:
  /// **'승인 대기 중이에요. 스토어에서 결제가 확인되면 Pro 가 활성화돼요.'**
  String get payPendingApproval;

  /// No description provided for @payVerifyFailed.
  ///
  /// In ko, this message translates to:
  /// **'결제가 확인됐어요 — Pro 를 활성화하는 중입니다. 반영되지 않으면 \'구매 복원\'을 눌러 주세요.'**
  String get payVerifyFailed;

  /// No description provided for @paySignInRequired.
  ///
  /// In ko, this message translates to:
  /// **'구독하려면 로그인해 주세요.'**
  String get paySignInRequired;

  /// No description provided for @payRestoreDone.
  ///
  /// In ko, this message translates to:
  /// **'Pro 가 복원됐어요. 다시 오신 걸 환영해요!'**
  String get payRestoreDone;

  /// No description provided for @payRestoreAlready.
  ///
  /// In ko, this message translates to:
  /// **'이미 Pro 를 이용 중이에요.'**
  String get payRestoreAlready;

  /// No description provided for @payRestoreEmpty.
  ///
  /// In ko, this message translates to:
  /// **'이 계정에 활성 구독이 없어요. 구독한 계정으로 로그인했는지 확인해 주세요.'**
  String get payRestoreEmpty;

  /// No description provided for @payRestoreError.
  ///
  /// In ko, this message translates to:
  /// **'구매를 복원하지 못했어요. 연결을 확인하고 다시 시도해 주세요.'**
  String get payRestoreError;

  /// No description provided for @acctTitle.
  ///
  /// In ko, this message translates to:
  /// **'마이 페이지'**
  String get acctTitle;

  /// No description provided for @acctSignedIn.
  ///
  /// In ko, this message translates to:
  /// **'로그인됨'**
  String get acctSignedIn;

  /// No description provided for @acctSignedInWith.
  ///
  /// In ko, this message translates to:
  /// **'로그인됨 · {provider}'**
  String acctSignedInWith(String provider);

  /// No description provided for @acctProActive.
  ///
  /// In ko, this message translates to:
  /// **'HumTrack Pro · 이용 중'**
  String get acctProActive;

  /// No description provided for @acctProBenefits.
  ///
  /// In ko, this message translates to:
  /// **'무제한 곡 · WAV / MIDI / 스템 내보내기'**
  String get acctProBenefits;

  /// No description provided for @acctProUntil.
  ///
  /// In ko, this message translates to:
  /// **'{date}까지'**
  String acctProUntil(String date);

  /// No description provided for @acctUpgrade.
  ///
  /// In ko, this message translates to:
  /// **'Pro 로 업그레이드'**
  String get acctUpgrade;

  /// No description provided for @acctSignOut.
  ///
  /// In ko, this message translates to:
  /// **'로그아웃'**
  String get acctSignOut;

  /// No description provided for @acctSignInTitle.
  ///
  /// In ko, this message translates to:
  /// **'HumTrack 에 로그인'**
  String get acctSignInTitle;

  /// No description provided for @acctSignInSub.
  ///
  /// In ko, this message translates to:
  /// **'Pro 구독과 구매 복원에 로그인이 필요해요.'**
  String get acctSignInSub;

  /// No description provided for @acctSignInWithEmail.
  ///
  /// In ko, this message translates to:
  /// **'이메일로 로그인'**
  String get acctSignInWithEmail;

  /// No description provided for @acctEmailHint.
  ///
  /// In ko, this message translates to:
  /// **'이메일'**
  String get acctEmailHint;

  /// No description provided for @acctPasswordHint.
  ///
  /// In ko, this message translates to:
  /// **'비밀번호'**
  String get acctPasswordHint;

  /// No description provided for @acctEnterEmailPassword.
  ///
  /// In ko, this message translates to:
  /// **'이메일과 비밀번호를 입력해 주세요.'**
  String get acctEnterEmailPassword;

  /// No description provided for @acctSigningIn.
  ///
  /// In ko, this message translates to:
  /// **'로그인 중…'**
  String get acctSigningIn;

  /// No description provided for @acctSignIn.
  ///
  /// In ko, this message translates to:
  /// **'로그인'**
  String get acctSignIn;

  /// No description provided for @acctDeleteNotSignedIn.
  ///
  /// In ko, this message translates to:
  /// **'로그인되어 있지 않아요.'**
  String get acctDeleteNotSignedIn;

  /// No description provided for @acctDeleteRejected.
  ///
  /// In ko, this message translates to:
  /// **'탈퇴 실패 ({code})'**
  String acctDeleteRejected(int code);

  /// No description provided for @acctDeleteNetwork.
  ///
  /// In ko, this message translates to:
  /// **'네트워크 오류예요. 연결을 확인하고 다시 시도해 주세요.'**
  String get acctDeleteNetwork;

  /// No description provided for @authNotConfigured.
  ///
  /// In ko, this message translates to:
  /// **'이 빌드에는 로그인이 설정되어 있지 않아요.'**
  String get authNotConfigured;

  /// No description provided for @authFailedGeneric.
  ///
  /// In ko, this message translates to:
  /// **'로그인에 실패했어요. 다시 시도해 주세요.'**
  String get authFailedGeneric;

  /// No description provided for @authUnavailable.
  ///
  /// In ko, this message translates to:
  /// **'지금은 로그인을 사용할 수 없어요.'**
  String get authUnavailable;

  /// No description provided for @authGoogleNoIdToken.
  ///
  /// In ko, this message translates to:
  /// **'Google 로그인에서 ID 토큰을 받지 못했어요. 다시 시도하거나 Apple 로그인을 이용해 주세요.'**
  String get authGoogleNoIdToken;

  /// No description provided for @authAppleFailed.
  ///
  /// In ko, this message translates to:
  /// **'Apple 로그인 실패 ({code}). {message}'**
  String authAppleFailed(String code, String message);

  /// No description provided for @authProviderFailed.
  ///
  /// In ko, this message translates to:
  /// **'{provider} 로그인에 실패했어요. 다시 시도해 주세요.'**
  String authProviderFailed(String provider);

  /// No description provided for @authSessionExpired.
  ///
  /// In ko, this message translates to:
  /// **'세션이 만료됐어요. 다시 로그인해 주세요.'**
  String get authSessionExpired;

  /// No description provided for @ltCardMore.
  ///
  /// In ko, this message translates to:
  /// **'더 보기'**
  String get ltCardMore;

  /// No description provided for @ltSettingsDeleteAccount.
  ///
  /// In ko, this message translates to:
  /// **'회원 탈퇴'**
  String get ltSettingsDeleteAccount;

  /// No description provided for @ltSettingsDeleteAccountConfirmTitle.
  ///
  /// In ko, this message translates to:
  /// **'회원 탈퇴할까요?'**
  String get ltSettingsDeleteAccountConfirmTitle;

  /// No description provided for @ltSettingsDeleteAccountConfirmBody.
  ///
  /// In ko, this message translates to:
  /// **'계정과 모든 데이터가 영구적으로 삭제돼요. 되돌릴 수 없어요.'**
  String get ltSettingsDeleteAccountConfirmBody;

  /// No description provided for @ltSettingsDeleteAccountFailed.
  ///
  /// In ko, this message translates to:
  /// **'탈퇴 실패: {err}'**
  String ltSettingsDeleteAccountFailed(String err);

  /// No description provided for @ltSettingsDeleteAccountPending.
  ///
  /// In ko, this message translates to:
  /// **'탈퇴 요청을 접수했어요. 로그아웃되며 서버 데이터 삭제는 계속 진행됩니다. 이 기기에 저장한 곡은 그대로 남아요.'**
  String get ltSettingsDeleteAccountPending;

  /// No description provided for @ltSettingsDeleteAccountDone.
  ///
  /// In ko, this message translates to:
  /// **'회원 탈퇴가 완료됐어요.'**
  String get ltSettingsDeleteAccountDone;

  /// No description provided for @ltExportTitle.
  ///
  /// In ko, this message translates to:
  /// **'\"{title}\" 내보내기'**
  String ltExportTitle(String title);

  /// No description provided for @ltExportMeta.
  ///
  /// In ko, this message translates to:
  /// **'섹션 {count}개 · {bars}마디 · {bpm} BPM'**
  String ltExportMeta(int count, int bars, int bpm);

  /// No description provided for @ltExportShareTitle.
  ///
  /// In ko, this message translates to:
  /// **'공유'**
  String get ltExportShareTitle;

  /// No description provided for @ltExportVocalSkipped.
  ///
  /// In ko, this message translates to:
  /// **'이전 형식 보컬 {count}개는 믹스에 포함되지 않았어요'**
  String ltExportVocalSkipped(int count);

  /// No description provided for @ltExportFailed.
  ///
  /// In ko, this message translates to:
  /// **'파일 내보내기에 실패했어요.'**
  String get ltExportFailed;

  /// No description provided for @ltExportFooter.
  ///
  /// In ko, this message translates to:
  /// **'섹션은 순서대로(반복 포함) 렌더링됩니다. MIDI는 모든 DAW 에서 열립니다. WAV·스템은 사운드폰트로 렌더된 오디오입니다.'**
  String get ltExportFooter;

  /// No description provided for @ltSettingsTitle.
  ///
  /// In ko, this message translates to:
  /// **'설정'**
  String get ltSettingsTitle;

  /// No description provided for @ltSettingsMetronome.
  ///
  /// In ko, this message translates to:
  /// **'메트로놈 클릭'**
  String get ltSettingsMetronome;

  /// No description provided for @ltSettingsMetronomeSub.
  ///
  /// In ko, this message translates to:
  /// **'녹음 중 클릭음 재생'**
  String get ltSettingsMetronomeSub;

  /// No description provided for @ltSettingsHaptics.
  ///
  /// In ko, this message translates to:
  /// **'햅틱'**
  String get ltSettingsHaptics;

  /// No description provided for @ltSettingsHapticsSub.
  ///
  /// In ko, this message translates to:
  /// **'패드 탭 시 진동'**
  String get ltSettingsHapticsSub;

  /// No description provided for @ltSettingsAnalytics.
  ///
  /// In ko, this message translates to:
  /// **'익명 사용 통계'**
  String get ltSettingsAnalytics;

  /// No description provided for @ltSettingsAnalyticsSub.
  ///
  /// In ko, this message translates to:
  /// **'제품 개선용 Clarity·Firebase 분석 허용'**
  String get ltSettingsAnalyticsSub;

  /// No description provided for @ltSettingsVocalSync.
  ///
  /// In ko, this message translates to:
  /// **'보컬 싱크'**
  String get ltSettingsVocalSync;

  /// No description provided for @ltSettingsVocalSyncSub.
  ///
  /// In ko, this message translates to:
  /// **'녹음이 늦으면 늘리고, 빠르면 줄여요'**
  String get ltSettingsVocalSyncSub;

  /// No description provided for @ltSettingsAbout.
  ///
  /// In ko, this message translates to:
  /// **'정보'**
  String get ltSettingsAbout;

  /// No description provided for @ltSettingsAboutSub.
  ///
  /// In ko, this message translates to:
  /// **'HumTrack · v0.4'**
  String get ltSettingsAboutSub;

  /// No description provided for @ltSettingsOpenSource.
  ///
  /// In ko, this message translates to:
  /// **'오픈소스 라이선스'**
  String get ltSettingsOpenSource;

  /// No description provided for @ltSettingsContact.
  ///
  /// In ko, this message translates to:
  /// **'문의하기'**
  String get ltSettingsContact;

  /// Songs 홈 로고 아래 태그라인
  ///
  /// In ko, this message translates to:
  /// **'탭으로 만드는 비트'**
  String get ltSongsTagline;

  /// Songs 홈 헤더의 새 곡 만들기 버튼
  ///
  /// In ko, this message translates to:
  /// **'새 곡'**
  String get ltSongsNewSong;

  /// 그리드 마지막의 점선 카드 — 새 곡 시작
  ///
  /// In ko, this message translates to:
  /// **'새 루프 만들기'**
  String get ltSongsNewCard;

  /// 스케일 이름 — 펜타토닉 (마이너 펜타토닉)
  ///
  /// In ko, this message translates to:
  /// **'펜타토닉'**
  String get ltScalePenta;

  /// 스케일 이름 — 도리안 모드
  ///
  /// In ko, this message translates to:
  /// **'도리안'**
  String get ltScaleDorian;

  /// 키/스케일 선택 시트 제목
  ///
  /// In ko, this message translates to:
  /// **'키 & 스케일'**
  String get ltKeySheetTitle;

  /// 키 시트 — 루트음 그리드 섹션 라벨
  ///
  /// In ko, this message translates to:
  /// **'루트'**
  String get ltKeyRoot;

  /// 키 시트 — 스케일 그리드 섹션 라벨
  ///
  /// In ko, this message translates to:
  /// **'스케일'**
  String get ltKeyScale;

  /// 키 시트 하단 안내 문구
  ///
  /// In ko, this message translates to:
  /// **'키에 맞는 음만 패드에 나와요 — 틀린 음을 누를 일이 없어요.'**
  String get ltKeyHint;

  /// 믹서 시트 제목 겸 에디터 믹서 버튼 툴팁
  ///
  /// In ko, this message translates to:
  /// **'믹서'**
  String get ltMixerTitle;

  /// 악기 선택 시트 제목 — {track} 은 트랙 이름
  ///
  /// In ko, this message translates to:
  /// **'{track} 악기'**
  String ltInstrumentSheetTitle(String track);

  /// 악기 시트 — 즐겨찾기 카테고리 칩
  ///
  /// In ko, this message translates to:
  /// **'즐겨찾기'**
  String get ltInstrumentFavorites;

  /// No description provided for @ltInstrumentFavoriteAdd.
  ///
  /// In ko, this message translates to:
  /// **'즐겨찾기에 추가'**
  String get ltInstrumentFavoriteAdd;

  /// No description provided for @ltInstrumentFavoriteRemove.
  ///
  /// In ko, this message translates to:
  /// **'즐겨찾기에서 제거'**
  String get ltInstrumentFavoriteRemove;

  /// 악기 시트 — 내려받는 카탈로그 사운드 카테고리 칩
  ///
  /// In ko, this message translates to:
  /// **'클라우드 사운드'**
  String get ltInstrumentCloudSounds;

  /// 트랜스포트 — 카운트인 토글 툴팁
  ///
  /// In ko, this message translates to:
  /// **'카운트인'**
  String get ltTransportCountIn;

  /// 트랜스포트 — 현재 트랙 지우기 버튼 툴팁
  ///
  /// In ko, this message translates to:
  /// **'트랙 비우기'**
  String get ltTransportClearTrack;

  /// 트랜스포트 — 스윙 슬라이더 라벨
  ///
  /// In ko, this message translates to:
  /// **'스윙'**
  String get ltTransportSwing;

  /// BPM 직접 입력 모달 제목
  ///
  /// In ko, this message translates to:
  /// **'BPM 설정'**
  String get ltTransportSetBpm;

  /// 섹션 바 — 곡 전체 재생 버튼
  ///
  /// In ko, this message translates to:
  /// **'곡 재생'**
  String get ltSectionPlaySong;

  /// 어레인지 하단 + 트랙 추가 행 라벨 (좁은 칩이라 짧게)
  ///
  /// In ko, this message translates to:
  /// **'트랙'**
  String get ltArrangeAddTrack;

  /// 에디터 상단 — 뒤로가기 버튼 툴팁
  ///
  /// In ko, this message translates to:
  /// **'뒤로'**
  String get ltEditorBack;

  /// 에디터 — 되돌리기 버튼 툴팁 / 스낵바 액션
  ///
  /// In ko, this message translates to:
  /// **'실행 취소'**
  String get ltEditorUndo;

  /// 에디터 — 다시 실행 버튼 툴팁
  ///
  /// In ko, this message translates to:
  /// **'다시 실행'**
  String get ltEditorRedo;

  /// 섹션 칩 롱프레스 메뉴 제목
  ///
  /// In ko, this message translates to:
  /// **'섹션 {name}'**
  String ltEditorSectionMenuTitle(String name);

  /// 섹션 메뉴 — 섹션 순서 왼쪽으로
  ///
  /// In ko, this message translates to:
  /// **'왼쪽으로 이동'**
  String get ltEditorMoveLeft;

  /// 섹션 메뉴 — 섹션 순서 오른쪽으로
  ///
  /// In ko, this message translates to:
  /// **'오른쪽으로 이동'**
  String get ltEditorMoveRight;

  /// 트랙 지운 뒤 스낵바
  ///
  /// In ko, this message translates to:
  /// **'트랙을 비웠어요'**
  String get ltEditorTrackCleared;

  /// 보컬 레인에 자리가 없어 새 테이크가 겹쳐 배치될 때 토스트
  ///
  /// In ko, this message translates to:
  /// **'레인이 가득 찼어요 — 새 테이크는 맨 앞에서 겹쳐 시작해요'**
  String get ltEditorLaneFull;

  /// 카탈로그 악기 다운로드 실패 스낵바
  ///
  /// In ko, this message translates to:
  /// **'사운드를 받지 못했어요 — 연결을 확인해주세요'**
  String get ltEditorSoundDownloadFailed;

  /// 용량 큰 카탈로그 사운드 자동 다운로드 동의 (크기 미상)
  ///
  /// In ko, this message translates to:
  /// **'이 곳에 쓰인 사운드 {name}을(를) 받을까요? 받기 전에는 기본 악기로 들려요.'**
  String ltEditorSoundDownloadAsk(String name);

  /// 용량 큰 카탈로그 사운드 자동 다운로드 동의 (크기 표시)
  ///
  /// In ko, this message translates to:
  /// **'이 곳에 쓰인 사운드 {name}을(를) 받을까요? {size} 이며, 받기 전에는 기본 악기로 들려요.'**
  String ltEditorSoundDownloadAskSized(String name, String size);

  /// 사운드 다운로드 동의 버튼
  ///
  /// In ko, this message translates to:
  /// **'받기'**
  String get ltEditorSoundDownloadNow;

  /// 카탈로그 악기 다운로드 완료 스낵바
  ///
  /// In ko, this message translates to:
  /// **'악기 준비 완료'**
  String get ltEditorSoundReady;

  /// 오토튠 프리셋 모달 제목 / 보컬 서피스 오토튠 버튼 툴팁
  ///
  /// In ko, this message translates to:
  /// **'오토튠'**
  String get ltEditorAutotuneTitle;

  /// 오토튠 모달 설명 — 곡의 키/스케일 표시
  ///
  /// In ko, this message translates to:
  /// **'{key} {scale} 에 맞춰 음정을 잡아줘요. 원본 테이크는 그대로 남아요.'**
  String ltEditorAutotuneSub(String key, String scale);

  /// 오토튠 프리셋 — 약한 보정
  ///
  /// In ko, this message translates to:
  /// **'자연스럽게'**
  String get ltEditorAutotuneNatural;

  /// 오토튠 약한 보정 프리셋 설명
  ///
  /// In ko, this message translates to:
  /// **'살짝만 보정해서 원래 느낌을 살려요'**
  String get ltEditorAutotuneNaturalSub;

  /// 오토튠 프리셋 — 강한 보정
  ///
  /// In ko, this message translates to:
  /// **'강하게'**
  String get ltEditorAutotuneStrong;

  /// 오토튠 강한 보정 프리셋 설명 (하드 스냅 효과)
  ///
  /// In ko, this message translates to:
  /// **'딱 붙는 그 소리'**
  String get ltEditorAutotuneStrongSub;

  /// 오토튠 서버 요청 실패 스낵바
  ///
  /// In ko, this message translates to:
  /// **'오토튠은 연결이 필요해요'**
  String get ltEditorAutotuneFailed;

  /// 보컬 레인에 테이크가 여러 개일 때 오토튀 진행 표시
  ///
  /// In ko, this message translates to:
  /// **'테이크 {done}/{total} 보정 중'**
  String ltEditorAutotuneProgress(int done, int total);

  /// 허밍 변환 성공 토스트
  ///
  /// In ko, this message translates to:
  /// **'허밍에서 노트 {count}개를 넣었어요'**
  String ltEditorHumAdded(int count);

  /// 허밍 변환 실패 — 파일이 너무 큼 (413)
  ///
  /// In ko, this message translates to:
  /// **'녹음이 너무 길어요'**
  String get ltEditorHumErrTooLong;

  /// 허밍 변환 실패 — 요청 과다 (429)
  ///
  /// In ko, this message translates to:
  /// **'서버가 혼잡해요. 잠시 후 다시 시도해주세요'**
  String get ltEditorHumErrBusy;

  /// 허밍 변환 실패 — 연결 타임아웃(콜드 스타트)
  ///
  /// In ko, this message translates to:
  /// **'서버에 연결하지 못했어요. 인터넷 연결을 확인하고 다시 시도해주세요.'**
  String get ltEditorHumErrWaking;

  /// 허밍 변환 실패 — 일반 오류
  ///
  /// In ko, this message translates to:
  /// **'허밍을 변환하지 못했어요'**
  String get ltEditorHumErrGeneric;

  /// 허밍 변환 실패 — 감지된 음이 없음
  ///
  /// In ko, this message translates to:
  /// **'노트를 찾지 못했어요 — 조금 더 크게 불러보세요'**
  String get ltEditorHumErrNoNotes;

  /// 입력 모드 토글 — 패드 연주
  ///
  /// In ko, this message translates to:
  /// **'패드'**
  String get ltEditorModePads;

  /// 입력 모드 토글 — 스텝 그리드 편집
  ///
  /// In ko, this message translates to:
  /// **'그리드'**
  String get ltEditorModeGrid;

  /// 파워코드(루트+5도) 모드 토글
  ///
  /// In ko, this message translates to:
  /// **'파워'**
  String get ltEditorPowerChord;

  /// 옥타브 스테퍼 − 버튼 툴팁
  ///
  /// In ko, this message translates to:
  /// **'옥타브 내리기'**
  String get ltEditorOctaveDown;

  /// 옥타브 스테퍼 + 버튼 툴팁
  ///
  /// In ko, this message translates to:
  /// **'옥타브 올리기'**
  String get ltEditorOctaveUp;

  /// 드럼 서피스 — 가운데 비트 그리드 섹션 라벨 (대문자로 표시됨)
  ///
  /// In ko, this message translates to:
  /// **'비트 그리드'**
  String get ltDrumBeatGrid;

  /// 드럼 서피스 — 비트 그리드 오른쪽 마디/박자 표시 (읽기 전용)
  ///
  /// In ko, this message translates to:
  /// **'{bars}마디 · 4/4'**
  String ltDrumGridMeta(int bars);

  /// 드럼 그리드 모드 — 마디/박자 표시 + 셀을 탭해 편집하라는 안내
  ///
  /// In ko, this message translates to:
  /// **'{bars}마디 · 4/4 · 탭해서 편집'**
  String ltDrumGridMetaEditable(int bars);

  /// 드럼 패드 이름 — 하이햇 (약어 HH 는 그대로)
  ///
  /// In ko, this message translates to:
  /// **'하이햇'**
  String get ltDrumHihat;

  /// 드럼 패드 이름 — 스네어 (약어 SN)
  ///
  /// In ko, this message translates to:
  /// **'스네어'**
  String get ltDrumSnare;

  /// 드럼 패드 이름 — 킥 (약어 KK)
  ///
  /// In ko, this message translates to:
  /// **'킥'**
  String get ltDrumKick;

  /// 드럼 패드 이름 — 셰이커 (약어 SH)
  ///
  /// In ko, this message translates to:
  /// **'셰이커'**
  String get ltDrumShaker;

  /// 드럼 패드 이름 — 탬버린 (약어 TB)
  ///
  /// In ko, this message translates to:
  /// **'탬버린'**
  String get ltDrumTambourine;

  /// 드럼 패드 이름 — 박수 소리 (약어 CL)
  ///
  /// In ko, this message translates to:
  /// **'클랩'**
  String get ltDrumClap;

  /// 드럼 패드 이름 — 카우벨 (약어 CB)
  ///
  /// In ko, this message translates to:
  /// **'카우벨'**
  String get ltDrumCowbell;

  /// 드럼 패드 이름 — 마라카스 (약어 MA)
  ///
  /// In ko, this message translates to:
  /// **'마라카스'**
  String get ltDrumMaracas;

  /// 드럼 패드 이름 — 클라베스 (약어 CV)
  ///
  /// In ko, this message translates to:
  /// **'클라베스'**
  String get ltDrumClaves;

  /// 드럼 패드 이름 — 림샷 (약어 RS)
  ///
  /// In ko, this message translates to:
  /// **'림샷'**
  String get ltDrumRimshot;

  /// 드럼 패드 이름 — 높은 우드블럭 (약어 WH). + 는 높은 쪽을 뜻하는 기호
  ///
  /// In ko, this message translates to:
  /// **'우드블럭+'**
  String get ltDrumWoodblockHi;

  /// 드럼 패드 이름 — 낮은 우드블럭 (약어 WL). − 는 낮은 쪽을 뜻하는 기호
  ///
  /// In ko, this message translates to:
  /// **'우드블럭−'**
  String get ltDrumWoodblockLo;

  /// 드럼 패드 이름 — 라이드 심벌 (약어 RD)
  ///
  /// In ko, this message translates to:
  /// **'라이드'**
  String get ltDrumRide;

  /// 드럼 패드 이름 — 크래시 심벌 (약어 CR)
  ///
  /// In ko, this message translates to:
  /// **'크래시'**
  String get ltDrumCrash;

  /// 드럼 패드 이름 — 트라이앵글 (약어 TR)
  ///
  /// In ko, this message translates to:
  /// **'트라이앵글'**
  String get ltDrumTriangle;

  /// 비트 필 런치패드 — 패드 소리 고르는 시트 제목
  ///
  /// In ko, this message translates to:
  /// **'패드 사운드'**
  String get ltFillPadSound;

  /// 노트 패드 아래 작은 표시 — 스케일 몇 번째 음인지 (1도 = 루트)
  ///
  /// In ko, this message translates to:
  /// **'{n}도'**
  String ltPadsDegree(int n);

  /// 허밍 녹음 모달 제목
  ///
  /// In ko, this message translates to:
  /// **'허밍 to MIDI · {track}'**
  String ltHumModalTitle(String track);

  /// 허밍 모달 — 카운트인 안내
  ///
  /// In ko, this message translates to:
  /// **'준비하세요 — 박자에 맞춰 흥얼거려요.'**
  String get ltHumCountIn;

  /// 허밍 모달 — 녹음 중 안내
  ///
  /// In ko, this message translates to:
  /// **'떠오르는 멜로디를 흥얼거려요 — 키와 박자에 맞춰 정리해드려요.'**
  String get ltHumListen;

  /// 허밍 모달 — 변환 중 안내
  ///
  /// In ko, this message translates to:
  /// **'노트로 변환 중…'**
  String get ltHumConverting;

  /// 허밍 모달 — 변환 완료 안내
  ///
  /// In ko, this message translates to:
  /// **'완료! 노트를 넣었어요.'**
  String get ltHumDone;

  /// 허밍 모달 — 지금 바로 변환 버튼
  ///
  /// In ko, this message translates to:
  /// **'변환'**
  String get ltHumConvert;

  /// No description provided for @ltHumConversionFailed.
  ///
  /// In ko, this message translates to:
  /// **'허밍을 변환하지 못했어요'**
  String get ltHumConversionFailed;

  /// No description provided for @ltHumRecordingKept.
  ///
  /// In ko, this message translates to:
  /// **'녹음은 이 창에 남아 있어요. 같은 녹음으로 다시 시도할 수 있어요.'**
  String get ltHumRecordingKept;

  /// No description provided for @ltHumRetryRecording.
  ///
  /// In ko, this message translates to:
  /// **'같은 녹음으로 다시 시도'**
  String get ltHumRetryRecording;

  /// No description provided for @ltHumDiscardRecording.
  ///
  /// In ko, this message translates to:
  /// **'녹음 버리고 닫기'**
  String get ltHumDiscardRecording;

  /// No description provided for @ltHumDiscardTitle.
  ///
  /// In ko, this message translates to:
  /// **'이 녹음을 버릴까요?'**
  String get ltHumDiscardTitle;

  /// No description provided for @ltHumDiscardBody.
  ///
  /// In ko, this message translates to:
  /// **'이 녹음을 버리면 같은 녹음으로 다시 시도할 수 없어요.'**
  String get ltHumDiscardBody;

  /// No description provided for @ltHumKeepRecording.
  ///
  /// In ko, this message translates to:
  /// **'녹음 유지하기'**
  String get ltHumKeepRecording;

  /// 녹음기 시작 실패
  ///
  /// In ko, this message translates to:
  /// **'녹음을 시작할 수 없어요'**
  String get ltRecErrUnavailable;

  /// 녹음 코덱 미지원 (Opus/WAV 모두 불가)
  ///
  /// In ko, this message translates to:
  /// **'이 기기에서 쓸 수 있는 녹음 형식이 없어요'**
  String get ltRecErrNoCodec;

  /// 전화 등 시스템 인터럽트로 녹음이 끊김
  ///
  /// In ko, this message translates to:
  /// **'녹음이 중단됐어요 — 다시 시도해주세요'**
  String get ltRecErrInterrupted;

  /// 녹음 파일이 만들어지지 않음
  ///
  /// In ko, this message translates to:
  /// **'녹음된 소리가 없어요'**
  String get ltRecErrNoAudio;

  /// 녹음 처리 중 일반 오류
  ///
  /// In ko, this message translates to:
  /// **'녹음에 실패했어요'**
  String get ltRecErrFailed;

  /// 정렬 후 남은 소리가 거의 없을 때
  ///
  /// In ko, this message translates to:
  /// **'녹음이 너무 짧아요'**
  String get ltRecErrTooShort;

  /// 입력 레벨이 너무 낮아 녹음을 쓸 수 없을 때
  ///
  /// In ko, this message translates to:
  /// **'소리가 너무 작아요'**
  String get ltRecErrTooQuiet;

  /// 녹음 파일 저장(복사) 실패
  ///
  /// In ko, this message translates to:
  /// **'녹음을 저장하지 못했어요'**
  String get ltRecSaveFailed;

  /// 보컬 녹음 모달 제목
  ///
  /// In ko, this message translates to:
  /// **'보컬 녹음'**
  String get ltVocalRecTitle;

  /// 이어폰 없이 녹음할 때 카운트인 안내
  ///
  /// In ko, this message translates to:
  /// **'이어폰이 없어요 — 루프가 마이크에 들어가지 않게 무음으로 녹음해요.'**
  String get ltVocalRecCountInNoHeadset;

  /// 이어폰 착용 시 카운트인 안내
  ///
  /// In ko, this message translates to:
  /// **'준비하세요 — 루프에 맞춰 불러주세요.'**
  String get ltVocalRecCountIn;

  /// 이어폰 없이 녹음 중 안내
  ///
  /// In ko, this message translates to:
  /// **'한 루프 녹음 중 — 기기 소리는 꺼져 있어요.'**
  String get ltVocalRecListenMuted;

  /// 이어폰 착용 시 녹음 중 안내
  ///
  /// In ko, this message translates to:
  /// **'한 루프 녹음 중 — 같이 불러주세요.'**
  String get ltVocalRecListen;

  /// 보컬 녹음 완료 안내
  ///
  /// In ko, this message translates to:
  /// **'완료! 보컬을 녹음했어요.'**
  String get ltVocalRecDone;

  /// 녹음 모달 — 실시간 오토튠 모니터링 토글
  ///
  /// In ko, this message translates to:
  /// **'실시간 오토튠'**
  String get ltVocalLiveAutotune;

  /// 녹음 중 실시간 오토튠이 켜져 있음을 알리는 배지
  ///
  /// In ko, this message translates to:
  /// **'실시간 오토튠 ON'**
  String get ltVocalLiveAutotuneOn;

  /// 보컬 서피스 — 테이크가 있는 상태
  ///
  /// In ko, this message translates to:
  /// **'녹음됨'**
  String get ltVocalRecorded;

  /// 보컬 서피스 — 녹음 버튼 안내
  ///
  /// In ko, this message translates to:
  /// **'탭해서 녹음'**
  String get ltVocalTapToRecord;

  /// 보컬 서피스 — 곡 전체에 한 번에 녹음
  ///
  /// In ko, this message translates to:
  /// **'곡 전체 녹음'**
  String get ltVocalRecOverSong;

  /// 보컬 서피스 — 곡 전체 테이크 다시 녹음
  ///
  /// In ko, this message translates to:
  /// **'곡 전체 다시 녹음'**
  String get ltVocalReRecOverSong;

  /// 보컬 서피스 — 곡 전체 테이크 삭제
  ///
  /// In ko, this message translates to:
  /// **'곡 보컬 지우기'**
  String get ltVocalClearSongTake;

  /// 보컬 서피스 — 클립 편집기 열기 툴팁
  ///
  /// In ko, this message translates to:
  /// **'편집'**
  String get ltVocalEdit;

  /// 보컬 서피스 — 현재 테이크 지우기 툴팁
  ///
  /// In ko, this message translates to:
  /// **'지우기'**
  String get ltVocalClear;

  /// 보컬 클립 편집기 화면 제목
  ///
  /// In ko, this message translates to:
  /// **'보컬 편집기'**
  String get ltVocalEditorTitle;

  /// 보컬 편집기 부제 — 테이크 수 · BPM · 마디
  ///
  /// In ko, this message translates to:
  /// **'테이크 {takes}개 · {bpm} BPM · {bars}마디'**
  String ltVocalEditorMeta(int takes, int bpm, int bars);

  /// 보컬 편집기 — 클립이 하나도 없을 때
  ///
  /// In ko, this message translates to:
  /// **'편집할 테이크가 없어요'**
  String get ltVocalEditorNoTake;

  /// 보컬 편집기 테이크 칩
  ///
  /// In ko, this message translates to:
  /// **'테이크 {n}'**
  String ltVocalEditorTake(int n);

  /// 테이크 칩에 붙는 적용된 이펙트 개수 배지
  ///
  /// In ko, this message translates to:
  /// **'FX {n}'**
  String ltVocalEditorFxCount(int n);

  /// 파형 위 안내 — 선택 전
  ///
  /// In ko, this message translates to:
  /// **'드래그해서 구간 선택'**
  String get ltVocalEditorDragHint;

  /// 파형 위 안내 — 선택 후 (자르기 버튼 라벨과 맞출 것)
  ///
  /// In ko, this message translates to:
  /// **'구간 선택됨 · 자르기 탭'**
  String get ltVocalEditorDragSet;

  /// 파형 우측 편집 요약 — 트림 적용됨
  ///
  /// In ko, this message translates to:
  /// **'잘림'**
  String get ltVocalEditorTrimmed;

  /// 편집 요약 — 페이드 인 길이
  ///
  /// In ko, this message translates to:
  /// **'인 {ms}ms'**
  String ltVocalEditorFadeInReadout(int ms);

  /// 편집 요약 — 페이드 아웃 길이
  ///
  /// In ko, this message translates to:
  /// **'아웃 {ms}ms'**
  String ltVocalEditorFadeOutReadout(int ms);

  /// 보컬 편집기 — 기본 편집 도구 그룹 제목
  ///
  /// In ko, this message translates to:
  /// **'편집'**
  String get ltVocalEditorEditGroup;

  /// 보컬 편집기 — 사운드 가공 그룹 제목
  ///
  /// In ko, this message translates to:
  /// **'이펙트'**
  String get ltVocalEditorEffectsGroup;

  /// 보컬 편집기 — 편집값 초기화
  ///
  /// In ko, this message translates to:
  /// **'편집값 초기화'**
  String get ltVocalEditorReset;

  /// 선택 구간만 남기기 버튼
  ///
  /// In ko, this message translates to:
  /// **'자르기'**
  String get ltVocalEditorTrim;

  /// 페이드 인 길이 순환 버튼
  ///
  /// In ko, this message translates to:
  /// **'페이드 인 {ms}'**
  String ltVocalEditorFadeIn(int ms);

  /// 페이드 아웃 길이 순환 버튼
  ///
  /// In ko, this message translates to:
  /// **'페이드 아웃 {ms}'**
  String ltVocalEditorFadeOut(int ms);

  /// 게인 1dB 내리기
  ///
  /// In ko, this message translates to:
  /// **'게인 −'**
  String get ltVocalEditorGainDown;

  /// 게인 1dB 올리기
  ///
  /// In ko, this message translates to:
  /// **'게인 +'**
  String get ltVocalEditorGainUp;

  /// 피크 기준 자동 음량 맞추기
  ///
  /// In ko, this message translates to:
  /// **'노멀라이즈'**
  String get ltVocalEditorNormalize;

  /// 서버 이펙트 처리 실패 토스트
  ///
  /// In ko, this message translates to:
  /// **'사운드 가공에 실패했어요'**
  String get ltVocalEditorProcessFailed;

  /// 클립 시작 위치를 한 스텝 앞으로
  ///
  /// In ko, this message translates to:
  /// **'앞으로 당기기'**
  String get ltVocalEditorEarlier;

  /// 클립 시작 위치를 한 스텝 뒤로
  ///
  /// In ko, this message translates to:
  /// **'뒤로 밀기'**
  String get ltVocalEditorLater;

  /// 클립 시작 스텝 표시
  ///
  /// In ko, this message translates to:
  /// **'스텝 {n}'**
  String ltVocalEditorStep(int n);

  /// 선택한 테이크 삭제 툴팁
  ///
  /// In ko, this message translates to:
  /// **'테이크 삭제'**
  String get ltVocalEditorDeleteTake;

  /// 서버 이펙트 처리 중 상태 표시
  ///
  /// In ko, this message translates to:
  /// **'{fx} 처리 중…'**
  String ltVocalEditorFxProcessing(String fx);

  /// 적용된 이펙트 체인 항목 (탭하면 제거)
  ///
  /// In ko, this message translates to:
  /// **'{index}. {fx}'**
  String ltVocalEditorFxChainItem(int index, String fx);

  /// 이펙트 이름 — 이퀄라이저
  ///
  /// In ko, this message translates to:
  /// **'EQ'**
  String get ltFxEq;

  /// 이펙트 이름 — 리버브
  ///
  /// In ko, this message translates to:
  /// **'리버브'**
  String get ltFxReverb;

  /// 이펙트 이름 — 컴프레서 (줄임말이 관용)
  ///
  /// In ko, this message translates to:
  /// **'컴프'**
  String get ltFxComp;

  /// 이펙트 이름 — 딜레이
  ///
  /// In ko, this message translates to:
  /// **'딜레이'**
  String get ltFxDelay;

  /// 이펙트 이름 — 길이(속도) 늘이기/줄이기
  ///
  /// In ko, this message translates to:
  /// **'속도'**
  String get ltFxStretch;

  /// 이펙트 이름 — 피치 이동
  ///
  /// In ko, this message translates to:
  /// **'피치'**
  String get ltFxPitch;

  /// 이펙트 버튼 — 템포 느리게 (길이 늘이기)
  ///
  /// In ko, this message translates to:
  /// **'느리게'**
  String get ltFxSlower;

  /// 이펙트 버튼 — 템포 빠르게 (길이 줄이기)
  ///
  /// In ko, this message translates to:
  /// **'빠르게'**
  String get ltFxFaster;

  /// 이펙트 버튼 — 2반음 올리기
  ///
  /// In ko, this message translates to:
  /// **'피치 +2'**
  String get ltFxPitchUp;

  /// 이펙트 버튼 — 2반음 내리기
  ///
  /// In ko, this message translates to:
  /// **'피치 −2'**
  String get ltFxPitchDown;

  /// No description provided for @ltSongSaveFailed.
  ///
  /// In ko, this message translates to:
  /// **'변경 사항을 저장하지 못했어요. 기기의 저장 공간을 확인하고 다시 시도해 주세요.'**
  String get ltSongSaveFailed;

  /// No description provided for @ltLibraryRecovered.
  ///
  /// In ko, this message translates to:
  /// **'곡 목록 파일을 읽지 못해 마지막으로 저장된 백업에서 되살렸어요. 최근 몇 초의 변경은 빠졌을 수 있어요.'**
  String get ltLibraryRecovered;

  /// No description provided for @ltLibrarySkipped.
  ///
  /// In ko, this message translates to:
  /// **'일부 곡을 읽지 못해 목록에서 뺐어요. 원본 파일은 지우지 않고 따로 보관했어요.'**
  String get ltLibrarySkipped;

  /// No description provided for @ltLibraryUnreadable.
  ///
  /// In ko, this message translates to:
  /// **'곡 목록 파일을 읽지 못했어요. 파일은 그대로 두었고, 녹음 파일 정리도 멈췄어요.'**
  String get ltLibraryUnreadable;

  /// No description provided for @ltLibraryNewer.
  ///
  /// In ko, this message translates to:
  /// **'더 새 버전의 HumTrack이 저장한 곡 목록이에요. 볼 수는 있지만 이 버전에서는 저장하지 않아요. 앱을 업데이트해 주세요.'**
  String get ltLibraryNewer;

  /// No description provided for @ltLibraryFolder.
  ///
  /// In ko, this message translates to:
  /// **'저장 위치: {path}'**
  String ltLibraryFolder(String path);

  /// No description provided for @ltCloudMenu.
  ///
  /// In ko, this message translates to:
  /// **'클라우드에 백업'**
  String get ltCloudMenu;

  /// No description provided for @ltCloudTitle.
  ///
  /// In ko, this message translates to:
  /// **'클라우드 백업'**
  String get ltCloudTitle;

  /// No description provided for @ltCloudSettingsSub.
  ///
  /// In ko, this message translates to:
  /// **'곡을 직접 올리고, 다른 기기에서 새 곡으로 받아요'**
  String get ltCloudSettingsSub;

  /// No description provided for @ltCloudBackupTitle.
  ///
  /// In ko, this message translates to:
  /// **'클라우드에 백업'**
  String get ltCloudBackupTitle;

  /// No description provided for @ltCloudBackupBody.
  ///
  /// In ko, this message translates to:
  /// **'이 곡의 노트·악기·구성을 내 계정 클라우드에 올려요. 자동으로 올라가지 않고, 누를 때만 올라가요.'**
  String get ltCloudBackupBody;

  /// No description provided for @ltCloudIncludeAudio.
  ///
  /// In ko, this message translates to:
  /// **'녹음 {count}개도 함께 올리기'**
  String ltCloudIncludeAudio(int count);

  /// No description provided for @ltCloudAudioOn.
  ///
  /// In ko, this message translates to:
  /// **'녹음 파일이 클라우드에 보관돼요. 클라우드 사본을 지우면 함께 지워져요.'**
  String get ltCloudAudioOn;

  /// No description provided for @ltCloudAudioOff.
  ///
  /// In ko, this message translates to:
  /// **'녹음은 이 기기에만 남아요. 다른 기기에서 받으면 녹음 자리는 비어 있어요.'**
  String get ltCloudAudioOff;

  /// No description provided for @ltCloudAudioOptOut.
  ///
  /// In ko, this message translates to:
  /// **'지금 클라우드 사본에는 녹음이 들어 있어요. 녹음 없이 올리면 그 사본이 녹음 없는 사본으로 바뀌고, 클라우드의 이전 녹음은 삭제돼요.'**
  String get ltCloudAudioOptOut;

  /// No description provided for @ltCloudBackupConfirm.
  ///
  /// In ko, this message translates to:
  /// **'올리기'**
  String get ltCloudBackupConfirm;

  /// No description provided for @ltCloudBackedUp.
  ///
  /// In ko, this message translates to:
  /// **'클라우드에 올렸어요: {title}'**
  String ltCloudBackedUp(String title);

  /// No description provided for @ltCloudBackedUpNoAudio.
  ///
  /// In ko, this message translates to:
  /// **'녹음 없이 클라우드에 올렸어요: {title}'**
  String ltCloudBackedUpNoAudio(String title);

  /// No description provided for @ltCloudConflictTitle.
  ///
  /// In ko, this message translates to:
  /// **'클라우드에 더 최근 사본이 있어요'**
  String get ltCloudConflictTitle;

  /// No description provided for @ltCloudConflictBody.
  ///
  /// In ko, this message translates to:
  /// **'다른 기기에서 이 곡을 그사이에 올렸어요. 어떻게 할까요? 고르기 전에는 아무것도 바뀌지 않아요.'**
  String get ltCloudConflictBody;

  /// No description provided for @ltCloudConflictGone.
  ///
  /// In ko, this message translates to:
  /// **'이 곡의 클라우드 사본이 다른 기기에서 지워졌거나 다시 만들어졌어요. 어떻게 할까요?'**
  String get ltCloudConflictGone;

  /// No description provided for @ltCloudKeepDevice.
  ///
  /// In ko, this message translates to:
  /// **'이 기기 것으로 바꾸기'**
  String get ltCloudKeepDevice;

  /// No description provided for @ltCloudTakeCloud.
  ///
  /// In ko, this message translates to:
  /// **'클라우드 것 받기(새 곡)'**
  String get ltCloudTakeCloud;

  /// No description provided for @ltCloudKeepBoth.
  ///
  /// In ko, this message translates to:
  /// **'둘 다 보관'**
  String get ltCloudKeepBoth;

  /// No description provided for @ltCloudRestore.
  ///
  /// In ko, this message translates to:
  /// **'이 기기로 받기'**
  String get ltCloudRestore;

  /// No description provided for @ltCloudRestored.
  ///
  /// In ko, this message translates to:
  /// **'새 곡으로 받았어요: {title}'**
  String ltCloudRestored(String title);

  /// No description provided for @ltCloudRestoredNoAudio.
  ///
  /// In ko, this message translates to:
  /// **'녹음 없이 올린 사본이라 녹음 자리는 비어 있어요.'**
  String get ltCloudRestoredNoAudio;

  /// No description provided for @ltCloudDelete.
  ///
  /// In ko, this message translates to:
  /// **'클라우드에서 삭제'**
  String get ltCloudDelete;

  /// No description provided for @ltCloudDeleteTitle.
  ///
  /// In ko, this message translates to:
  /// **'클라우드에서 ‘{title}’ 삭제'**
  String ltCloudDeleteTitle(String title);

  /// No description provided for @ltCloudDeleteBody.
  ///
  /// In ko, this message translates to:
  /// **'클라우드 사본(올린 녹음 포함)만 지워요. 이 기기와 다른 기기에 저장된 곡은 그대로예요. 되돌릴 수 없어요.'**
  String get ltCloudDeleteBody;

  /// No description provided for @ltCloudDeleteYes.
  ///
  /// In ko, this message translates to:
  /// **'삭제'**
  String get ltCloudDeleteYes;

  /// No description provided for @ltCloudDeleted.
  ///
  /// In ko, this message translates to:
  /// **'클라우드 사본을 지웠어요.'**
  String get ltCloudDeleted;

  /// No description provided for @ltCloudUsage.
  ///
  /// In ko, this message translates to:
  /// **'사용량 {used} / {quota}'**
  String ltCloudUsage(String used, String quota);

  /// No description provided for @ltCloudEmpty.
  ///
  /// In ko, this message translates to:
  /// **'클라우드에 올린 곡이 없어요. 곡 메뉴의 ‘클라우드에 백업’으로 올려 보세요.'**
  String get ltCloudEmpty;

  /// No description provided for @ltCloudWithAudio.
  ///
  /// In ko, this message translates to:
  /// **'녹음 포함'**
  String get ltCloudWithAudio;

  /// No description provided for @ltCloudNoAudio.
  ///
  /// In ko, this message translates to:
  /// **'녹음 제외'**
  String get ltCloudNoAudio;

  /// No description provided for @ltCloudPrivacyNote.
  ///
  /// In ko, this message translates to:
  /// **'클라우드 사본은 직접 지울 때까지 보관돼요. 구독이 끝나도 받기·삭제는 할 수 있어요.'**
  String get ltCloudPrivacyNote;

  /// No description provided for @ltCloudUnavailable.
  ///
  /// In ko, this message translates to:
  /// **'클라우드 백업을 아직 쓸 수 없어요. 아무것도 올리지 않았어요.'**
  String get ltCloudUnavailable;

  /// No description provided for @ltCloudSignIn.
  ///
  /// In ko, this message translates to:
  /// **'클라우드 백업은 로그인한 뒤 쓸 수 있어요.'**
  String get ltCloudSignIn;

  /// No description provided for @ltCloudProRequired.
  ///
  /// In ko, this message translates to:
  /// **'클라우드에 올리기는 Pro에서 쓸 수 있어요. 받기와 삭제는 계속 할 수 있어요.'**
  String get ltCloudProRequired;

  /// No description provided for @ltCloudQuotaExceeded.
  ///
  /// In ko, this message translates to:
  /// **'클라우드 용량이 부족해 올리지 않았어요. 기존 사본은 그대로예요.'**
  String get ltCloudQuotaExceeded;

  /// No description provided for @ltCloudDamaged.
  ///
  /// In ko, this message translates to:
  /// **'받은 파일이 올린 것과 달라 가져오지 않았어요. 아무것도 바뀌지 않았어요.'**
  String get ltCloudDamaged;

  /// No description provided for @ltCloudAccountChanged.
  ///
  /// In ko, this message translates to:
  /// **'작업 중에 로그인한 계정이 바뀌어 멈췄어요. 다른 계정에는 아무것도 올리거나 가져오지 않았어요.'**
  String get ltCloudAccountChanged;

  /// No description provided for @ltCloudFailed.
  ///
  /// In ko, this message translates to:
  /// **'연결 문제로 끝내지 못했어요. 기존 곡과 클라우드 사본은 그대로예요. 다시 시도해 주세요.'**
  String get ltCloudFailed;

  /// No description provided for @ltCloudGuideTitle.
  ///
  /// In ko, this message translates to:
  /// **'클라우드 백업은 이렇게 써요'**
  String get ltCloudGuideTitle;

  /// No description provided for @ltCloudGuideWhere.
  ///
  /// In ko, this message translates to:
  /// **'저장 위치: 내 계정의 HumTrack 클라우드에 곡 사본이 보관돼요. 이 기기의 곡은 그대로 남아요.'**
  String get ltCloudGuideWhere;

  /// No description provided for @ltCloudGuideUpload.
  ///
  /// In ko, this message translates to:
  /// **'올리기: 곡 카드의 ⋯ → ‘클라우드에 백업’. Pro가 필요하고, 녹음은 체크했을 때만 함께 올라가요.'**
  String get ltCloudGuideUpload;

  /// No description provided for @ltCloudGuideRestore.
  ///
  /// In ko, this message translates to:
  /// **'받기: 아래 목록에서 ‘이 기기로 받기’를 누르면 새 곡으로 추가돼요. 기존 곡을 덮어쓰지 않아요.'**
  String get ltCloudGuideRestore;

  /// No description provided for @ltCloudGuideDelete.
  ///
  /// In ko, this message translates to:
  /// **'삭제: ‘클라우드에서 삭제’는 클라우드 사본만 지워요. 구독이 끝나도 받기와 삭제는 할 수 있어요.'**
  String get ltCloudGuideDelete;

  /// No description provided for @ltCloudSignInAction.
  ///
  /// In ko, this message translates to:
  /// **'로그인'**
  String get ltCloudSignInAction;

  /// No description provided for @ltCloudProNote.
  ///
  /// In ko, this message translates to:
  /// **'올리기는 Pro에서 쓸 수 있어요. 이미 올린 사본은 지금도 받거나 지울 수 있어요.'**
  String get ltCloudProNote;

  /// No description provided for @ltCloudProAction.
  ///
  /// In ko, this message translates to:
  /// **'Pro 보기'**
  String get ltCloudProAction;

  /// No description provided for @ltCloudRetry.
  ///
  /// In ko, this message translates to:
  /// **'다시 시도'**
  String get ltCloudRetry;

  /// No description provided for @ltCloudLinkedTo.
  ///
  /// In ko, this message translates to:
  /// **'이 기기의 ‘{title}’과 연결됨'**
  String ltCloudLinkedTo(String title);

  /// No description provided for @ltCloudUploading.
  ///
  /// In ko, this message translates to:
  /// **'클라우드에 올리는 중… {percent}%'**
  String ltCloudUploading(int percent);

  /// No description provided for @ltCloudPreparing.
  ///
  /// In ko, this message translates to:
  /// **'올릴 파일을 준비하는 중…'**
  String get ltCloudPreparing;

  /// No description provided for @ltCloudLastBackup.
  ///
  /// In ko, this message translates to:
  /// **'마지막 백업: {date}'**
  String ltCloudLastBackup(String date);

  /// No description provided for @ltCloudOpen.
  ///
  /// In ko, this message translates to:
  /// **'보기'**
  String get ltCloudOpen;

  /// No description provided for @annTitle.
  ///
  /// In ko, this message translates to:
  /// **'공지사항'**
  String get annTitle;

  /// No description provided for @annOpenWeb.
  ///
  /// In ko, this message translates to:
  /// **'웹에서 보기'**
  String get annOpenWeb;

  /// No description provided for @annSettingsSub.
  ///
  /// In ko, this message translates to:
  /// **'개발 소식과 장애·긴급 안내'**
  String get annSettingsSub;

  /// No description provided for @annKindInfo.
  ///
  /// In ko, this message translates to:
  /// **'소식'**
  String get annKindInfo;

  /// No description provided for @annKindImportant.
  ///
  /// In ko, this message translates to:
  /// **'중요'**
  String get annKindImportant;

  /// No description provided for @annKindCritical.
  ///
  /// In ko, this message translates to:
  /// **'긴급'**
  String get annKindCritical;

  /// No description provided for @annAll.
  ///
  /// In ko, this message translates to:
  /// **'모두 보기'**
  String get annAll;

  /// No description provided for @annAllWithCount.
  ///
  /// In ko, this message translates to:
  /// **'모두 보기 ({count})'**
  String annAllWithCount(int count);

  /// No description provided for @annHomeLink.
  ///
  /// In ko, this message translates to:
  /// **'공지사항 {count}'**
  String annHomeLink(int count);

  /// No description provided for @annUnread.
  ///
  /// In ko, this message translates to:
  /// **'새 공지'**
  String get annUnread;

  /// No description provided for @annEmpty.
  ///
  /// In ko, this message translates to:
  /// **'지금 표시할 공지가 없어요.'**
  String get annEmpty;

  /// No description provided for @annImageLoading.
  ///
  /// In ko, this message translates to:
  /// **'이미지를 불러오고 있어요…'**
  String get annImageLoading;

  /// No description provided for @annImageUnavailable.
  ///
  /// In ko, this message translates to:
  /// **'이미지를 불러오지 못했어요. 아래 공지 내용은 계속 읽을 수 있어요.'**
  String get annImageUnavailable;

  /// No description provided for @annStale.
  ///
  /// In ko, this message translates to:
  /// **'인터넷에 연결되지 않아 {date}에 받은 공지를 보여 드려요. 내용이 바뀌었을 수 있어요.'**
  String annStale(String date);

  /// No description provided for @annConfirm.
  ///
  /// In ko, this message translates to:
  /// **'확인'**
  String get annConfirm;

  /// No description provided for @annLater.
  ///
  /// In ko, this message translates to:
  /// **'나중에'**
  String get annLater;

  /// No description provided for @ltBackupMake.
  ///
  /// In ko, this message translates to:
  /// **'백업 파일 만들기'**
  String get ltBackupMake;

  /// No description provided for @ltBackupOpen.
  ///
  /// In ko, this message translates to:
  /// **'백업 열기'**
  String get ltBackupOpen;

  /// No description provided for @ltBackupMade.
  ///
  /// In ko, this message translates to:
  /// **'백업 파일을 만들었어요: {name}\n‘내보낸 파일’에서 원하는 폴더에 저장하거나 공유하세요.'**
  String ltBackupMade(String name);

  /// No description provided for @ltBackupMissingTakes.
  ///
  /// In ko, this message translates to:
  /// **'녹음 파일 {count}개는 이미 없어서 빠졌어요.'**
  String ltBackupMissingTakes(int count);

  /// No description provided for @ltBackupShowFiles.
  ///
  /// In ko, this message translates to:
  /// **'파일 보기'**
  String get ltBackupShowFiles;

  /// No description provided for @ltSongsImportMidi.
  ///
  /// In ko, this message translates to:
  /// **'MIDI 가져오기'**
  String get ltSongsImportMidi;

  /// No description provided for @ltSongsSelected.
  ///
  /// In ko, this message translates to:
  /// **'{count}개 선택'**
  String ltSongsSelected(int count);

  /// No description provided for @ltSongsSelectAll.
  ///
  /// In ko, this message translates to:
  /// **'전체 선택'**
  String get ltSongsSelectAll;

  /// No description provided for @ltSongsSelectCancel.
  ///
  /// In ko, this message translates to:
  /// **'선택 끝내기'**
  String get ltSongsSelectCancel;

  /// No description provided for @ltSongsExportPicked.
  ///
  /// In ko, this message translates to:
  /// **'백업으로 내보내기'**
  String get ltSongsExportPicked;

  /// No description provided for @ltSongsDeletePicked.
  ///
  /// In ko, this message translates to:
  /// **'삭제'**
  String get ltSongsDeletePicked;

  /// No description provided for @ltSongsDeletePickedTitle.
  ///
  /// In ko, this message translates to:
  /// **'작업물 {count}개를 삭제할까요?'**
  String ltSongsDeletePickedTitle(int count);

  /// No description provided for @ltSongsExportedPicked.
  ///
  /// In ko, this message translates to:
  /// **'백업 파일 {count}개를 만들었어요. ‘내보낸 파일’에서 저장하거나 공유하세요.'**
  String ltSongsExportedPicked(int count);

  /// No description provided for @ltCardExport.
  ///
  /// In ko, this message translates to:
  /// **'내보내기'**
  String get ltCardExport;

  /// No description provided for @ltBackupFailed.
  ///
  /// In ko, this message translates to:
  /// **'백업 파일을 만들지 못했어요. 저장 공간을 확인해 주세요. 곡은 그대로예요.'**
  String get ltBackupFailed;

  /// No description provided for @ltBackupImported.
  ///
  /// In ko, this message translates to:
  /// **'백업을 새 곡으로 가져왔어요: {title}'**
  String ltBackupImported(String title);

  /// No description provided for @ltBackupImportedMissing.
  ///
  /// In ko, this message translates to:
  /// **'원래 기기에서도 없던 녹음 {count}개는 빈 자리로 남겼어요(소리 없음).'**
  String ltBackupImportedMissing(int count);

  /// No description provided for @ltBackupNotBackup.
  ///
  /// In ko, this message translates to:
  /// **'HumTrack 백업 파일(.humtrack)이 아니에요. 아무것도 바꾸지 않았어요.'**
  String get ltBackupNotBackup;

  /// No description provided for @ltBackupNewer.
  ///
  /// In ko, this message translates to:
  /// **'더 새 버전의 HumTrack에서 만든 백업이에요. 앱을 업데이트한 뒤 열어 주세요.'**
  String get ltBackupNewer;

  /// No description provided for @ltBackupUnsafe.
  ///
  /// In ko, this message translates to:
  /// **'백업 안에 허용되지 않은 파일이 있어 열지 않았어요. 아무것도 바꾸지 않았어요.'**
  String get ltBackupUnsafe;

  /// No description provided for @ltBackupTooLarge.
  ///
  /// In ko, this message translates to:
  /// **'백업 파일이 너무 커서 열 수 없어요.'**
  String get ltBackupTooLarge;

  /// No description provided for @ltBackupMissingAudio.
  ///
  /// In ko, this message translates to:
  /// **'곡에 필요한 녹음 파일이 백업에 없어 가져오지 않았어요.'**
  String get ltBackupMissingAudio;

  /// No description provided for @ltBackupDamaged.
  ///
  /// In ko, this message translates to:
  /// **'백업 파일이 손상되어 가져오지 않았어요. 아무것도 바꾸지 않았어요.'**
  String get ltBackupDamaged;

  /// No description provided for @ltBackupImportFailed.
  ///
  /// In ko, this message translates to:
  /// **'백업을 가져오지 못했어요. 저장 공간을 확인해 주세요. 기존 곡은 그대로예요.'**
  String get ltBackupImportFailed;

  /// No description provided for @ltExitSaveFailedTitle.
  ///
  /// In ko, this message translates to:
  /// **'저장하지 못했어요'**
  String get ltExitSaveFailedTitle;

  /// No description provided for @ltExitSaveFailed.
  ///
  /// In ko, this message translates to:
  /// **'마지막 변경 사항을 저장하지 못해 창을 그대로 두었어요. 저장 공간을 확인한 뒤 다시 저장해 주세요. 편집 내용은 그대로 있어요.'**
  String get ltExitSaveFailed;

  /// No description provided for @ltExitKeepEditing.
  ///
  /// In ko, this message translates to:
  /// **'계속 편집'**
  String get ltExitKeepEditing;

  /// No description provided for @ltExitRetrySave.
  ///
  /// In ko, this message translates to:
  /// **'다시 저장'**
  String get ltExitRetrySave;

  /// No description provided for @ltExitDiscardQuit.
  ///
  /// In ko, this message translates to:
  /// **'저장하지 않고 종료'**
  String get ltExitDiscardQuit;

  /// No description provided for @policyNoticeTitle.
  ///
  /// In ko, this message translates to:
  /// **'약관 개정 안내'**
  String get policyNoticeTitle;

  /// No description provided for @policyNoticeEffective.
  ///
  /// In ko, this message translates to:
  /// **'시행일: {date}'**
  String policyNoticeEffective(String date);

  /// No description provided for @policyNoticeRead.
  ///
  /// In ko, this message translates to:
  /// **'내용 보기'**
  String get policyNoticeRead;

  /// No description provided for @policyNoticeAcknowledge.
  ///
  /// In ko, this message translates to:
  /// **'확인했어요'**
  String get policyNoticeAcknowledge;

  /// No description provided for @policyNoticeBody.
  ///
  /// In ko, this message translates to:
  /// **'이용약관·개인정보처리방침·환불정책을 개정합니다.\n\nPro 혜택을 실제 제공 기능인 곡 무제한 저장과 WAV·MIDI·스템 내보내기로 정정합니다. 기존에 안내했던 클라우드 동기화·보컬 영구 보관·우선 분석은 제공되지 않았습니다. 혼란을 드려 죄송합니다.\n\n사용 중인 Microsoft Clarity(세션 리플레이·히트맵)와 Sentry(오류·크래시 진단)를 개인정보처리방침에 명시합니다.\n\n작업물은 기기에 저장됩니다. 구독이 만료되어도 저장된 곡은 열람·편집·재생할 수 있습니다. 자세한 내용과 문의 방법은 아래 문서에서 확인해 주세요.'**
  String get policyNoticeBody;

  /// No description provided for @ltExportShared.
  ///
  /// In ko, this message translates to:
  /// **'공유 앱으로 파일을 전달했어요.'**
  String get ltExportShared;

  /// No description provided for @ltExportShareCancelled.
  ///
  /// In ko, this message translates to:
  /// **'파일은 생성했지만 공유를 취소했어요.'**
  String get ltExportShareCancelled;

  /// No description provided for @ltExportShareUnconfirmed.
  ///
  /// In ko, this message translates to:
  /// **'파일을 생성했어요. 공유 완료 여부는 확인할 수 없어요.'**
  String get ltExportShareUnconfirmed;

  /// No description provided for @ltExportShareFailed.
  ///
  /// In ko, this message translates to:
  /// **'파일은 생성했지만 공유창을 열지 못했어요. 다시 시도해주세요.'**
  String get ltExportShareFailed;

  /// No description provided for @ltGuidedStart.
  ///
  /// In ko, this message translates to:
  /// **'허밍으로 시작'**
  String get ltGuidedStart;

  /// No description provided for @ltGuidedDirect.
  ///
  /// In ko, this message translates to:
  /// **'직접 편집하기'**
  String get ltGuidedDirect;

  /// No description provided for @ltGuidedTitle.
  ///
  /// In ko, this message translates to:
  /// **'내 목소리로 첫 멜로디'**
  String get ltGuidedTitle;

  /// No description provided for @ltGuidedStop.
  ///
  /// In ko, this message translates to:
  /// **'재생 멈추기'**
  String get ltGuidedStop;

  /// No description provided for @ltGuidedSound.
  ///
  /// In ko, this message translates to:
  /// **'악기 바꾸기'**
  String get ltGuidedSound;

  /// No description provided for @ltGuidedPrepare.
  ///
  /// In ko, this message translates to:
  /// **'조용한 곳에서 네 박자 준비 신호 뒤에 멜로디를 흥얼거리고, 다 부르면 \'변환\'을 눌러 멈추세요(최대 20초). 변환에는 인터넷 연결이 필요해요.'**
  String get ltGuidedPrepare;

  /// No description provided for @ltGuidedMelodyReady.
  ///
  /// In ko, this message translates to:
  /// **'멜로디가 만들어졌어요'**
  String get ltGuidedMelodyReady;

  /// No description provided for @ltGuidedCompareHint.
  ///
  /// In ko, this message translates to:
  /// **'내 허밍과 변환된 멜로디를 비교해 들어 보세요. 악기나 키를 바꿔 볼 수도 있어요.'**
  String get ltGuidedCompareHint;

  /// No description provided for @ltGuidedMelodyHint.
  ///
  /// In ko, this message translates to:
  /// **'변환된 멜로디를 들어 보세요. 악기나 키를 바꿔 볼 수도 있어요.'**
  String get ltGuidedMelodyHint;

  /// No description provided for @ltGuidedPlayTake.
  ///
  /// In ko, this message translates to:
  /// **'내 허밍'**
  String get ltGuidedPlayTake;

  /// No description provided for @ltHumAddTitle.
  ///
  /// In ko, this message translates to:
  /// **'허밍으로 새 트랙 추가'**
  String get ltHumAddTitle;

  /// No description provided for @ltHumAddSteps.
  ///
  /// In ko, this message translates to:
  /// **'1 악기 → 2 허밍 → 3 추가'**
  String get ltHumAddSteps;

  /// No description provided for @ltHumAddPrepare.
  ///
  /// In ko, this message translates to:
  /// **'악기를 고르고 멜로디를 흥얼거려 보세요. 녹음하는 동안 지금 곡이 함께 재생돼요(이어폰을 쓰면 더 깨끗해요). 다 부르면 \'변환\'을 누르세요. 변환된 멜로디는 새 트랙으로 추가돼요.'**
  String get ltHumAddPrepare;

  /// No description provided for @ltHumAddInstrument.
  ///
  /// In ko, this message translates to:
  /// **'새 트랙의 악기'**
  String get ltHumAddInstrument;

  /// No description provided for @ltHumAddRecord.
  ///
  /// In ko, this message translates to:
  /// **'허밍 녹음하기'**
  String get ltHumAddRecord;

  /// No description provided for @ltHumAddRecordDesc.
  ///
  /// In ko, this message translates to:
  /// **'곡에 맞춰 부른 멜로디가 새 트랙이 돼요'**
  String get ltHumAddRecordDesc;

  /// No description provided for @ltHumAddReady.
  ///
  /// In ko, this message translates to:
  /// **'새 트랙이 준비됐어요'**
  String get ltHumAddReady;

  /// No description provided for @ltHumAddHint.
  ///
  /// In ko, this message translates to:
  /// **'내 허밍과 비교하거나 곡과 함께 들어 보세요. 마음에 들면 추가하세요.'**
  String get ltHumAddHint;

  /// No description provided for @ltHumAddPlaySong.
  ///
  /// In ko, this message translates to:
  /// **'곡과 함께 듣기'**
  String get ltHumAddPlaySong;

  /// No description provided for @ltHumAddRetake.
  ///
  /// In ko, this message translates to:
  /// **'다시 허밍'**
  String get ltHumAddRetake;

  /// No description provided for @ltHumAddConfirm.
  ///
  /// In ko, this message translates to:
  /// **'이 트랙 추가'**
  String get ltHumAddConfirm;

  /// No description provided for @ltGuidedPlayNewKey.
  ///
  /// In ko, this message translates to:
  /// **'바뀐 키로 듣기'**
  String get ltGuidedPlayNewKey;

  /// No description provided for @ltGuidedPlayMelody.
  ///
  /// In ko, this message translates to:
  /// **'변환된 멜로디'**
  String get ltGuidedPlayMelody;

  /// No description provided for @ltGuidedKey.
  ///
  /// In ko, this message translates to:
  /// **'키 변경'**
  String get ltGuidedKey;

  /// No description provided for @ltGuidedMakeSong.
  ///
  /// In ko, this message translates to:
  /// **'이 멜로디로 곡 만들기'**
  String get ltGuidedMakeSong;

  /// No description provided for @ltGuidedVoiceReady.
  ///
  /// In ko, this message translates to:
  /// **'녹음했어요'**
  String get ltGuidedVoiceReady;

  /// No description provided for @ltGuidedPlayVoice.
  ///
  /// In ko, this message translates to:
  /// **'들어보기'**
  String get ltGuidedPlayVoice;

  /// No description provided for @ltGuidedMakeSongVoice.
  ///
  /// In ko, this message translates to:
  /// **'이 녹음으로 곡 만들기'**
  String get ltGuidedMakeSongVoice;

  /// No description provided for @ltGuidedSteps.
  ///
  /// In ko, this message translates to:
  /// **'녹음 → 비교 → 곡 만들기'**
  String get ltGuidedSteps;

  /// No description provided for @ltGuidedRetake.
  ///
  /// In ko, this message translates to:
  /// **'다시 허밍 녹음하기'**
  String get ltGuidedRetake;

  /// No description provided for @ltGuidedRetakeHint.
  ///
  /// In ko, this message translates to:
  /// **'새 변환이 성공할 때까지 지금 멜로디를 유지해요.'**
  String get ltGuidedRetakeHint;

  /// No description provided for @ltTransportPlay.
  ///
  /// In ko, this message translates to:
  /// **'재생'**
  String get ltTransportPlay;

  /// No description provided for @ltTransportPause.
  ///
  /// In ko, this message translates to:
  /// **'일시정지'**
  String get ltTransportPause;

  /// No description provided for @ltTransportRecordStart.
  ///
  /// In ko, this message translates to:
  /// **'녹음 시작'**
  String get ltTransportRecordStart;

  /// No description provided for @ltTransportRecordStop.
  ///
  /// In ko, this message translates to:
  /// **'녹음 종료'**
  String get ltTransportRecordStop;

  /// No description provided for @ltTransportSettings.
  ///
  /// In ko, this message translates to:
  /// **'재생 설정'**
  String get ltTransportSettings;

  /// No description provided for @ltTransportLoop.
  ///
  /// In ko, this message translates to:
  /// **'반복 · 구간 듣기'**
  String get ltTransportLoop;

  /// No description provided for @ltTransportBars.
  ///
  /// In ko, this message translates to:
  /// **'마디 수'**
  String get ltTransportBars;

  /// No description provided for @ltTransportTempoUp.
  ///
  /// In ko, this message translates to:
  /// **'템포 높이기'**
  String get ltTransportTempoUp;

  /// No description provided for @ltTransportTempoDown.
  ///
  /// In ko, this message translates to:
  /// **'템포 낮추기'**
  String get ltTransportTempoDown;

  /// No description provided for @ltGuidedHumTitle.
  ///
  /// In ko, this message translates to:
  /// **'허밍으로 멜로디 만들기'**
  String get ltGuidedHumTitle;

  /// No description provided for @ltGuidedHumDesc.
  ///
  /// In ko, this message translates to:
  /// **'흥얼거린 멜로디를 음표로 바꿔요. 악기 소리로 듣고 음을 고칠 수 있어요. 인터넷 연결이 필요해요.'**
  String get ltGuidedHumDesc;

  /// No description provided for @ltGuidedVoiceTitle.
  ///
  /// In ko, this message translates to:
  /// **'목소리 그대로 녹음하기'**
  String get ltGuidedVoiceTitle;

  /// No description provided for @ltGuidedVoiceDesc.
  ///
  /// In ko, this message translates to:
  /// **'노래나 소리를 녹음 그대로 보컬 트랙에 넣어요. 음표로 바뀌지 않아요(나중에 변환할 수 있어요).'**
  String get ltGuidedVoiceDesc;

  /// No description provided for @ltGuidedVoiceImport.
  ///
  /// In ko, this message translates to:
  /// **'녹음 파일 불러오기'**
  String get ltGuidedVoiceImport;

  /// No description provided for @ltSampleTitle.
  ///
  /// In ko, this message translates to:
  /// **'내 소리 샘플'**
  String get ltSampleTitle;

  /// No description provided for @ltSampleHint.
  ///
  /// In ko, this message translates to:
  /// **'소리를 녹음하거나 WAV 파일을 불러와 원하는 구간만 곡에 넣으세요. PCM16 WAV, 최대 60초·24MB를 지원합니다.'**
  String get ltSampleHint;

  /// No description provided for @ltSampleError.
  ///
  /// In ko, this message translates to:
  /// **'소리를 처리하지 못했어요. 파일 형식과 저장 공간을 확인하고 다시 시도해 주세요.'**
  String get ltSampleError;

  /// No description provided for @ltSampleRecord.
  ///
  /// In ko, this message translates to:
  /// **'소리 녹음'**
  String get ltSampleRecord;

  /// No description provided for @ltSampleImport.
  ///
  /// In ko, this message translates to:
  /// **'WAV 가져오기'**
  String get ltSampleImport;

  /// No description provided for @ltSampleEmpty.
  ///
  /// In ko, this message translates to:
  /// **'아직 저장한 샘플이 없어요. 손뼉이나 목소리로 시작해 보세요.'**
  String get ltSampleEmpty;

  /// No description provided for @ltSampleItem.
  ///
  /// In ko, this message translates to:
  /// **'샘플'**
  String get ltSampleItem;

  /// No description provided for @ltSampleLoop.
  ///
  /// In ko, this message translates to:
  /// **'선택 구간 반복 듣기'**
  String get ltSampleLoop;

  /// No description provided for @ltSampleSaveCut.
  ///
  /// In ko, this message translates to:
  /// **'자른 소리 보관'**
  String get ltSampleSaveCut;

  /// No description provided for @ltSampleAdd.
  ///
  /// In ko, this message translates to:
  /// **'곡에 넣기'**
  String get ltSampleAdd;

  /// No description provided for @ltSamplePreview.
  ///
  /// In ko, this message translates to:
  /// **'선택 구간 듣기'**
  String get ltSamplePreview;

  /// No description provided for @ltSongPlanTitle.
  ///
  /// In ko, this message translates to:
  /// **'곡 구성'**
  String get ltSongPlanTitle;

  /// No description provided for @ltSongPlanHint.
  ///
  /// In ko, this message translates to:
  /// **'구간의 순서와 반복을 정하고, 자동 편곡에서 지킬 트랙을 잠가두세요.'**
  String get ltSongPlanHint;

  /// No description provided for @ltSongPlanBars.
  ///
  /// In ko, this message translates to:
  /// **'마디'**
  String get ltSongPlanBars;

  /// No description provided for @ltSongPlanLocks.
  ///
  /// In ko, this message translates to:
  /// **'자동 편곡 잠금'**
  String get ltSongPlanLocks;

  /// No description provided for @ltSongPlanLocksHint.
  ///
  /// In ko, this message translates to:
  /// **'잠근 트랙은 다른 후보를 적용해도 그대로 유지됩니다.'**
  String get ltSongPlanLocksHint;

  /// No description provided for @ltSongPlanMelody.
  ///
  /// In ko, this message translates to:
  /// **'내 멜로디'**
  String get ltSongPlanMelody;

  /// No description provided for @ltSongPlanHarmony.
  ///
  /// In ko, this message translates to:
  /// **'코드'**
  String get ltSongPlanHarmony;

  /// No description provided for @ltSongPlanBass.
  ///
  /// In ko, this message translates to:
  /// **'베이스'**
  String get ltSongPlanBass;

  /// No description provided for @ltSongPlanDrums.
  ///
  /// In ko, this message translates to:
  /// **'드럼'**
  String get ltSongPlanDrums;

  /// No description provided for @ltSampleLimit.
  ///
  /// In ko, this message translates to:
  /// **'곡에 넣을 구간은 {seconds}초 이하로 골라주세요. 위치는 직접 편집에서 조정할 수 있어요.'**
  String ltSampleLimit(String seconds);

  /// No description provided for @ltMelodyReview.
  ///
  /// In ko, this message translates to:
  /// **'멜로디 확인'**
  String get ltMelodyReview;

  /// No description provided for @ltMelodyReviewHint.
  ///
  /// In ko, this message translates to:
  /// **'변환이 불확실한 음을 먼저 표시했어요. 원음정과 보정음정을 비교하고 필요한 음만 고쳐보세요.'**
  String get ltMelodyReviewHint;

  /// No description provided for @ltMelodyOctaveDown.
  ///
  /// In ko, this message translates to:
  /// **'옥타브 내림'**
  String get ltMelodyOctaveDown;

  /// No description provided for @ltMelodyOctaveUp.
  ///
  /// In ko, this message translates to:
  /// **'옥타브 올림'**
  String get ltMelodyOctaveUp;

  /// No description provided for @ltMelodySplit.
  ///
  /// In ko, this message translates to:
  /// **'둘로 나누기'**
  String get ltMelodySplit;

  /// No description provided for @ltMelodyMerge.
  ///
  /// In ko, this message translates to:
  /// **'다음 음과 합치기'**
  String get ltMelodyMerge;

  /// No description provided for @ltMelodyConfidence.
  ///
  /// In ko, this message translates to:
  /// **'신뢰도 {percent}%'**
  String ltMelodyConfidence(int percent);

  /// No description provided for @ltMelodyNoIssues.
  ///
  /// In ko, this message translates to:
  /// **'확인이 필요한 음이 없어요.'**
  String get ltMelodyNoIssues;

  /// No description provided for @ltFirstSongTitle.
  ///
  /// In ko, this message translates to:
  /// **'첫 곡을 만들어 보세요'**
  String get ltFirstSongTitle;

  /// No description provided for @ltFirstSongHint.
  ///
  /// In ko, this message translates to:
  /// **'녹음 → 저장\n로그인 없이 무료로 시작해요.'**
  String get ltFirstSongHint;

  /// No description provided for @ltFilesTitle.
  ///
  /// In ko, this message translates to:
  /// **'내보낸 파일'**
  String get ltFilesTitle;

  /// No description provided for @ltFilesHint.
  ///
  /// In ko, this message translates to:
  /// **'공유한 파일도 여기에 남습니다. ‘파일에 저장’에서 HumTrack 밖의 저장 위치를 선택하세요.'**
  String get ltFilesHint;

  /// No description provided for @ltFilesIosHint.
  ///
  /// In ko, this message translates to:
  /// **'공유한 파일도 여기에 남습니다. ‘다시 공유’를 누르고 공유 화면에서 ‘파일에 저장’을 선택하세요.'**
  String get ltFilesIosHint;

  /// No description provided for @ltFilesEmpty.
  ///
  /// In ko, this message translates to:
  /// **'아직 내보낸 파일이 없습니다.'**
  String get ltFilesEmpty;

  /// No description provided for @ltFilesShare.
  ///
  /// In ko, this message translates to:
  /// **'다시 공유'**
  String get ltFilesShare;

  /// No description provided for @ltFilesSave.
  ///
  /// In ko, this message translates to:
  /// **'파일에 저장'**
  String get ltFilesSave;

  /// No description provided for @ltFilesSaved.
  ///
  /// In ko, this message translates to:
  /// **'선택한 위치에 저장했습니다.'**
  String get ltFilesSaved;

  /// No description provided for @ltFilesSaveCancelled.
  ///
  /// In ko, this message translates to:
  /// **'저장을 취소했습니다. 내보낸 파일은 여기에 남아 있습니다.'**
  String get ltFilesSaveCancelled;

  /// No description provided for @ltFilesActionFailed.
  ///
  /// In ko, this message translates to:
  /// **'저장하거나 공유하지 못했습니다. 내보낸 파일은 여기에 남아 있으니 다시 시도하세요.'**
  String get ltFilesActionFailed;

  /// No description provided for @ltFilesLoadFailed.
  ///
  /// In ko, this message translates to:
  /// **'내보낸 파일을 불러오지 못했습니다. 새로고침으로 다시 시도하세요.'**
  String get ltFilesLoadFailed;

  /// No description provided for @ltMidiTitle.
  ///
  /// In ko, this message translates to:
  /// **'MIDI로 변환'**
  String get ltMidiTitle;

  /// No description provided for @ltMidiHint.
  ///
  /// In ko, this message translates to:
  /// **'한 사람이 부른 멜로디를 악기 트랙으로 만듭니다. 원본 보컬은 그대로 남습니다. 잘라낸 이 클립만 서버로 전송해 분석합니다. 여러 목소리나 반주가 섞이면 정확도가 낮아질 수 있습니다.'**
  String get ltMidiHint;

  /// No description provided for @ltMidiPiano.
  ///
  /// In ko, this message translates to:
  /// **'피아노'**
  String get ltMidiPiano;

  /// No description provided for @ltMidiGuitar.
  ///
  /// In ko, this message translates to:
  /// **'기타'**
  String get ltMidiGuitar;

  /// No description provided for @ltMidiSynth.
  ///
  /// In ko, this message translates to:
  /// **'신스'**
  String get ltMidiSynth;

  /// No description provided for @ltMidiConvert.
  ///
  /// In ko, this message translates to:
  /// **'변환하기'**
  String get ltMidiConvert;

  /// No description provided for @ltMidiAnalyzing.
  ///
  /// In ko, this message translates to:
  /// **'보컬을 분석 중입니다… 안전하게 취소할 수 있습니다.'**
  String get ltMidiAnalyzing;

  /// No description provided for @ltMidiInvalidAudio.
  ///
  /// In ko, this message translates to:
  /// **'이 클립의 오디오를 읽을 수 없습니다. 다른 녹음을 선택하세요.'**
  String get ltMidiInvalidAudio;

  /// No description provided for @ltMidiOutsideSection.
  ///
  /// In ko, this message translates to:
  /// **'클립이 현재 구간을 벗어납니다. 구간 안으로 자르거나 이동한 뒤 변환하세요.'**
  String get ltMidiOutsideSection;

  /// No description provided for @ltMidiFailed.
  ///
  /// In ko, this message translates to:
  /// **'보컬을 분석하지 못했습니다. 원본은 안전합니다. 연결을 확인하고 다시 시도하세요.'**
  String get ltMidiFailed;

  /// No description provided for @ltMidiPreviewFailed.
  ///
  /// In ko, this message translates to:
  /// **'미리 듣기를 재생하지 못했습니다. 다시 시도하세요.'**
  String get ltMidiPreviewFailed;

  /// No description provided for @ltMidiRawPitch.
  ///
  /// In ko, this message translates to:
  /// **'원래 음높이 사용'**
  String get ltMidiRawPitch;

  /// No description provided for @ltMidiOctaveDown.
  ///
  /// In ko, this message translates to:
  /// **'옥타브 내리기'**
  String get ltMidiOctaveDown;

  /// No description provided for @ltMidiOctaveUp.
  ///
  /// In ko, this message translates to:
  /// **'옥타브 올리기'**
  String get ltMidiOctaveUp;

  /// No description provided for @ltMidiOctave.
  ///
  /// In ko, this message translates to:
  /// **'옥타브: {value}'**
  String ltMidiOctave(int value);

  /// No description provided for @ltMidiOriginal.
  ///
  /// In ko, this message translates to:
  /// **'보컬 듣기'**
  String get ltMidiOriginal;

  /// No description provided for @ltMidiInstrument.
  ///
  /// In ko, this message translates to:
  /// **'악기 듣기'**
  String get ltMidiInstrument;

  /// No description provided for @ltMidiStop.
  ///
  /// In ko, this message translates to:
  /// **'미리 듣기 정지'**
  String get ltMidiStop;

  /// No description provided for @ltMidiAddTrack.
  ///
  /// In ko, this message translates to:
  /// **'악기 트랙 추가'**
  String get ltMidiAddTrack;

  /// No description provided for @ltMidiSelectedClip.
  ///
  /// In ko, this message translates to:
  /// **'이 녹음의 잘라낸 범위 변환'**
  String get ltMidiSelectedClip;

  /// No description provided for @ltMidiTargetSound.
  ///
  /// In ko, this message translates to:
  /// **'드롭한 트랙의 소리'**
  String get ltMidiTargetSound;

  /// No description provided for @ltVocalEditorClearFx.
  ///
  /// In ko, this message translates to:
  /// **'효과 전체 제거'**
  String get ltVocalEditorClearFx;

  /// No description provided for @ltVocalEditorRestoreOriginal.
  ///
  /// In ko, this message translates to:
  /// **'원음 복원'**
  String get ltVocalEditorRestoreOriginal;

  /// No description provided for @ltVocalEditorFxSourceMissing.
  ///
  /// In ko, this message translates to:
  /// **'원본 파일이 없어 효과를 변경할 수 없습니다. 기존 소리는 유지됩니다.'**
  String get ltVocalEditorFxSourceMissing;

  /// No description provided for @ltVocalFxPresets.
  ///
  /// In ko, this message translates to:
  /// **'보컬 프리셋'**
  String get ltVocalFxPresets;

  /// No description provided for @ltVocalFxPresetHint.
  ///
  /// In ko, this message translates to:
  /// **'프리셋은 오토튠을 유지하고 나머지 효과를 교체합니다.'**
  String get ltVocalFxPresetHint;

  /// No description provided for @ltVocalFxLocal.
  ///
  /// In ko, this message translates to:
  /// **'효과 추가 · 기기에서 처리'**
  String get ltVocalFxLocal;

  /// No description provided for @ltVocalFxAmount.
  ///
  /// In ko, this message translates to:
  /// **'적용 강도'**
  String get ltVocalFxAmount;

  /// No description provided for @ltVocalFxAmountHint.
  ///
  /// In ko, this message translates to:
  /// **'다음에 추가할 개별 효과에 적용됩니다.'**
  String get ltVocalFxAmountHint;

  /// No description provided for @ltVocalFxServer.
  ///
  /// In ko, this message translates to:
  /// **'기존 효과 · 서버 연결 필요'**
  String get ltVocalFxServer;

  /// No description provided for @ltVocalPreviewOriginal.
  ///
  /// In ko, this message translates to:
  /// **'원음 듣기'**
  String get ltVocalPreviewOriginal;

  /// No description provided for @ltVocalPreviewProcessed.
  ///
  /// In ko, this message translates to:
  /// **'효과음 듣기'**
  String get ltVocalPreviewProcessed;

  /// No description provided for @ltVocalPreviewOriginalPlaying.
  ///
  /// In ko, this message translates to:
  /// **'원음 재생 중'**
  String get ltVocalPreviewOriginalPlaying;

  /// No description provided for @ltVocalPreviewProcessedPlaying.
  ///
  /// In ko, this message translates to:
  /// **'효과음 재생 중'**
  String get ltVocalPreviewProcessedPlaying;

  /// No description provided for @ltVocalPreviewStopped.
  ///
  /// In ko, this message translates to:
  /// **'재생 정지'**
  String get ltVocalPreviewStopped;

  /// No description provided for @ltVocalPreviewLoading.
  ///
  /// In ko, this message translates to:
  /// **'비교음 준비 중…'**
  String get ltVocalPreviewLoading;

  /// No description provided for @ltVocalPreviewNoEffects.
  ///
  /// In ko, this message translates to:
  /// **'적용된 효과 없음'**
  String get ltVocalPreviewNoEffects;

  /// No description provided for @ltVocalPreviewEffects.
  ///
  /// In ko, this message translates to:
  /// **'적용 효과'**
  String get ltVocalPreviewEffects;

  /// No description provided for @ltVocalPreviewLoop.
  ///
  /// In ko, this message translates to:
  /// **'구간 반복'**
  String get ltVocalPreviewLoop;

  /// No description provided for @ltVocalPreviewLevel.
  ///
  /// In ko, this message translates to:
  /// **'음량 맞춤'**
  String get ltVocalPreviewLevel;

  /// No description provided for @ltVocalPreviewAuto.
  ///
  /// In ko, this message translates to:
  /// **'적용 후 듣기'**
  String get ltVocalPreviewAuto;

  /// No description provided for @ltVocalPreviewFailed.
  ///
  /// In ko, this message translates to:
  /// **'오디오를 재생하지 못했습니다. 파일과 출력 장치를 확인해주세요.'**
  String get ltVocalPreviewFailed;

  /// No description provided for @topBarBackToSongs.
  ///
  /// In ko, this message translates to:
  /// **'곡 목록으로'**
  String get topBarBackToSongs;

  /// No description provided for @topBarBpmTap.
  ///
  /// In ko, this message translates to:
  /// **'눌러서 BPM 입력'**
  String get topBarBpmTap;

  /// No description provided for @topBarKeyTap.
  ///
  /// In ko, this message translates to:
  /// **'키 바꾸기'**
  String get topBarKeyTap;

  /// No description provided for @topBarMore.
  ///
  /// In ko, this message translates to:
  /// **'더 보기'**
  String get topBarMore;

  /// No description provided for @topBarShortcuts.
  ///
  /// In ko, this message translates to:
  /// **'단축키 보기'**
  String get topBarShortcuts;

  /// No description provided for @topBarProBadge.
  ///
  /// In ko, this message translates to:
  /// **'PRO'**
  String get topBarProBadge;

  /// No description provided for @topPlaySection.
  ///
  /// In ko, this message translates to:
  /// **'이 섹션 재생'**
  String get topPlaySection;

  /// No description provided for @topPlayAll.
  ///
  /// In ko, this message translates to:
  /// **'곡 전체 재생 (ALL)'**
  String get topPlayAll;

  /// No description provided for @topMetroOn.
  ///
  /// In ko, this message translates to:
  /// **'메트로놈 켜짐 · 눌러서 끄기'**
  String get topMetroOn;

  /// No description provided for @topMetroOff.
  ///
  /// In ko, this message translates to:
  /// **'메트로놈 꺼짐 · 눌러서 켜기'**
  String get topMetroOff;

  /// No description provided for @topCountInOn.
  ///
  /// In ko, this message translates to:
  /// **'카운트인 켜짐 · 눌러서 끄기'**
  String get topCountInOn;

  /// No description provided for @topCountInOff.
  ///
  /// In ko, this message translates to:
  /// **'카운트인 꺼짐 · 눌러서 켜기'**
  String get topCountInOff;

  /// No description provided for @topLoopOn.
  ///
  /// In ko, this message translates to:
  /// **'구간 반복 켜짐 · 눌러서 끄기'**
  String get topLoopOn;

  /// No description provided for @topLoopOff.
  ///
  /// In ko, this message translates to:
  /// **'구간 반복 꺼짐 · 눌러서 켜기'**
  String get topLoopOff;

  /// No description provided for @bpmPopoverHint.
  ///
  /// In ko, this message translates to:
  /// **'숫자를 직접 넣거나 − / + 로 바꿔요 · 40~220'**
  String get bpmPopoverHint;

  /// No description provided for @keyMoveNotes.
  ///
  /// In ko, this message translates to:
  /// **'넣어 둔 음도 새 키로 옮기기'**
  String get keyMoveNotes;

  /// No description provided for @keyMoveNotesHint.
  ///
  /// In ko, this message translates to:
  /// **'끄면 음은 그대로 두고 기준만 바꿔요. 음 일부가 키 밖으로 나갈 수 있어요.'**
  String get keyMoveNotesHint;

  /// No description provided for @keyApply.
  ///
  /// In ko, this message translates to:
  /// **'{scale, select, pentatonic{{from} → {to}으로 바꾸기} dorian{{from} → {to}으로 바꾸기} chromatic{{from} → {to}으로 바꾸기} other{{from} → {to}로 바꾸기}}'**
  String keyApply(String from, String to, String scale);

  /// No description provided for @scaleChromatic.
  ///
  /// In ko, this message translates to:
  /// **'크로매틱'**
  String get scaleChromatic;

  /// No description provided for @topMixer.
  ///
  /// In ko, this message translates to:
  /// **'믹서'**
  String get topMixer;

  /// No description provided for @mixerPanelHint.
  ///
  /// In ko, this message translates to:
  /// **'재생하면서 볼륨을 맞춰 보세요'**
  String get mixerPanelHint;

  /// No description provided for @mixerSolo.
  ///
  /// In ko, this message translates to:
  /// **'솔로'**
  String get mixerSolo;

  /// No description provided for @mixerMute.
  ///
  /// In ko, this message translates to:
  /// **'음소거'**
  String get mixerMute;

  /// No description provided for @sectionToolTitle.
  ///
  /// In ko, this message translates to:
  /// **'섹션 {name}'**
  String sectionToolTitle(String name);

  /// No description provided for @sectionToolRename.
  ///
  /// In ko, this message translates to:
  /// **'이름'**
  String get sectionToolRename;

  /// No description provided for @sectionToolRenameTip.
  ///
  /// In ko, this message translates to:
  /// **'섹션 이름 바꾸기'**
  String get sectionToolRenameTip;

  /// No description provided for @sectionToolBars.
  ///
  /// In ko, this message translates to:
  /// **'마디'**
  String get sectionToolBars;

  /// No description provided for @sectionToolRepeat.
  ///
  /// In ko, this message translates to:
  /// **'반복'**
  String get sectionToolRepeat;

  /// No description provided for @sectionToolRepeatLess.
  ///
  /// In ko, this message translates to:
  /// **'반복 줄이기'**
  String get sectionToolRepeatLess;

  /// No description provided for @sectionToolRepeatMore.
  ///
  /// In ko, this message translates to:
  /// **'반복 늘리기'**
  String get sectionToolRepeatMore;

  /// No description provided for @sectionToolDuplicate.
  ///
  /// In ko, this message translates to:
  /// **'복제'**
  String get sectionToolDuplicate;

  /// No description provided for @sectionToolDuplicateTip.
  ///
  /// In ko, this message translates to:
  /// **'이 섹션을 바로 뒤에 복제'**
  String get sectionToolDuplicateTip;

  /// No description provided for @sectionToolDelete.
  ///
  /// In ko, this message translates to:
  /// **'삭제'**
  String get sectionToolDelete;

  /// No description provided for @sectionToolDeleteTip.
  ///
  /// In ko, this message translates to:
  /// **'이 섹션 삭제'**
  String get sectionToolDeleteTip;

  /// No description provided for @sectionToolDeleteOnly.
  ///
  /// In ko, this message translates to:
  /// **'섹션이 하나뿐이라 지울 수 없어요'**
  String get sectionToolDeleteOnly;

  /// No description provided for @sectionAddAfter.
  ///
  /// In ko, this message translates to:
  /// **'고른 섹션 뒤에 섹션 추가'**
  String get sectionAddAfter;

  /// No description provided for @sectionChipBars.
  ///
  /// In ko, this message translates to:
  /// **'{n}마디'**
  String sectionChipBars(int n);

  /// No description provided for @sectionDragHint.
  ///
  /// In ko, this message translates to:
  /// **'끌어서 순서 바꾸기'**
  String get sectionDragHint;

  /// No description provided for @sectionResizeHint.
  ///
  /// In ko, this message translates to:
  /// **'끌어서 마디 수 바꾸기'**
  String get sectionResizeHint;

  /// No description provided for @sectionDeleteConfirm.
  ///
  /// In ko, this message translates to:
  /// **'섹션 {name}을(를) 지울까요? 안에 있는 음도 함께 지워져요.'**
  String sectionDeleteConfirm(String name);

  /// No description provided for @sectionMenuRename.
  ///
  /// In ko, this message translates to:
  /// **'이름 바꾸기'**
  String get sectionMenuRename;

  /// No description provided for @timelineZoomOut.
  ///
  /// In ko, this message translates to:
  /// **'축소'**
  String get timelineZoomOut;

  /// No description provided for @timelineZoomIn.
  ///
  /// In ko, this message translates to:
  /// **'확대'**
  String get timelineZoomIn;

  /// No description provided for @timelineZoomFit.
  ///
  /// In ko, this message translates to:
  /// **'두 번 누르면 전체 보기'**
  String get timelineZoomFit;

  /// No description provided for @trackKindMelody.
  ///
  /// In ko, this message translates to:
  /// **'멜로디'**
  String get trackKindMelody;

  /// No description provided for @trackKindBass.
  ///
  /// In ko, this message translates to:
  /// **'베이스'**
  String get trackKindBass;

  /// No description provided for @trackKindDrums.
  ///
  /// In ko, this message translates to:
  /// **'드럼'**
  String get trackKindDrums;

  /// No description provided for @trackKindSamplePad.
  ///
  /// In ko, this message translates to:
  /// **'샘플 패드'**
  String get trackKindSamplePad;

  /// No description provided for @trackKindVocal.
  ///
  /// In ko, this message translates to:
  /// **'보컬'**
  String get trackKindVocal;

  /// No description provided for @trackKindInstrument.
  ///
  /// In ko, this message translates to:
  /// **'악기 녹음'**
  String get trackKindInstrument;

  /// No description provided for @trackMenuTip.
  ///
  /// In ko, this message translates to:
  /// **'트랙 메뉴'**
  String get trackMenuTip;

  /// No description provided for @trackMenuRename.
  ///
  /// In ko, this message translates to:
  /// **'이름 바꾸기'**
  String get trackMenuRename;

  /// No description provided for @trackMenuInstrument.
  ///
  /// In ko, this message translates to:
  /// **'악기 바꾸기'**
  String get trackMenuInstrument;

  /// No description provided for @trackMenuDuplicate.
  ///
  /// In ko, this message translates to:
  /// **'트랙 복제'**
  String get trackMenuDuplicate;

  /// No description provided for @trackMenuClear.
  ///
  /// In ko, this message translates to:
  /// **'노트 모두 지우기'**
  String get trackMenuClear;

  /// No description provided for @trackMenuDelete.
  ///
  /// In ko, this message translates to:
  /// **'트랙 삭제'**
  String get trackMenuDelete;

  /// No description provided for @trackDeleteConfirm.
  ///
  /// In ko, this message translates to:
  /// **'{name} 트랙을 지울까요? 모든 섹션의 음이 함께 지워져요.'**
  String trackDeleteConfirm(String name);

  /// No description provided for @trackRowHint.
  ///
  /// In ko, this message translates to:
  /// **'두 번 누르거나 Enter를 누르면 음을 넣는 화면이 열려요'**
  String get trackRowHint;

  /// No description provided for @trackLimitReached.
  ///
  /// In ko, this message translates to:
  /// **'이 종류의 트랙은 더 추가할 수 없어요.'**
  String get trackLimitReached;

  /// No description provided for @shortcutRenameTrack.
  ///
  /// In ko, this message translates to:
  /// **'고른 트랙 이름 바꾸기'**
  String get shortcutRenameTrack;

  /// No description provided for @inspectorAdvanced.
  ///
  /// In ko, this message translates to:
  /// **'고급'**
  String get inspectorAdvanced;

  /// No description provided for @inspectorBalance.
  ///
  /// In ko, this message translates to:
  /// **'좌우'**
  String get inspectorBalance;

  /// No description provided for @balanceCenter.
  ///
  /// In ko, this message translates to:
  /// **'가운데'**
  String get balanceCenter;

  /// No description provided for @balanceLeft.
  ///
  /// In ko, this message translates to:
  /// **'왼쪽 {n}'**
  String balanceLeft(int n);

  /// No description provided for @balanceRight.
  ///
  /// In ko, this message translates to:
  /// **'오른쪽 {n}'**
  String balanceRight(int n);

  /// No description provided for @balanceLeftEnd.
  ///
  /// In ko, this message translates to:
  /// **'왼쪽'**
  String get balanceLeftEnd;

  /// No description provided for @balanceRightEnd.
  ///
  /// In ko, this message translates to:
  /// **'오른쪽'**
  String get balanceRightEnd;

  /// No description provided for @inspectorBalanceHint.
  ///
  /// In ko, this message translates to:
  /// **'두 번 누르거나 Alt+클릭하면 가운데로'**
  String get inspectorBalanceHint;

  /// No description provided for @editTracksLabel.
  ///
  /// In ko, this message translates to:
  /// **'트랙'**
  String get editTracksLabel;

  /// No description provided for @editTracksFold.
  ///
  /// In ko, this message translates to:
  /// **'트랙 목록 접기'**
  String get editTracksFold;

  /// No description provided for @editTracksUnfold.
  ///
  /// In ko, this message translates to:
  /// **'트랙 목록 펼치기'**
  String get editTracksUnfold;

  /// No description provided for @editTrackPick.
  ///
  /// In ko, this message translates to:
  /// **'편집할 트랙 고르기'**
  String get editTrackPick;

  /// No description provided for @editSectionChip.
  ///
  /// In ko, this message translates to:
  /// **'{name} · {bars}'**
  String editSectionChip(String name, String bars);

  /// No description provided for @addTrackTitleDesktop.
  ///
  /// In ko, this message translates to:
  /// **'어떤 트랙을 추가할까요?'**
  String get addTrackTitleDesktop;

  /// No description provided for @addTrackDescMelody.
  ///
  /// In ko, this message translates to:
  /// **'피아노 · 기타 · 신스 등'**
  String get addTrackDescMelody;

  /// No description provided for @addTrackDescBass.
  ///
  /// In ko, this message translates to:
  /// **'낮은 음을 받쳐 줘요'**
  String get addTrackDescBass;

  /// No description provided for @addTrackDescDrums.
  ///
  /// In ko, this message translates to:
  /// **'킥 · 스네어 · 하이햇'**
  String get addTrackDescDrums;

  /// No description provided for @addTrackDescSamplePad.
  ///
  /// In ko, this message translates to:
  /// **'꾸밈 소리와 내가 녹음한 소리'**
  String get addTrackDescSamplePad;

  /// No description provided for @addTrackDescVocal.
  ///
  /// In ko, this message translates to:
  /// **'목소리를 녹음해요'**
  String get addTrackDescVocal;

  /// No description provided for @addTrackDescInstrument.
  ///
  /// In ko, this message translates to:
  /// **'기타를 연결해 녹음해요'**
  String get addTrackDescInstrument;

  /// No description provided for @shortcutRecord.
  ///
  /// In ko, this message translates to:
  /// **'녹음'**
  String get shortcutRecord;

  /// No description provided for @shortcutSave.
  ///
  /// In ko, this message translates to:
  /// **'저장'**
  String get shortcutSave;

  /// No description provided for @shortcutUndo.
  ///
  /// In ko, this message translates to:
  /// **'실행 취소'**
  String get shortcutUndo;

  /// No description provided for @shortcutRedo.
  ///
  /// In ko, this message translates to:
  /// **'다시 실행'**
  String get shortcutRedo;

  /// No description provided for @shortcutDuplicateLinked.
  ///
  /// In ko, this message translates to:
  /// **'섹션 연결 복제'**
  String get shortcutDuplicateLinked;

  /// No description provided for @shortcutRangeLoop.
  ///
  /// In ko, this message translates to:
  /// **'구간 반복 켜기/끄기'**
  String get shortcutRangeLoop;

  /// No description provided for @shortcutMixer.
  ///
  /// In ko, this message translates to:
  /// **'믹서'**
  String get shortcutMixer;

  /// No description provided for @shortcutHelp.
  ///
  /// In ko, this message translates to:
  /// **'단축키 보기'**
  String get shortcutHelp;

  /// No description provided for @shortcutHelpLegatoNote.
  ///
  /// In ko, this message translates to:
  /// **'그리드(고르기)에 포커스가 있고 고칠 노트가 있으면 Ctrl/⌘+L은 기존대로 레가토입니다(선택이 없으면 트랙 전체). 그 밖에는 구간 반복입니다.'**
  String get shortcutHelpLegatoNote;

  /// No description provided for @shortcutHelpTypingNote.
  ///
  /// In ko, this message translates to:
  /// **'글자를 입력하는 중에는 단축키가 동작하지 않습니다.'**
  String get shortcutHelpTypingNote;

  /// No description provided for @shortcutSectionWorkspace.
  ///
  /// In ko, this message translates to:
  /// **'작업 공간'**
  String get shortcutSectionWorkspace;

  /// No description provided for @shortcutSectionPianoRoll.
  ///
  /// In ko, this message translates to:
  /// **'그리드 (넣기 · 고르기)'**
  String get shortcutSectionPianoRoll;

  /// No description provided for @shortcutSectionGuitar.
  ///
  /// In ko, this message translates to:
  /// **'기타 트랙의 그리드'**
  String get shortcutSectionGuitar;

  /// No description provided for @shortcutSectionDrums.
  ///
  /// In ko, this message translates to:
  /// **'드럼 그리드 (선택 모드)'**
  String get shortcutSectionDrums;

  /// No description provided for @shortcutEditDeselect.
  ///
  /// In ko, this message translates to:
  /// **'선택 해제'**
  String get shortcutEditDeselect;

  /// No description provided for @shortcutEditSelectAll.
  ///
  /// In ko, this message translates to:
  /// **'전체 선택'**
  String get shortcutEditSelectAll;

  /// No description provided for @shortcutEditArpeggiate.
  ///
  /// In ko, this message translates to:
  /// **'아르페지오'**
  String get shortcutEditArpeggiate;

  /// No description provided for @shortcutEditCopy.
  ///
  /// In ko, this message translates to:
  /// **'복사 (선택한 노트)'**
  String get shortcutEditCopy;

  /// No description provided for @shortcutEditPaste.
  ///
  /// In ko, this message translates to:
  /// **'붙여넣기 (넣기 도구에서도)'**
  String get shortcutEditPaste;

  /// No description provided for @shortcutEditDuplicate.
  ///
  /// In ko, this message translates to:
  /// **'복제'**
  String get shortcutEditDuplicate;

  /// No description provided for @shortcutEditSplitPlayhead.
  ///
  /// In ko, this message translates to:
  /// **'재생 위치에서 분할'**
  String get shortcutEditSplitPlayhead;

  /// No description provided for @shortcutEditSplitSheet.
  ///
  /// In ko, this message translates to:
  /// **'분할 설정'**
  String get shortcutEditSplitSheet;

  /// No description provided for @shortcutEditGlue.
  ///
  /// In ko, this message translates to:
  /// **'붙이기'**
  String get shortcutEditGlue;

  /// No description provided for @shortcutEditLegato.
  ///
  /// In ko, this message translates to:
  /// **'레가토 (선택한 노트, 선택이 없으면 트랙 전체)'**
  String get shortcutEditLegato;

  /// No description provided for @shortcutEditQuantize.
  ///
  /// In ko, this message translates to:
  /// **'박자 맞추기 (선택, 없으면 트랙 전체)'**
  String get shortcutEditQuantize;

  /// No description provided for @shortcutEditQuantizeSettings.
  ///
  /// In ko, this message translates to:
  /// **'박자 맞추기 설정'**
  String get shortcutEditQuantizeSettings;

  /// No description provided for @shortcutEditHumanize.
  ///
  /// In ko, this message translates to:
  /// **'휴머나이즈 (선택, 없으면 트랙 전체)'**
  String get shortcutEditHumanize;

  /// No description provided for @shortcutEditFitScale.
  ///
  /// In ko, this message translates to:
  /// **'스케일에 맞추기 (곡에 스케일이 있을 때)'**
  String get shortcutEditFitScale;

  /// No description provided for @shortcutEditChordStampMode.
  ///
  /// In ko, this message translates to:
  /// **'한 음 ⇄ 코드로 넣기 (모든 도구)'**
  String get shortcutEditChordStampMode;

  /// No description provided for @shortcutEditDelete.
  ///
  /// In ko, this message translates to:
  /// **'삭제'**
  String get shortcutEditDelete;

  /// No description provided for @shortcutEditMute.
  ///
  /// In ko, this message translates to:
  /// **'소리 끄기/켜기'**
  String get shortcutEditMute;

  /// No description provided for @shortcutEditChordBelow.
  ///
  /// In ko, this message translates to:
  /// **'선택한 노트에 화음 넣기'**
  String get shortcutEditChordBelow;

  /// No description provided for @shortcutEditChordType.
  ///
  /// In ko, this message translates to:
  /// **'화음 종류 고르기'**
  String get shortcutEditChordType;

  /// No description provided for @shortcutEditMove.
  ///
  /// In ko, this message translates to:
  /// **'앞뒤로 옮기기'**
  String get shortcutEditMove;

  /// No description provided for @shortcutEditLength.
  ///
  /// In ko, this message translates to:
  /// **'길이 줄이기/늘리기'**
  String get shortcutEditLength;

  /// No description provided for @shortcutEditSemitone.
  ///
  /// In ko, this message translates to:
  /// **'반음 올리기/내리기'**
  String get shortcutEditSemitone;

  /// No description provided for @shortcutEditOctave.
  ///
  /// In ko, this message translates to:
  /// **'옥타브 올리기/내리기'**
  String get shortcutEditOctave;

  /// No description provided for @shortcutGuitarStroke.
  ///
  /// In ko, this message translates to:
  /// **'다운/업 스트로크'**
  String get shortcutGuitarStroke;

  /// No description provided for @shortcutGuitarStrings.
  ///
  /// In ko, this message translates to:
  /// **'줄 배정'**
  String get shortcutGuitarStrings;

  /// No description provided for @shortcutGuitarRing.
  ///
  /// In ko, this message translates to:
  /// **'울림 아르페지오'**
  String get shortcutGuitarRing;

  /// No description provided for @shortcutDrumToggleSelect.
  ///
  /// In ko, this message translates to:
  /// **'그리기 ⇄ 선택 모드 (모든 모드)'**
  String get shortcutDrumToggleSelect;

  /// No description provided for @shortcutDrumMoveFine.
  ///
  /// In ko, this message translates to:
  /// **'조금씩 옮기기'**
  String get shortcutDrumMoveFine;

  /// No description provided for @shortcutDrumVelocity.
  ///
  /// In ko, this message translates to:
  /// **'강약 올리기/내리기'**
  String get shortcutDrumVelocity;

  /// No description provided for @shortcutDrumVelocityBig.
  ///
  /// In ko, this message translates to:
  /// **'강약 크게 올리기/내리기'**
  String get shortcutDrumVelocityBig;

  /// No description provided for @bandLinkedNotice.
  ///
  /// In ko, this message translates to:
  /// **'연결된 구간 {count}개에 함께 적용'**
  String bandLinkedNotice(int count);

  /// No description provided for @bandRepeats.
  ///
  /// In ko, this message translates to:
  /// **'반복'**
  String get bandRepeats;

  /// No description provided for @bandDeleteSection.
  ///
  /// In ko, this message translates to:
  /// **'섹션 삭제'**
  String get bandDeleteSection;

  /// No description provided for @rulerTooltip.
  ///
  /// In ko, this message translates to:
  /// **'끌어서 반복 구간 지정 · 양 끝을 끌어 조절 · 클릭해서 재생 위치 이동'**
  String get rulerTooltip;

  /// No description provided for @auditionRestart.
  ///
  /// In ko, this message translates to:
  /// **'같은 구간 처음부터 듣기'**
  String get auditionRestart;

  /// No description provided for @soloCompareFull.
  ///
  /// In ko, this message translates to:
  /// **'Solo {count} · 전체와 비교'**
  String soloCompareFull(int count);

  /// No description provided for @soloCompareBack.
  ///
  /// In ko, this message translates to:
  /// **'전체 파트 · Solo로 비교'**
  String get soloCompareBack;

  /// No description provided for @soloClear.
  ///
  /// In ko, this message translates to:
  /// **'해제'**
  String get soloClear;

  /// No description provided for @soloOpenVelocity.
  ///
  /// In ko, this message translates to:
  /// **'강약 보기'**
  String get soloOpenVelocity;

  /// No description provided for @soloIssueMuted.
  ///
  /// In ko, this message translates to:
  /// **'음소거가 켜져 있어요'**
  String get soloIssueMuted;

  /// No description provided for @soloIssueZeroVolume.
  ///
  /// In ko, this message translates to:
  /// **'트랙 음량이 0이에요'**
  String get soloIssueZeroVolume;

  /// No description provided for @soloIssueNoNotes.
  ///
  /// In ko, this message translates to:
  /// **'이 구간에 재생할 노트·오디오가 없어요'**
  String get soloIssueNoNotes;

  /// No description provided for @soloIssueVeryQuiet.
  ///
  /// In ko, this message translates to:
  /// **'노트 강약 {min}–{max}/127 · 매우 작게 들릴 수 있어요'**
  String soloIssueVeryQuiet(int min, int max);

  /// No description provided for @soloIssueOpenHint.
  ///
  /// In ko, this message translates to:
  /// **'눌러서 강약 보기'**
  String get soloIssueOpenHint;

  /// No description provided for @shortcutViewToggle.
  ///
  /// In ko, this message translates to:
  /// **'편곡 ↔ 편집 보기'**
  String get shortcutViewToggle;

  /// No description provided for @shortcutOpenEditor.
  ///
  /// In ko, this message translates to:
  /// **'선택한 트랙 편집 (편곡 보기)'**
  String get shortcutOpenEditor;

  /// No description provided for @viewArrange.
  ///
  /// In ko, this message translates to:
  /// **'편곡'**
  String get viewArrange;

  /// No description provided for @viewEdit.
  ///
  /// In ko, this message translates to:
  /// **'편집'**
  String get viewEdit;

  /// No description provided for @viewLocked.
  ///
  /// In ko, this message translates to:
  /// **'녹음 중에는 보기를 바꿀 수 없어요'**
  String get viewLocked;

  /// No description provided for @minimapEditing.
  ///
  /// In ko, this message translates to:
  /// **'{track} 편집 중'**
  String minimapEditing(String track);

  /// No description provided for @minimapToArrange.
  ///
  /// In ko, this message translates to:
  /// **'편곡 보기로'**
  String get minimapToArrange;

  /// No description provided for @minimapOverviewTooltip.
  ///
  /// In ko, this message translates to:
  /// **'곡 전체 · 클릭: 재생 위치 이동 · 사각형 끌기: 그리드 이동'**
  String get minimapOverviewTooltip;

  /// No description provided for @shortcutInspector.
  ///
  /// In ko, this message translates to:
  /// **'인스펙터 접기 / 펼치기'**
  String get shortcutInspector;

  /// No description provided for @inspectorTrack.
  ///
  /// In ko, this message translates to:
  /// **'트랙'**
  String get inspectorTrack;

  /// No description provided for @inspectorNotes.
  ///
  /// In ko, this message translates to:
  /// **'노트 {count}'**
  String inspectorNotes(int count);

  /// No description provided for @inspectorCollapse.
  ///
  /// In ko, this message translates to:
  /// **'인스펙터 접기'**
  String get inspectorCollapse;

  /// No description provided for @inspectorExpand.
  ///
  /// In ko, this message translates to:
  /// **'인스펙터 펼치기'**
  String get inspectorExpand;

  /// No description provided for @inspectorSummary.
  ///
  /// In ko, this message translates to:
  /// **'노트 {notes}개 · {bars}마디'**
  String inspectorSummary(int notes, int bars);

  /// No description provided for @inspectorInstrument.
  ///
  /// In ko, this message translates to:
  /// **'악기'**
  String get inspectorInstrument;

  /// No description provided for @inspectorOctave.
  ///
  /// In ko, this message translates to:
  /// **'옥타브'**
  String get inspectorOctave;

  /// No description provided for @inspectorVolume.
  ///
  /// In ko, this message translates to:
  /// **'볼륨'**
  String get inspectorVolume;

  /// No description provided for @inspectorMute.
  ///
  /// In ko, this message translates to:
  /// **'음소거'**
  String get inspectorMute;

  /// No description provided for @inspectorMidiImport.
  ///
  /// In ko, this message translates to:
  /// **'MIDI 파일에서 가져오기'**
  String get inspectorMidiImport;

  /// No description provided for @inspectorClear.
  ///
  /// In ko, this message translates to:
  /// **'노트 모두 지우기'**
  String get inspectorClear;

  /// No description provided for @inspectorNoNotes.
  ///
  /// In ko, this message translates to:
  /// **'그리드에서 노트를 고르면 여기서 편집해요'**
  String get inspectorNoNotes;

  /// No description provided for @inspectorSelectedNotes.
  ///
  /// In ko, this message translates to:
  /// **'고른 노트 {count}개'**
  String inspectorSelectedNotes(int count);

  /// No description provided for @inspectorPosition.
  ///
  /// In ko, this message translates to:
  /// **'위치'**
  String get inspectorPosition;

  /// No description provided for @inspectorLength.
  ///
  /// In ko, this message translates to:
  /// **'길이'**
  String get inspectorLength;

  /// No description provided for @inspectorGuitar.
  ///
  /// In ko, this message translates to:
  /// **'기타 스트로크·줄'**
  String get inspectorGuitar;

  /// No description provided for @inspectorSettings.
  ///
  /// In ko, this message translates to:
  /// **'설정'**
  String get inspectorSettings;

  /// No description provided for @inspectorDrumSelectHint.
  ///
  /// In ko, this message translates to:
  /// **'선택 모드에서 노트를 고르세요'**
  String get inspectorDrumSelectHint;

  /// No description provided for @velocityLaneRow.
  ///
  /// In ko, this message translates to:
  /// **'강약'**
  String get velocityLaneRow;

  /// No description provided for @velocityLaneFold.
  ///
  /// In ko, this message translates to:
  /// **'강약 막대 접기'**
  String get velocityLaneFold;

  /// No description provided for @velocityLaneUnfold.
  ///
  /// In ko, this message translates to:
  /// **'강약 막대 펼치기'**
  String get velocityLaneUnfold;

  /// No description provided for @gridOutOfKeyCount.
  ///
  /// In ko, this message translates to:
  /// **'키 밖 음 {count}개'**
  String gridOutOfKeyCount(int count);

  /// No description provided for @humPrimary.
  ///
  /// In ko, this message translates to:
  /// **'허밍으로 넣기'**
  String get humPrimary;

  /// No description provided for @shortcutHum.
  ///
  /// In ko, this message translates to:
  /// **'허밍으로 넣기'**
  String get shortcutHum;

  /// No description provided for @shortcutHelpHumNote.
  ///
  /// In ko, this message translates to:
  /// **'그리드·드럼 그리드에 포커스가 있고 고칠 노트가 있으면 Ctrl/⌘+Shift+H는 기존대로 휴머나이즈입니다. 그 밖에는 활성 트랙의 허밍 창을 엽니다.'**
  String get shortcutHelpHumNote;

  /// No description provided for @gridToolAdd.
  ///
  /// In ko, this message translates to:
  /// **'넣기'**
  String get gridToolAdd;

  /// No description provided for @gridToolPick.
  ///
  /// In ko, this message translates to:
  /// **'고르기'**
  String get gridToolPick;

  /// No description provided for @gridToolErase.
  ///
  /// In ko, this message translates to:
  /// **'지우기'**
  String get gridToolErase;

  /// No description provided for @gridAddSingle.
  ///
  /// In ko, this message translates to:
  /// **'한 음'**
  String get gridAddSingle;

  /// No description provided for @gridAddChord.
  ///
  /// In ko, this message translates to:
  /// **'코드'**
  String get gridAddChord;

  /// No description provided for @gridPickedCount.
  ///
  /// In ko, this message translates to:
  /// **'{count}개 고름'**
  String gridPickedCount(int count);

  /// No description provided for @gridKeyButton.
  ///
  /// In ko, this message translates to:
  /// **'키'**
  String get gridKeyButton;

  /// No description provided for @gridKeyOnlyTitle.
  ///
  /// In ko, this message translates to:
  /// **'키 안의 음만 보기'**
  String get gridKeyOnlyTitle;

  /// No description provided for @gridKeyOnlyHint.
  ///
  /// In ko, this message translates to:
  /// **'{key}에 없는 줄을 숨겨요'**
  String gridKeyOnlyHint(String key);

  /// No description provided for @gridKeySnapTitle.
  ///
  /// In ko, this message translates to:
  /// **'키에 맞춰 넣기'**
  String get gridKeySnapTitle;

  /// No description provided for @gridKeySnapHint.
  ///
  /// In ko, this message translates to:
  /// **'키 밖의 음은 가까운 음으로 옮겨요'**
  String get gridKeySnapHint;

  /// No description provided for @gridKeyChromatic.
  ///
  /// In ko, this message translates to:
  /// **'크로매틱에서는 모든 음이 키 안에 있어요'**
  String get gridKeyChromatic;

  /// No description provided for @gridHum.
  ///
  /// In ko, this message translates to:
  /// **'허밍'**
  String get gridHum;

  /// No description provided for @sectionGrew.
  ///
  /// In ko, this message translates to:
  /// **'섹션을 {bars}마디로 늘렸어요'**
  String sectionGrew(int bars);

  /// No description provided for @sectionGrowMax.
  ///
  /// In ko, this message translates to:
  /// **'16마디가 가장 길어요'**
  String get sectionGrowMax;

  /// No description provided for @inspectorVelocity.
  ///
  /// In ko, this message translates to:
  /// **'강약'**
  String get inspectorVelocity;

  /// No description provided for @inspectorVariation.
  ///
  /// In ko, this message translates to:
  /// **'강약 변화'**
  String get inspectorVariation;

  /// No description provided for @inspectorRename.
  ///
  /// In ko, this message translates to:
  /// **'이름 바꾸기'**
  String get inspectorRename;

  /// No description provided for @inspectorDrumKit.
  ///
  /// In ko, this message translates to:
  /// **'드럼 세트'**
  String get inspectorDrumKit;

  /// No description provided for @inspectorClearTake.
  ///
  /// In ko, this message translates to:
  /// **'녹음 지우기'**
  String get inspectorClearTake;

  /// No description provided for @inspectorNotesCleared.
  ///
  /// In ko, this message translates to:
  /// **'노트를 모두 지웠어요'**
  String get inspectorNotesCleared;

  /// No description provided for @inspectorTakeCleared.
  ///
  /// In ko, this message translates to:
  /// **'녹음을 지웠어요'**
  String get inspectorTakeCleared;

  /// No description provided for @inspectorHasTake.
  ///
  /// In ko, this message translates to:
  /// **'녹음 있음 · {bars}마디'**
  String inspectorHasTake(int bars);

  /// No description provided for @inspectorNoTake.
  ///
  /// In ko, this message translates to:
  /// **'녹음 없음'**
  String get inspectorNoTake;

  /// No description provided for @noteQuantize.
  ///
  /// In ko, this message translates to:
  /// **'박자 맞추기'**
  String get noteQuantize;

  /// No description provided for @noteAddChord.
  ///
  /// In ko, this message translates to:
  /// **'화음 넣기'**
  String get noteAddChord;

  /// No description provided for @noteArpeggio.
  ///
  /// In ko, this message translates to:
  /// **'아르페지오'**
  String get noteArpeggio;

  /// No description provided for @noteQuantizeValue.
  ///
  /// In ko, this message translates to:
  /// **'박자 맞추기 {value}'**
  String noteQuantizeValue(String value);

  /// No description provided for @noteAddChordType.
  ///
  /// In ko, this message translates to:
  /// **'화음 넣기 {type}'**
  String noteAddChordType(String type);

  /// No description provided for @noteVariationValue.
  ///
  /// In ko, this message translates to:
  /// **'강약 변화 {value}'**
  String noteVariationValue(String value);

  /// No description provided for @noteSplit.
  ///
  /// In ko, this message translates to:
  /// **'분할'**
  String get noteSplit;

  /// No description provided for @noteGlue.
  ///
  /// In ko, this message translates to:
  /// **'붙이기'**
  String get noteGlue;

  /// No description provided for @noteLegato.
  ///
  /// In ko, this message translates to:
  /// **'레가토'**
  String get noteLegato;

  /// No description provided for @noteFitScale.
  ///
  /// In ko, this message translates to:
  /// **'스케일에 맞추기'**
  String get noteFitScale;

  /// No description provided for @noteHumanize.
  ///
  /// In ko, this message translates to:
  /// **'휴머나이즈'**
  String get noteHumanize;

  /// No description provided for @noteHumanizeTip.
  ///
  /// In ko, this message translates to:
  /// **'휴머나이즈 · 길게 누르거나 우클릭하면 설정'**
  String get noteHumanizeTip;

  /// No description provided for @noteDuplicate.
  ///
  /// In ko, this message translates to:
  /// **'복제'**
  String get noteDuplicate;

  /// No description provided for @noteMute.
  ///
  /// In ko, this message translates to:
  /// **'소리 끄기'**
  String get noteMute;

  /// No description provided for @noteUnmute.
  ///
  /// In ko, this message translates to:
  /// **'소리 켜기'**
  String get noteUnmute;

  /// No description provided for @noteLock.
  ///
  /// In ko, this message translates to:
  /// **'잠금'**
  String get noteLock;

  /// No description provided for @noteUnlock.
  ///
  /// In ko, this message translates to:
  /// **'잠금 풀기'**
  String get noteUnlock;

  /// No description provided for @noteDelete.
  ///
  /// In ko, this message translates to:
  /// **'삭제'**
  String get noteDelete;

  /// No description provided for @drumToolAdd.
  ///
  /// In ko, this message translates to:
  /// **'넣기'**
  String get drumToolAdd;

  /// No description provided for @drumToolPick.
  ///
  /// In ko, this message translates to:
  /// **'고르기'**
  String get drumToolPick;

  /// No description provided for @drumHandLeft.
  ///
  /// In ko, this message translates to:
  /// **'왼손'**
  String get drumHandLeft;

  /// No description provided for @drumHandRight.
  ///
  /// In ko, this message translates to:
  /// **'오른손'**
  String get drumHandRight;

  /// No description provided for @drumKeys.
  ///
  /// In ko, this message translates to:
  /// **'연주 키'**
  String get drumKeys;

  /// No description provided for @drumKeysTitle.
  ///
  /// In ko, this message translates to:
  /// **'연주 키 설정'**
  String get drumKeysTitle;

  /// No description provided for @drumKeysHint.
  ///
  /// In ko, this message translates to:
  /// **'한 손에 네 개까지. 상자를 고르고 새 키를 누르세요.'**
  String get drumKeysHint;

  /// No description provided for @drumKeysTaken.
  ///
  /// In ko, this message translates to:
  /// **'이미 쓰는 키예요'**
  String get drumKeysTaken;

  /// No description provided for @drumKeysNotAllowed.
  ///
  /// In ko, this message translates to:
  /// **'글자, 숫자, 문장 부호 키만 쓸 수 있어요'**
  String get drumKeysNotAllowed;

  /// No description provided for @drumKeysReset.
  ///
  /// In ko, this message translates to:
  /// **'기본값'**
  String get drumKeysReset;

  /// No description provided for @drumSoundsAdd.
  ///
  /// In ko, this message translates to:
  /// **'소리'**
  String get drumSoundsAdd;

  /// No description provided for @drumSoundsTitle.
  ///
  /// In ko, this message translates to:
  /// **'드럼 소리 고르기'**
  String get drumSoundsTitle;

  /// No description provided for @drumSoundsRemoveAsk.
  ///
  /// In ko, this message translates to:
  /// **'이 줄의 음 {count}개도 지워요'**
  String drumSoundsRemoveAsk(int count);

  /// No description provided for @drumOpenHihat.
  ///
  /// In ko, this message translates to:
  /// **'열린 하이햇'**
  String get drumOpenHihat;

  /// No description provided for @drumTomHigh.
  ///
  /// In ko, this message translates to:
  /// **'탐'**
  String get drumTomHigh;

  /// No description provided for @beatbox.
  ///
  /// In ko, this message translates to:
  /// **'비트박스'**
  String get beatbox;

  /// No description provided for @beatboxTitle.
  ///
  /// In ko, this message translates to:
  /// **'비트박스로 넣기'**
  String get beatboxTitle;

  /// No description provided for @beatboxHint.
  ///
  /// In ko, this message translates to:
  /// **'박자에 맞춰 입으로 소리를 내세요'**
  String get beatboxHint;

  /// No description provided for @beatboxKick.
  ///
  /// In ko, this message translates to:
  /// **'\"쿵\" → 킥'**
  String get beatboxKick;

  /// No description provided for @beatboxSnare.
  ///
  /// In ko, this message translates to:
  /// **'\"탁\" → 스네어'**
  String get beatboxSnare;

  /// No description provided for @beatboxHihat.
  ///
  /// In ko, this message translates to:
  /// **'\"츠\" → 하이햇'**
  String get beatboxHihat;

  /// No description provided for @beatboxOnly.
  ///
  /// In ko, this message translates to:
  /// **'이 세 가지 소리만 알아들어요'**
  String get beatboxOnly;

  /// No description provided for @noTracksTitle.
  ///
  /// In ko, this message translates to:
  /// **'아직 트랙이 없어요'**
  String get noTracksTitle;

  /// No description provided for @noTracksHint.
  ///
  /// In ko, this message translates to:
  /// **'어떤 트랙부터 만들까요? 나중에 얼마든지 더하거나 지울 수 있어요.'**
  String get noTracksHint;

  /// No description provided for @noTracksHum.
  ///
  /// In ko, this message translates to:
  /// **'허밍으로 트랙을 만들 수도 있어요'**
  String get noTracksHum;

  /// No description provided for @noTracksInspector.
  ///
  /// In ko, this message translates to:
  /// **'트랙을 추가하면 여기에 설정이 보여요'**
  String get noTracksInspector;

  /// No description provided for @noTracksEditDisabled.
  ///
  /// In ko, this message translates to:
  /// **'트랙을 먼저 추가하세요'**
  String get noTracksEditDisabled;

  /// No description provided for @firstTrackHint.
  ///
  /// In ko, this message translates to:
  /// **'줄을 더블클릭하거나 Enter를 누르면 음을 넣는 화면이 열려요'**
  String get firstTrackHint;

  /// No description provided for @emptyGridTitle.
  ///
  /// In ko, this message translates to:
  /// **'첫 음을 넣어 볼까요?'**
  String get emptyGridTitle;

  /// No description provided for @emptyGridTip1.
  ///
  /// In ko, this message translates to:
  /// **'칸을 누르면 음이 들어가고, 끌면 길어져요'**
  String get emptyGridTip1;

  /// No description provided for @emptyGridTip2.
  ///
  /// In ko, this message translates to:
  /// **'밝은 줄은 곡의 키에 어울리는 음이에요'**
  String get emptyGridTip2;

  /// No description provided for @emptyGridTip3.
  ///
  /// In ko, this message translates to:
  /// **'오른쪽 위 \"허밍\"으로 흥얼거려 넣을 수도 있어요'**
  String get emptyGridTip3;

  /// No description provided for @newSongTitle.
  ///
  /// In ko, this message translates to:
  /// **'새 곡을 어떻게 시작할까요?'**
  String get newSongTitle;

  /// No description provided for @newSongHum.
  ///
  /// In ko, this message translates to:
  /// **'허밍으로 시작'**
  String get newSongHum;

  /// No description provided for @newSongHumDesc.
  ///
  /// In ko, this message translates to:
  /// **'흥얼거린 멜로디를 악기 소리로 바꿔서 들어 보고 곡에 넣어요.'**
  String get newSongHumDesc;

  /// No description provided for @newSongMidi.
  ///
  /// In ko, this message translates to:
  /// **'MIDI 파일로 시작'**
  String get newSongMidi;

  /// No description provided for @newSongMidiDesc.
  ///
  /// In ko, this message translates to:
  /// **'만들어 둔 .mid 파일을 골라서 그 곡이 들어간 편집기를 열어요.'**
  String get newSongMidiDesc;

  /// No description provided for @newSongBlank.
  ///
  /// In ko, this message translates to:
  /// **'빈 편집기로 시작'**
  String get newSongBlank;

  /// No description provided for @newSongBlankDesc.
  ///
  /// In ko, this message translates to:
  /// **'트랙이 하나도 없는 편집기를 바로 열어요.'**
  String get newSongBlankDesc;

  /// No description provided for @firstSongCardCta.
  ///
  /// In ko, this message translates to:
  /// **'새 곡 시작하기'**
  String get firstSongCardCta;

  /// No description provided for @midiPickFilter.
  ///
  /// In ko, this message translates to:
  /// **'MIDI 파일'**
  String get midiPickFilter;

  /// No description provided for @midiOpenedToast.
  ///
  /// In ko, this message translates to:
  /// **'{name}을 열었어요 · 트랙 {tracks}개 · {bars}마디'**
  String midiOpenedToast(String name, int tracks, int bars);

  /// No description provided for @midiOpenFailedTitle.
  ///
  /// In ko, this message translates to:
  /// **'이 MIDI 파일을 읽지 못했어요'**
  String get midiOpenFailedTitle;

  /// No description provided for @midiOpenFailedBody.
  ///
  /// In ko, this message translates to:
  /// **'파일이 손상됐거나 지원하지 않는 형식일 수 있어요. 다른 파일로 다시 해 보세요.'**
  String get midiOpenFailedBody;

  /// No description provided for @midiPickAnother.
  ///
  /// In ko, this message translates to:
  /// **'다른 파일 고르기'**
  String get midiPickAnother;

  /// No description provided for @midiFailTempo.
  ///
  /// In ko, this message translates to:
  /// **'템포가 중간에 바뀌는 파일은 아직 열 수 없어요'**
  String get midiFailTempo;

  /// No description provided for @midiFailMeter.
  ///
  /// In ko, this message translates to:
  /// **'4/4 박자가 아닌 파일은 아직 열 수 없어요'**
  String get midiFailMeter;

  /// No description provided for @midiFailBpm.
  ///
  /// In ko, this message translates to:
  /// **'빠르기가 40~240 BPM의 정수가 아닌 파일은 아직 열 수 없어요'**
  String get midiFailBpm;

  /// No description provided for @midiFailLong.
  ///
  /// In ko, this message translates to:
  /// **'128마디보다 긴 파일은 아직 열 수 없어요'**
  String get midiFailLong;

  /// No description provided for @midiFailLanes.
  ///
  /// In ko, this message translates to:
  /// **'악기 줄이 너무 많은 파일은 아직 열 수 없어요'**
  String get midiFailLanes;

  /// No description provided for @midiFailEmpty.
  ///
  /// In ko, this message translates to:
  /// **'음이 하나도 없는 파일이에요'**
  String get midiFailEmpty;

  /// No description provided for @humStartTitle.
  ///
  /// In ko, this message translates to:
  /// **'허밍으로 시작'**
  String get humStartTitle;

  /// No description provided for @humReviewSteps1.
  ///
  /// In ko, this message translates to:
  /// **'녹음'**
  String get humReviewSteps1;

  /// No description provided for @humReviewSteps2.
  ///
  /// In ko, this message translates to:
  /// **'들어 보기'**
  String get humReviewSteps2;

  /// No description provided for @humReviewSteps3.
  ///
  /// In ko, this message translates to:
  /// **'편집기'**
  String get humReviewSteps3;

  /// No description provided for @humReadyTitle.
  ///
  /// In ko, this message translates to:
  /// **'멜로디를 흥얼거려 주세요'**
  String get humReadyTitle;

  /// No description provided for @humReadyTip1.
  ///
  /// In ko, this message translates to:
  /// **'조용한 곳에서, 준비 박자 네 번 뒤에 시작해요'**
  String get humReadyTip1;

  /// No description provided for @humReadyTip2.
  ///
  /// In ko, this message translates to:
  /// **'최대 20초까지 녹음돼요'**
  String get humReadyTip2;

  /// No description provided for @humReadyTip3.
  ///
  /// In ko, this message translates to:
  /// **'노트로 바꿀 때 인터넷 연결이 필요해요'**
  String get humReadyTip3;

  /// No description provided for @humReadyMicOk.
  ///
  /// In ko, this message translates to:
  /// **'소리가 잘 들어와요'**
  String get humReadyMicOk;

  /// No description provided for @humReadyMicSilent.
  ///
  /// In ko, this message translates to:
  /// **'소리가 들어오지 않아요'**
  String get humReadyMicSilent;

  /// No description provided for @humReadyStart.
  ///
  /// In ko, this message translates to:
  /// **'녹음 시작'**
  String get humReadyStart;

  /// No description provided for @humReadyTempo.
  ///
  /// In ko, this message translates to:
  /// **'빠르기 {bpm} BPM · 박자 소리에 맞춰 불러요'**
  String humReadyTempo(int bpm);

  /// No description provided for @humReadyTempoFlash.
  ///
  /// In ko, this message translates to:
  /// **'빠르기 {bpm} BPM · 박자는 화면 깜빡임으로 보여요'**
  String humReadyTempoFlash(int bpm);

  /// No description provided for @humMicDefault.
  ///
  /// In ko, this message translates to:
  /// **'기본 마이크'**
  String get humMicDefault;

  /// No description provided for @humMicPick.
  ///
  /// In ko, this message translates to:
  /// **'마이크 고르기'**
  String get humMicPick;

  /// No description provided for @humCountInHint.
  ///
  /// In ko, this message translates to:
  /// **'준비 박자 · 곧 시작해요'**
  String get humCountInHint;

  /// No description provided for @humRecording.
  ///
  /// In ko, this message translates to:
  /// **'녹음 중'**
  String get humRecording;

  /// No description provided for @humRecRestart.
  ///
  /// In ko, this message translates to:
  /// **'처음부터 다시'**
  String get humRecRestart;

  /// No description provided for @humRecDone.
  ///
  /// In ko, this message translates to:
  /// **'다 불렀어요'**
  String get humRecDone;

  /// No description provided for @humConvertingTitle.
  ///
  /// In ko, this message translates to:
  /// **'노트로 바꾸는 중이에요'**
  String get humConvertingTitle;

  /// No description provided for @humConvertingHint.
  ///
  /// In ko, this message translates to:
  /// **'보통 몇 초면 끝나요. 녹음은 안전하게 남아 있어요.'**
  String get humConvertingHint;

  /// No description provided for @humFailTitle.
  ///
  /// In ko, this message translates to:
  /// **'허밍을 노트로 바꾸지 못했어요'**
  String get humFailTitle;

  /// No description provided for @humFailKept.
  ///
  /// In ko, this message translates to:
  /// **'녹음은 그대로 남아 있어서 다시 부르지 않아도 돼요.'**
  String get humFailKept;

  /// No description provided for @humFailRetry.
  ///
  /// In ko, this message translates to:
  /// **'같은 녹음으로 다시 시도'**
  String get humFailRetry;

  /// No description provided for @humLeave.
  ///
  /// In ko, this message translates to:
  /// **'나가기'**
  String get humLeave;

  /// No description provided for @humReviewTitle.
  ///
  /// In ko, this message translates to:
  /// **'허밍이 이렇게 들려요'**
  String get humReviewTitle;

  /// No description provided for @humReviewHint.
  ///
  /// In ko, this message translates to:
  /// **'악기를 바꿔 가며 들어 보고, 마음에 들면 곡에 넣으세요. 넣은 뒤에도 되돌릴 수 있어요.'**
  String get humReviewHint;

  /// instrument: the chip name; in Korean with its particle (피아노로, 오르간으로)
  ///
  /// In ko, this message translates to:
  /// **'{instrument} 듣기'**
  String humReviewPlay(String instrument);

  /// No description provided for @humReviewPlaying.
  ///
  /// In ko, this message translates to:
  /// **'{instrument} 듣는 중'**
  String humReviewPlaying(String instrument);

  /// No description provided for @humReviewPlayTake.
  ///
  /// In ko, this message translates to:
  /// **'내 허밍 원래 소리 듣기'**
  String get humReviewPlayTake;

  /// No description provided for @humReviewKey.
  ///
  /// In ko, this message translates to:
  /// **'키 {key}'**
  String humReviewKey(String key);

  /// No description provided for @humReviewPickInstrument.
  ///
  /// In ko, this message translates to:
  /// **'어떤 악기로 들을까요?'**
  String get humReviewPickInstrument;

  /// No description provided for @humInstPiano.
  ///
  /// In ko, this message translates to:
  /// **'피아노'**
  String get humInstPiano;

  /// No description provided for @humInstAcoustic.
  ///
  /// In ko, this message translates to:
  /// **'어쿠스틱 기타'**
  String get humInstAcoustic;

  /// No description provided for @humInstElectric.
  ///
  /// In ko, this message translates to:
  /// **'일렉 기타'**
  String get humInstElectric;

  /// No description provided for @humInstSynth.
  ///
  /// In ko, this message translates to:
  /// **'신스'**
  String get humInstSynth;

  /// No description provided for @humInstOrgan.
  ///
  /// In ko, this message translates to:
  /// **'오르간'**
  String get humInstOrgan;

  /// No description provided for @humInstStrings.
  ///
  /// In ko, this message translates to:
  /// **'스트링'**
  String get humInstStrings;

  /// No description provided for @humReviewDiscard.
  ///
  /// In ko, this message translates to:
  /// **'넣지 않기'**
  String get humReviewDiscard;

  /// No description provided for @humReviewRetake.
  ///
  /// In ko, this message translates to:
  /// **'다시 녹음'**
  String get humReviewRetake;

  /// No description provided for @humReviewApply.
  ///
  /// In ko, this message translates to:
  /// **'이 멜로디 넣기'**
  String get humReviewApply;

  /// No description provided for @humDiscardTitle.
  ///
  /// In ko, this message translates to:
  /// **'이 녹음을 버릴까요?'**
  String get humDiscardTitle;

  /// No description provided for @humDiscardBody.
  ///
  /// In ko, this message translates to:
  /// **'버리면 곡이 만들어지지 않고 곡 목록으로 돌아가요.'**
  String get humDiscardBody;

  /// No description provided for @humDiscardStay.
  ///
  /// In ko, this message translates to:
  /// **'계속 들어 보기'**
  String get humDiscardStay;

  /// No description provided for @humDiscardLeave.
  ///
  /// In ko, this message translates to:
  /// **'버리고 나가기'**
  String get humDiscardLeave;

  /// No description provided for @humAppliedToast.
  ///
  /// In ko, this message translates to:
  /// **'멜로디를 넣었어요'**
  String get humAppliedToast;

  /// No description provided for @humAppliedUndo.
  ///
  /// In ko, this message translates to:
  /// **'실행 취소'**
  String get humAppliedUndo;

  /// No description provided for @padAdd.
  ///
  /// In ko, this message translates to:
  /// **'패드'**
  String get padAdd;

  /// No description provided for @padSoundTitle.
  ///
  /// In ko, this message translates to:
  /// **'패드 소리 · {key}'**
  String padSoundTitle(String key);

  /// No description provided for @padSoundOpen.
  ///
  /// In ko, this message translates to:
  /// **'패드 소리 바꾸기'**
  String get padSoundOpen;

  /// No description provided for @padSoundBasic.
  ///
  /// In ko, this message translates to:
  /// **'기본 소리'**
  String get padSoundBasic;

  /// No description provided for @padSoundMine.
  ///
  /// In ko, this message translates to:
  /// **'내 소리'**
  String get padSoundMine;

  /// No description provided for @padSoundUsed.
  ///
  /// In ko, this message translates to:
  /// **'다른 패드가 쓰는 소리예요'**
  String get padSoundUsed;

  /// No description provided for @padRemove.
  ///
  /// In ko, this message translates to:
  /// **'이 패드 빼기'**
  String get padRemove;

  /// No description provided for @vocalRec.
  ///
  /// In ko, this message translates to:
  /// **'녹음'**
  String get vocalRec;

  /// No description provided for @vocalRecStop.
  ///
  /// In ko, this message translates to:
  /// **'그만'**
  String get vocalRecStop;

  /// No description provided for @vocalRecAgain.
  ///
  /// In ko, this message translates to:
  /// **'다시 녹음'**
  String get vocalRecAgain;

  /// No description provided for @vocalRecHint.
  ///
  /// In ko, this message translates to:
  /// **'녹음 버튼을 누르면 준비 박자 뒤에 시작해요'**
  String get vocalRecHint;

  /// No description provided for @vocalRecNoBacking.
  ///
  /// In ko, this message translates to:
  /// **'반주와 박자 소리 없이 녹음돼요'**
  String get vocalRecNoBacking;

  /// No description provided for @vocalAskTitle.
  ///
  /// In ko, this message translates to:
  /// **'어떻게 듣고 있나요?'**
  String get vocalAskTitle;

  /// No description provided for @vocalAskBody.
  ///
  /// In ko, this message translates to:
  /// **'스피커로 들으면 반주가 녹음에 같이 들어가요. 그래서 듣는 방법에 맞춰 녹음해요.'**
  String get vocalAskBody;

  /// No description provided for @vocalAskEarphones.
  ///
  /// In ko, this message translates to:
  /// **'이어폰으로 들어요'**
  String get vocalAskEarphones;

  /// No description provided for @vocalAskEarphonesSub.
  ///
  /// In ko, this message translates to:
  /// **'반주와 박자 소리를 들으며 녹음해요.'**
  String get vocalAskEarphonesSub;

  /// No description provided for @vocalAskSpeakers.
  ///
  /// In ko, this message translates to:
  /// **'스피커로 들어요'**
  String get vocalAskSpeakers;

  /// No description provided for @vocalAskSpeakersSub.
  ///
  /// In ko, this message translates to:
  /// **'반주와 박자 소리 없이 녹음해요. 화면의 숫자로 박자를 봐요.'**
  String get vocalAskSpeakersSub;

  /// No description provided for @vocalAskLater.
  ///
  /// In ko, this message translates to:
  /// **'나중에 녹음 화면의 \"이어폰으로 듣는 중\"에서 바꿀 수 있어요.'**
  String get vocalAskLater;

  /// No description provided for @vocalBackingToggle.
  ///
  /// In ko, this message translates to:
  /// **'이어폰으로 듣는 중'**
  String get vocalBackingToggle;

  /// No description provided for @vocalBackingTipOn.
  ///
  /// In ko, this message translates to:
  /// **'켜짐: 반주와 박자 소리를 들으며 녹음해요'**
  String get vocalBackingTipOn;

  /// No description provided for @vocalBackingTipOff.
  ///
  /// In ko, this message translates to:
  /// **'꺼짐: 반주와 박자 소리 없이 녹음해요. 이어폰을 쓰면 켜 주세요'**
  String get vocalBackingTipOff;

  /// No description provided for @vocalRangeSection.
  ///
  /// In ko, this message translates to:
  /// **'이 섹션'**
  String get vocalRangeSection;

  /// No description provided for @vocalRangeSong.
  ///
  /// In ko, this message translates to:
  /// **'곡 전체'**
  String get vocalRangeSong;

  /// No description provided for @vocalRangeSongOff.
  ///
  /// In ko, this message translates to:
  /// **'섹션이 둘 이상일 때 쓸 수 있어요'**
  String get vocalRangeSongOff;

  /// No description provided for @vocalSoundNone.
  ///
  /// In ko, this message translates to:
  /// **'효과 없음'**
  String get vocalSoundNone;

  /// No description provided for @vocalSoundEffects.
  ///
  /// In ko, this message translates to:
  /// **'효과 {n}개'**
  String vocalSoundEffects(int n);

  /// No description provided for @vocalSongBars.
  ///
  /// In ko, this message translates to:
  /// **'{name} {bars}마디'**
  String vocalSongBars(String name, int bars);

  /// No description provided for @vocalViewSound.
  ///
  /// In ko, this message translates to:
  /// **'소리'**
  String get vocalViewSound;

  /// No description provided for @vocalViewRecord.
  ///
  /// In ko, this message translates to:
  /// **'녹음'**
  String get vocalViewRecord;

  /// No description provided for @vocalPresets.
  ///
  /// In ko, this message translates to:
  /// **'프리셋'**
  String get vocalPresets;

  /// No description provided for @vocalPresetsHint.
  ///
  /// In ko, this message translates to:
  /// **'하나를 고르면 효과가 한 번에 바뀌어요'**
  String get vocalPresetsHint;

  /// No description provided for @vocalSoundNextTake.
  ///
  /// In ko, this message translates to:
  /// **'녹음하면 이 소리가 걸려요'**
  String get vocalSoundNextTake;

  /// No description provided for @vocalAutotuneSub.
  ///
  /// In ko, this message translates to:
  /// **'음정을 맞춰 줘요'**
  String get vocalAutotuneSub;

  /// No description provided for @vocalAutotuneOff.
  ///
  /// In ko, this message translates to:
  /// **'끔'**
  String get vocalAutotuneOff;

  /// No description provided for @vocalAutotuneOffSub.
  ///
  /// In ko, this message translates to:
  /// **'음정을 건드리지 않아요'**
  String get vocalAutotuneOffSub;

  /// No description provided for @vocalNeedsInternet.
  ///
  /// In ko, this message translates to:
  /// **'인터넷 연결이 필요해요'**
  String get vocalNeedsInternet;

  /// No description provided for @vocalEffects.
  ///
  /// In ko, this message translates to:
  /// **'효과'**
  String get vocalEffects;

  /// No description provided for @vocalFxAdd.
  ///
  /// In ko, this message translates to:
  /// **'효과 추가'**
  String get vocalFxAdd;

  /// No description provided for @vocalFxUnknown.
  ///
  /// In ko, this message translates to:
  /// **'알 수 없는 효과'**
  String get vocalFxUnknown;

  /// No description provided for @vocalFxAddTaken.
  ///
  /// In ko, this message translates to:
  /// **'흐린 것은 이미 넣은 효과예요.'**
  String get vocalFxAddTaken;

  /// No description provided for @vocalFxRemove.
  ///
  /// In ko, this message translates to:
  /// **'{name} 빼기'**
  String vocalFxRemove(String name);

  /// No description provided for @vocalFxReset.
  ///
  /// In ko, this message translates to:
  /// **'원래 녹음으로'**
  String get vocalFxReset;

  /// No description provided for @vocalFxAmountHint.
  ///
  /// In ko, this message translates to:
  /// **'다음에 추가할 효과에 적용돼요'**
  String get vocalFxAmountHint;

  /// No description provided for @vocalPreview.
  ///
  /// In ko, this message translates to:
  /// **'들어 보기'**
  String get vocalPreview;

  /// No description provided for @vocalPreviewFx.
  ///
  /// In ko, this message translates to:
  /// **'바꾼 소리'**
  String get vocalPreviewFx;

  /// No description provided for @vocalGoRecord.
  ///
  /// In ko, this message translates to:
  /// **'녹음하러 가기'**
  String get vocalGoRecord;

  /// No description provided for @vocalSoundBusy.
  ///
  /// In ko, this message translates to:
  /// **'소리를 바꾸는 중이에요'**
  String get vocalSoundBusy;

  /// No description provided for @vocalSoundFailed.
  ///
  /// In ko, this message translates to:
  /// **'소리를 바꾸지 못했어요'**
  String get vocalSoundFailed;

  /// No description provided for @vocalSoundNotApplied.
  ///
  /// In ko, this message translates to:
  /// **'소리를 걸지 못해서 녹음만 넣었어요'**
  String get vocalSoundNotApplied;

  /// No description provided for @vocalDevice.
  ///
  /// In ko, this message translates to:
  /// **'장치 설정'**
  String get vocalDevice;

  /// No description provided for @vocalDeviceMic.
  ///
  /// In ko, this message translates to:
  /// **'마이크'**
  String get vocalDeviceMic;

  /// No description provided for @vocalDeviceBacking.
  ///
  /// In ko, this message translates to:
  /// **'이어폰으로 듣고 있어요'**
  String get vocalDeviceBacking;

  /// No description provided for @vocalDeviceBackingHint.
  ///
  /// In ko, this message translates to:
  /// **'켜면 녹음할 때 반주와 박자 소리가 나요. 스피커로 들으면 그 소리가 녹음에 섞여요.'**
  String get vocalDeviceBackingHint;

  /// No description provided for @guitarViewSound.
  ///
  /// In ko, this message translates to:
  /// **'소리'**
  String get guitarViewSound;

  /// No description provided for @guitarViewRecord.
  ///
  /// In ko, this message translates to:
  /// **'녹음'**
  String get guitarViewRecord;

  /// No description provided for @guitarConnected.
  ///
  /// In ko, this message translates to:
  /// **'연결한 악기'**
  String get guitarConnected;

  /// No description provided for @guitarNoDevice.
  ///
  /// In ko, this message translates to:
  /// **'악기를 골라 주세요'**
  String get guitarNoDevice;

  /// No description provided for @guitarListen.
  ///
  /// In ko, this message translates to:
  /// **'듣기'**
  String get guitarListen;

  /// No description provided for @guitarListenOn.
  ///
  /// In ko, this message translates to:
  /// **'듣는 중'**
  String get guitarListenOn;

  /// No description provided for @guitarDevice.
  ///
  /// In ko, this message translates to:
  /// **'장치 설정'**
  String get guitarDevice;

  /// No description provided for @guitarPickFirst.
  ///
  /// In ko, this message translates to:
  /// **'연결한 악기를 먼저 골라 주세요.'**
  String get guitarPickFirst;

  /// No description provided for @guitarNothingRecorded.
  ///
  /// In ko, this message translates to:
  /// **'녹음된 소리가 없어요'**
  String get guitarNothingRecorded;

  /// No description provided for @guitarAudioLost.
  ///
  /// In ko, this message translates to:
  /// **'오디오 연결이 끊겨서 녹음을 멈췄어요'**
  String get guitarAudioLost;

  /// No description provided for @guitarOutputSound.
  ///
  /// In ko, this message translates to:
  /// **'나올 소리'**
  String get guitarOutputSound;

  /// No description provided for @guitarOutputAmp.
  ///
  /// In ko, this message translates to:
  /// **'기타 앰프'**
  String get guitarOutputAmp;

  /// No description provided for @guitarOutputAmpSub.
  ///
  /// In ko, this message translates to:
  /// **'페달보드를 거친 소리'**
  String get guitarOutputAmpSub;

  /// No description provided for @guitarOutputHint.
  ///
  /// In ko, this message translates to:
  /// **'치는 동안 이 소리로 들리고, 이 소리로 녹음돼요.'**
  String get guitarOutputHint;

  /// No description provided for @guitarOutputBass.
  ///
  /// In ko, this message translates to:
  /// **'베이스'**
  String get guitarOutputBass;

  /// No description provided for @guitarOutputViolin.
  ///
  /// In ko, this message translates to:
  /// **'바이올린'**
  String get guitarOutputViolin;

  /// No description provided for @guitarOutputCello.
  ///
  /// In ko, this message translates to:
  /// **'첼로'**
  String get guitarOutputCello;

  /// No description provided for @guitarOutputSoon.
  ///
  /// In ko, this message translates to:
  /// **'준비 중'**
  String get guitarOutputSoon;

  /// No description provided for @guitarGoRecord.
  ///
  /// In ko, this message translates to:
  /// **'녹음하러 가기'**
  String get guitarGoRecord;

  /// No description provided for @guitarSoundChip.
  ///
  /// In ko, this message translates to:
  /// **'기타 앰프 · 페달 {n}개'**
  String guitarSoundChip(int n);

  /// No description provided for @guitarSongRangeOff.
  ///
  /// In ko, this message translates to:
  /// **'악기 녹음은 아직 섹션마다 해요'**
  String get guitarSongRangeOff;

  /// No description provided for @saveStateDirty.
  ///
  /// In ko, this message translates to:
  /// **'저장 안 됨'**
  String get saveStateDirty;

  /// No description provided for @saveStateSaved.
  ///
  /// In ko, this message translates to:
  /// **'저장됨 · {time}'**
  String saveStateSaved(String time);

  /// No description provided for @saveStateSavedPlain.
  ///
  /// In ko, this message translates to:
  /// **'저장됨'**
  String get saveStateSavedPlain;

  /// No description provided for @saveStateAuto.
  ///
  /// In ko, this message translates to:
  /// **'자동 저장됨 · {time}'**
  String saveStateAuto(String time);

  /// No description provided for @saveStateFailed.
  ///
  /// In ko, this message translates to:
  /// **'저장하지 못했어요'**
  String get saveStateFailed;

  /// No description provided for @saveStateRetry.
  ///
  /// In ko, this message translates to:
  /// **'다시 저장하기'**
  String get saveStateRetry;

  /// No description provided for @backupMake.
  ///
  /// In ko, this message translates to:
  /// **'백업 파일 만들기'**
  String get backupMake;

  /// No description provided for @backupMakeHint.
  ///
  /// In ko, this message translates to:
  /// **'나중에 다시 열 수 있는 작업 파일'**
  String get backupMakeHint;

  /// No description provided for @backupOpen.
  ///
  /// In ko, this message translates to:
  /// **'백업 파일 열기'**
  String get backupOpen;

  /// No description provided for @cardExportHint.
  ///
  /// In ko, this message translates to:
  /// **'음악 파일로 (오디오 · MIDI · 스템)'**
  String get cardExportHint;

  /// No description provided for @songsSelectTip.
  ///
  /// In ko, this message translates to:
  /// **'여러 곡 고르기'**
  String get songsSelectTip;

  /// No description provided for @songsAccountTip.
  ///
  /// In ko, this message translates to:
  /// **'계정'**
  String get songsAccountTip;

  /// No description provided for @settingsLegal.
  ///
  /// In ko, this message translates to:
  /// **'약관과 정책'**
  String get settingsLegal;

  /// No description provided for @exportScope.
  ///
  /// In ko, this message translates to:
  /// **'범위'**
  String get exportScope;

  /// No description provided for @exportScopeSong.
  ///
  /// In ko, this message translates to:
  /// **'곡 전체'**
  String get exportScopeSong;

  /// No description provided for @exportScopeSection.
  ///
  /// In ko, this message translates to:
  /// **'이 섹션만 ({name})'**
  String exportScopeSection(String name);

  /// No description provided for @exportAudio.
  ///
  /// In ko, this message translates to:
  /// **'오디오'**
  String get exportAudio;

  /// No description provided for @exportAudioDesc.
  ///
  /// In ko, this message translates to:
  /// **'바로 들을 수 있는 음악 파일이에요. 친구에게 보내거나 올릴 때 써요.'**
  String get exportAudioDesc;

  /// No description provided for @exportWavHint.
  ///
  /// In ko, this message translates to:
  /// **'WAV는 소리가 가장 좋고 파일이 커요.'**
  String get exportWavHint;

  /// No description provided for @exportMp3Hint.
  ///
  /// In ko, this message translates to:
  /// **'MP3는 파일이 작아서 보내기 편해요.'**
  String get exportMp3Hint;

  /// No description provided for @exportMidi.
  ///
  /// In ko, this message translates to:
  /// **'MIDI 파일'**
  String get exportMidi;

  /// No description provided for @exportMidiDesc.
  ///
  /// In ko, this message translates to:
  /// **'소리가 아니라 음표 정보만 담긴 파일이에요. 다른 음악 프로그램(DAW)에서 열어 이어서 작업할 때 써요. 녹음한 소리는 들어가지 않아요.'**
  String get exportMidiDesc;

  /// No description provided for @exportStems.
  ///
  /// In ko, this message translates to:
  /// **'스템'**
  String get exportStems;

  /// No description provided for @exportStemsDesc.
  ///
  /// In ko, this message translates to:
  /// **'트랙마다 따로 저장한 오디오 파일 묶음이에요. 다른 프로그램에서 트랙별로 소리를 다듬을 때 써요.'**
  String get exportStemsDesc;

  /// No description provided for @exportGo.
  ///
  /// In ko, this message translates to:
  /// **'내보내기'**
  String get exportGo;

  /// No description provided for @exportRetry.
  ///
  /// In ko, this message translates to:
  /// **'다시 시도'**
  String get exportRetry;

  /// No description provided for @exportCancel.
  ///
  /// In ko, this message translates to:
  /// **'취소'**
  String get exportCancel;

  /// No description provided for @exportMakingAudio.
  ///
  /// In ko, this message translates to:
  /// **'오디오를 만드는 중이에요'**
  String get exportMakingAudio;

  /// No description provided for @exportMakingMp3.
  ///
  /// In ko, this message translates to:
  /// **'MP3로 바꾸는 중이에요'**
  String get exportMakingMp3;

  /// No description provided for @exportMakingMidi.
  ///
  /// In ko, this message translates to:
  /// **'MIDI 파일을 만드는 중이에요'**
  String get exportMakingMidi;

  /// No description provided for @exportMakingStems.
  ///
  /// In ko, this message translates to:
  /// **'스템을 만드는 중이에요'**
  String get exportMakingStems;

  /// No description provided for @exportDone.
  ///
  /// In ko, this message translates to:
  /// **'내보냈어요 · {name}'**
  String exportDone(String name);

  /// No description provided for @exportDoneStems.
  ///
  /// In ko, this message translates to:
  /// **'내보냈어요 · 스템 {count}개'**
  String exportDoneStems(int count);

  /// No description provided for @exportOpenFolder.
  ///
  /// In ko, this message translates to:
  /// **'폴더 열기'**
  String get exportOpenFolder;

  /// No description provided for @exportProOnly.
  ///
  /// In ko, this message translates to:
  /// **'내보내기는 PRO에서 쓸 수 있어요'**
  String get exportProOnly;

  /// No description provided for @exportFailedWrite.
  ///
  /// In ko, this message translates to:
  /// **'그 자리에 저장하지 못했어요. 다른 폴더를 골라 주세요.'**
  String get exportFailedWrite;

  /// No description provided for @exportFailedMp3.
  ///
  /// In ko, this message translates to:
  /// **'이 PC에서는 MP3를 만들 수 없어요. WAV로 내보내 주세요.'**
  String get exportFailedMp3;

  /// No description provided for @exportFailedNothing.
  ///
  /// In ko, this message translates to:
  /// **'내보낼 트랙이 없어요.'**
  String get exportFailedNothing;

  /// No description provided for @exportWavType.
  ///
  /// In ko, this message translates to:
  /// **'WAV 오디오'**
  String get exportWavType;

  /// No description provided for @exportMp3Type.
  ///
  /// In ko, this message translates to:
  /// **'MP3 오디오'**
  String get exportMp3Type;

  /// No description provided for @exportMidiType.
  ///
  /// In ko, this message translates to:
  /// **'MIDI 파일'**
  String get exportMidiType;

  /// No description provided for @backupType.
  ///
  /// In ko, this message translates to:
  /// **'HumTrack 백업 파일'**
  String get backupType;

  /// No description provided for @backupMadeAt.
  ///
  /// In ko, this message translates to:
  /// **'백업 파일을 만들었어요 · {name}'**
  String backupMadeAt(String name);

  /// No description provided for @backupMadeCount.
  ///
  /// In ko, this message translates to:
  /// **'백업 파일 {count}개를 만들었어요'**
  String backupMadeCount(int count);

  /// No description provided for @mySoundEmpty.
  ///
  /// In ko, this message translates to:
  /// **'아직 없어요. 박수나 목소리를 녹음해 보세요.'**
  String get mySoundEmpty;

  /// No description provided for @mySoundRecord.
  ///
  /// In ko, this message translates to:
  /// **'녹음하기'**
  String get mySoundRecord;

  /// No description provided for @mySoundFromFile.
  ///
  /// In ko, this message translates to:
  /// **'파일에서'**
  String get mySoundFromFile;

  /// No description provided for @mySoundExportKit.
  ///
  /// In ko, this message translates to:
  /// **'내 소리 묶음 내보내기 (.sf2)'**
  String get mySoundExportKit;

  /// No description provided for @mySoundSeconds.
  ///
  /// In ko, this message translates to:
  /// **'{seconds}초'**
  String mySoundSeconds(String seconds);

  /// No description provided for @mySoundPlay.
  ///
  /// In ko, this message translates to:
  /// **'들어 보기'**
  String get mySoundPlay;

  /// No description provided for @mySoundOnlyInSong.
  ///
  /// In ko, this message translates to:
  /// **'이 곡에만 있어요'**
  String get mySoundOnlyInSong;

  /// No description provided for @mySoundAdopt.
  ///
  /// In ko, this message translates to:
  /// **'보관함에 넣기'**
  String get mySoundAdopt;

  /// No description provided for @mySoundMissing.
  ///
  /// In ko, this message translates to:
  /// **'소리를 찾을 수 없어요'**
  String get mySoundMissing;

  /// No description provided for @mySoundFull.
  ///
  /// In ko, this message translates to:
  /// **'보관함이 가득 찼어요 ({count}개)'**
  String mySoundFull(int count);

  /// No description provided for @mySoundRecording.
  ///
  /// In ko, this message translates to:
  /// **'녹음 중'**
  String get mySoundRecording;

  /// No description provided for @mySoundStarting.
  ///
  /// In ko, this message translates to:
  /// **'마이크를 준비하고 있어요'**
  String get mySoundStarting;

  /// No description provided for @mySoundRecordHint.
  ///
  /// In ko, this message translates to:
  /// **'패드에 올릴 소리를 내세요. 5초까지 녹음돼요.'**
  String get mySoundRecordHint;

  /// No description provided for @mySoundStop.
  ///
  /// In ko, this message translates to:
  /// **'그만'**
  String get mySoundStop;

  /// No description provided for @mySoundMicDenied.
  ///
  /// In ko, this message translates to:
  /// **'마이크를 쓸 수 없어요. Windows 설정에서 마이크 사용을 허용해 주세요.'**
  String get mySoundMicDenied;

  /// No description provided for @mySoundMicFailed.
  ///
  /// In ko, this message translates to:
  /// **'녹음하지 못했어요. 마이크가 연결되어 있는지 확인해 주세요.'**
  String get mySoundMicFailed;

  /// No description provided for @mySoundReviewTitle.
  ///
  /// In ko, this message translates to:
  /// **'들어 보고, 바꾸고, 패드에 올리기'**
  String get mySoundReviewTitle;

  /// No description provided for @mySoundTrimmed.
  ///
  /// In ko, this message translates to:
  /// **'앞뒤 조용한 부분을 잘랐어요 · {seconds}초'**
  String mySoundTrimmed(String seconds);

  /// No description provided for @mySoundTooQuiet.
  ///
  /// In ko, this message translates to:
  /// **'소리가 너무 작아요. 다시 녹음해 주세요.'**
  String get mySoundTooQuiet;

  /// No description provided for @mySoundName.
  ///
  /// In ko, this message translates to:
  /// **'이름'**
  String get mySoundName;

  /// No description provided for @mySoundDefaultName.
  ///
  /// In ko, this message translates to:
  /// **'내 소리'**
  String get mySoundDefaultName;

  /// No description provided for @mySoundAgain.
  ///
  /// In ko, this message translates to:
  /// **'다시 녹음'**
  String get mySoundAgain;

  /// No description provided for @mySoundKeep.
  ///
  /// In ko, this message translates to:
  /// **'패드에 올리기'**
  String get mySoundKeep;

  /// No description provided for @mySoundSaveFailed.
  ///
  /// In ko, this message translates to:
  /// **'소리를 저장하지 못했어요. 저장 공간을 확인해 주세요.'**
  String get mySoundSaveFailed;

  /// No description provided for @mySoundAgainTitle.
  ///
  /// In ko, this message translates to:
  /// **'소리 다시 바꾸기'**
  String get mySoundAgainTitle;

  /// No description provided for @mySoundLength.
  ///
  /// In ko, this message translates to:
  /// **'길이 · {seconds}초'**
  String mySoundLength(String seconds);

  /// No description provided for @mySoundDragHint.
  ///
  /// In ko, this message translates to:
  /// **'선을 끌어 고칠 수 있어요'**
  String get mySoundDragHint;

  /// No description provided for @mySoundChange.
  ///
  /// In ko, this message translates to:
  /// **'소리 바꾸기'**
  String get mySoundChange;

  /// No description provided for @mySoundReset.
  ///
  /// In ko, this message translates to:
  /// **'처음으로'**
  String get mySoundReset;

  /// No description provided for @mySoundPitch.
  ///
  /// In ko, this message translates to:
  /// **'음높이'**
  String get mySoundPitch;

  /// No description provided for @mySoundSpeed.
  ///
  /// In ko, this message translates to:
  /// **'빠르기'**
  String get mySoundSpeed;

  /// No description provided for @mySoundTone.
  ///
  /// In ko, this message translates to:
  /// **'톤'**
  String get mySoundTone;

  /// No description provided for @mySoundLevel.
  ///
  /// In ko, this message translates to:
  /// **'크기'**
  String get mySoundLevel;

  /// No description provided for @mySoundToneMuffled.
  ///
  /// In ko, this message translates to:
  /// **'먹먹하게'**
  String get mySoundToneMuffled;

  /// No description provided for @mySoundToneNormal.
  ///
  /// In ko, this message translates to:
  /// **'보통'**
  String get mySoundToneNormal;

  /// No description provided for @mySoundToneClear.
  ///
  /// In ko, this message translates to:
  /// **'또렷하게'**
  String get mySoundToneClear;

  /// No description provided for @mySoundReverse.
  ///
  /// In ko, this message translates to:
  /// **'거꾸로'**
  String get mySoundReverse;

  /// No description provided for @mySoundFadeOut.
  ///
  /// In ko, this message translates to:
  /// **'끝을 서서히'**
  String get mySoundFadeOut;

  /// No description provided for @mySoundReverb.
  ///
  /// In ko, this message translates to:
  /// **'울림'**
  String get mySoundReverb;

  /// No description provided for @mySoundReplace.
  ///
  /// In ko, this message translates to:
  /// **'이대로 바꾸기'**
  String get mySoundReplace;

  /// No description provided for @mySoundOtherFile.
  ///
  /// In ko, this message translates to:
  /// **'다른 파일'**
  String get mySoundOtherFile;

  /// No description provided for @mySoundFileCut.
  ///
  /// In ko, this message translates to:
  /// **'파일의 앞 5초만 가져왔어요'**
  String get mySoundFileCut;

  /// No description provided for @mySoundFileBad.
  ///
  /// In ko, this message translates to:
  /// **'이 파일은 읽을 수 없어요. 16비트 WAV나 MP3를 골라 주세요.'**
  String get mySoundFileBad;

  /// No description provided for @mySoundFileType.
  ///
  /// In ko, this message translates to:
  /// **'소리 파일'**
  String get mySoundFileType;

  /// No description provided for @mySoundMore.
  ///
  /// In ko, this message translates to:
  /// **'더 보기'**
  String get mySoundMore;

  /// No description provided for @mySoundEditAgain.
  ///
  /// In ko, this message translates to:
  /// **'다시 바꾸기'**
  String get mySoundEditAgain;

  /// No description provided for @mySoundDelete.
  ///
  /// In ko, this message translates to:
  /// **'지우기'**
  String get mySoundDelete;

  /// No description provided for @mySoundDeleteAsk.
  ///
  /// In ko, this message translates to:
  /// **'\"{name}\"을(를) 보관함에서 지울까요? 이 소리를 쓰는 곡에서는 계속 소리가 나요.'**
  String mySoundDeleteAsk(String name);

  /// No description provided for @mySoundLibrary.
  ///
  /// In ko, this message translates to:
  /// **'내 소리 보관함'**
  String get mySoundLibrary;

  /// No description provided for @mySoundCount.
  ///
  /// In ko, this message translates to:
  /// **'{count}개'**
  String mySoundCount(int count);

  /// No description provided for @mySoundKitName.
  ///
  /// In ko, this message translates to:
  /// **'HumTrack 내 소리'**
  String get mySoundKitName;

  /// No description provided for @mySoundKitType.
  ///
  /// In ko, this message translates to:
  /// **'사운드 폰트'**
  String get mySoundKitType;

  /// No description provided for @mySoundKitFailed.
  ///
  /// In ko, this message translates to:
  /// **'내보내지 못했어요. 저장할 자리를 확인해 주세요.'**
  String get mySoundKitFailed;

  /// No description provided for @payTitlePro.
  ///
  /// In ko, this message translates to:
  /// **'HumTrack PRO'**
  String get payTitlePro;

  /// No description provided for @payBenefitSongs.
  ///
  /// In ko, this message translates to:
  /// **'곡을 마음껏'**
  String get payBenefitSongs;

  /// No description provided for @payBenefitSongsSub.
  ///
  /// In ko, this message translates to:
  /// **'무료는 {n}곡까지'**
  String payBenefitSongsSub(int n);

  /// No description provided for @payBenefitExport.
  ///
  /// In ko, this message translates to:
  /// **'내보내기'**
  String get payBenefitExport;

  /// No description provided for @payBenefitExportSub.
  ///
  /// In ko, this message translates to:
  /// **'오디오(WAV · MP3) · MIDI · 스템'**
  String get payBenefitExportSub;

  /// No description provided for @payBenefitCloud.
  ///
  /// In ko, this message translates to:
  /// **'클라우드 백업'**
  String get payBenefitCloud;

  /// No description provided for @payBenefitCloudSub.
  ///
  /// In ko, this message translates to:
  /// **'곡을 올려 두고 다른 컴퓨터나 폰에서 받아요'**
  String get payBenefitCloudSub;

  /// No description provided for @payHaveSub.
  ///
  /// In ko, this message translates to:
  /// **'폰에서 이미 구독했어요 · 로그인'**
  String get payHaveSub;

  /// No description provided for @payCheckAgain.
  ///
  /// In ko, this message translates to:
  /// **'구독 다시 확인'**
  String get payCheckAgain;

  /// No description provided for @payNoSub.
  ///
  /// In ko, this message translates to:
  /// **'이 계정에는 구독이 없어요.'**
  String get payNoSub;

  /// No description provided for @payCheckFailed.
  ///
  /// In ko, this message translates to:
  /// **'확인하지 못했어요. 인터넷 연결을 확인해 주세요.'**
  String get payCheckFailed;

  /// No description provided for @settingsContactCopied.
  ///
  /// In ko, this message translates to:
  /// **'메일 프로그램을 열지 못해 주소를 복사했어요: {email}'**
  String settingsContactCopied(String email);

  /// No description provided for @settingsContactBody.
  ///
  /// In ko, this message translates to:
  /// **'(여기에 내용을 적어 주세요)\n\n— 아래는 지우지 말아 주세요 —\nHumTrack {version} · {system}'**
  String settingsContactBody(String version, String system);

  /// No description provided for @settingsContactLog.
  ///
  /// In ko, this message translates to:
  /// **'문제가 생겼다면 이 파일을 함께 보내 주세요: {path}'**
  String settingsContactLog(String path);

  /// No description provided for @payPhoneTitle.
  ///
  /// In ko, this message translates to:
  /// **'구독은 폰 앱에서 해요'**
  String get payPhoneTitle;

  /// No description provided for @payPhoneStep1.
  ///
  /// In ko, this message translates to:
  /// **'QR을 찍어 HumTrack 앱을 받아요.'**
  String get payPhoneStep1;

  /// No description provided for @payPhoneStep2.
  ///
  /// In ko, this message translates to:
  /// **'앱에서 PRO를 구독해요.'**
  String get payPhoneStep2;

  /// No description provided for @payPhoneStep3.
  ///
  /// In ko, this message translates to:
  /// **'여기서 같은 계정으로 로그인하면 PC도 PRO가 돼요.'**
  String get payPhoneStep3;

  /// No description provided for @payPhonePrices.
  ///
  /// In ko, this message translates to:
  /// **'연간 {yearly} · 월간 {monthly} · 실제 결제 금액은 앱에서 확인해 주세요.'**
  String payPhonePrices(String yearly, String monthly);

  /// No description provided for @payQrIphone.
  ///
  /// In ko, this message translates to:
  /// **'iPhone · iPad'**
  String get payQrIphone;

  /// No description provided for @payQrAndroid.
  ///
  /// In ko, this message translates to:
  /// **'Android'**
  String get payQrAndroid;

  /// No description provided for @payQrOpenTip.
  ///
  /// In ko, this message translates to:
  /// **'눌러서 스토어 페이지 열기'**
  String get payQrOpenTip;

  /// No description provided for @payQrLabel.
  ///
  /// In ko, this message translates to:
  /// **'{store}용 HumTrack 앱 QR 코드'**
  String payQrLabel(String store);

  /// No description provided for @payNowPro.
  ///
  /// In ko, this message translates to:
  /// **'PRO로 쓰고 있어요.'**
  String get payNowPro;

  /// No description provided for @acctTitleDesktop.
  ///
  /// In ko, this message translates to:
  /// **'계정'**
  String get acctTitleDesktop;

  /// No description provided for @acctSubscribeTitle.
  ///
  /// In ko, this message translates to:
  /// **'구독한 계정으로 로그인'**
  String get acctSubscribeTitle;

  /// No description provided for @acctSubscribeSub.
  ///
  /// In ko, this message translates to:
  /// **'구독은 계정에 붙어요. 로그인해 두면 다른 컴퓨터나 폰에서도 PRO로 쓸 수 있어요.'**
  String get acctSubscribeSub;

  /// No description provided for @acctPlanYearly.
  ///
  /// In ko, this message translates to:
  /// **'PRO · 연간 구독'**
  String get acctPlanYearly;

  /// No description provided for @acctPlanMonthly.
  ///
  /// In ko, this message translates to:
  /// **'PRO · 월간 구독'**
  String get acctPlanMonthly;

  /// No description provided for @acctPlanPro.
  ///
  /// In ko, this message translates to:
  /// **'PRO'**
  String get acctPlanPro;

  /// No description provided for @acctPlanTrial.
  ///
  /// In ko, this message translates to:
  /// **'PRO · 무료 체험 중'**
  String get acctPlanTrial;

  /// No description provided for @acctPlanCancelled.
  ///
  /// In ko, this message translates to:
  /// **'PRO · 해지했어요'**
  String get acctPlanCancelled;

  /// No description provided for @acctPlanFree.
  ///
  /// In ko, this message translates to:
  /// **'무료 · 곡 {n}개까지'**
  String acctPlanFree(int n);

  /// No description provided for @acctNextBilling.
  ///
  /// In ko, this message translates to:
  /// **'다음 결제일 {date}'**
  String acctNextBilling(String date);

  /// No description provided for @acctTrialBilling.
  ///
  /// In ko, this message translates to:
  /// **'{date}에 결제가 시작돼요'**
  String acctTrialBilling(String date);

  /// No description provided for @acctUntil.
  ///
  /// In ko, this message translates to:
  /// **'{date}까지 쓸 수 있어요'**
  String acctUntil(String date);

  /// No description provided for @acctEnded.
  ///
  /// In ko, this message translates to:
  /// **'PRO가 {date}에 끝났어요'**
  String acctEnded(String date);

  /// No description provided for @acctManage.
  ///
  /// In ko, this message translates to:
  /// **'구독 관리'**
  String get acctManage;

  /// No description provided for @acctManageNote.
  ///
  /// In ko, this message translates to:
  /// **'구독한 스토어(App Store · Google Play)에서 관리할 수 있어요.'**
  String get acctManageNote;

  /// No description provided for @acctResubscribe.
  ///
  /// In ko, this message translates to:
  /// **'다시 구독하기'**
  String get acctResubscribe;

  /// No description provided for @acctLearnPro.
  ///
  /// In ko, this message translates to:
  /// **'PRO 알아보기'**
  String get acctLearnPro;

  /// No description provided for @acctChecked.
  ///
  /// In ko, this message translates to:
  /// **'마지막 구독 확인'**
  String get acctChecked;

  /// No description provided for @acctCheckedToday.
  ///
  /// In ko, this message translates to:
  /// **'오늘 {time}'**
  String acctCheckedToday(String time);

  /// No description provided for @acctCheckedNever.
  ///
  /// In ko, this message translates to:
  /// **'아직 확인하지 못했어요'**
  String get acctCheckedNever;

  /// No description provided for @proOfflineLeft.
  ///
  /// In ko, this message translates to:
  /// **'인터넷에 연결되지 않아 구독을 확인하지 못했어요. {days}일 동안은 PRO로 계속 쓸 수 있어요.'**
  String proOfflineLeft(int days);

  /// No description provided for @proOfflineLapsed.
  ///
  /// In ko, this message translates to:
  /// **'7일 동안 구독을 확인하지 못해 무료로 바뀌었어요. 인터넷에 연결하고 다시 확인해 주세요.'**
  String get proOfflineLapsed;

  /// No description provided for @proOfflineRetry.
  ///
  /// In ko, this message translates to:
  /// **'다시 확인'**
  String get proOfflineRetry;

  /// No description provided for @exportFreeOnce.
  ///
  /// In ko, this message translates to:
  /// **'무료로 한 번 내보낼 수 있어요'**
  String get exportFreeOnce;

  /// No description provided for @exportFreeUsed.
  ///
  /// In ko, this message translates to:
  /// **'무료 내보내기를 이미 썼어요'**
  String get exportFreeUsed;

  /// No description provided for @exportFreeSignIn.
  ///
  /// In ko, this message translates to:
  /// **'로그인하면 무료로 한 번 내보낼 수 있어요'**
  String get exportFreeSignIn;

  /// No description provided for @acctFreeExportTitle.
  ///
  /// In ko, this message translates to:
  /// **'로그인하고 무료로 내보내기'**
  String get acctFreeExportTitle;

  /// No description provided for @acctFreeExportSub.
  ///
  /// In ko, this message translates to:
  /// **'무료 내보내기는 계정마다 한 번이에요. 로그인하면 바로 쓸 수 있어요.'**
  String get acctFreeExportSub;

  /// No description provided for @cloudAutoTitle.
  ///
  /// In ko, this message translates to:
  /// **'클라우드 자동 백업'**
  String get cloudAutoTitle;

  /// No description provided for @cloudAutoAllDone.
  ///
  /// In ko, this message translates to:
  /// **'곡 {n}개가 모두 올라가 있어요'**
  String cloudAutoAllDone(int n);

  /// No description provided for @cloudAutoNone.
  ///
  /// In ko, this message translates to:
  /// **'아직 올릴 곡이 없어요'**
  String get cloudAutoNone;

  /// No description provided for @cloudAutoWorking.
  ///
  /// In ko, this message translates to:
  /// **'{n}개 올리는 중'**
  String cloudAutoWorking(int n);

  /// No description provided for @cloudAutoFailedCount.
  ///
  /// In ko, this message translates to:
  /// **'{n}개를 올리지 못했어요'**
  String cloudAutoFailedCount(int n);

  /// No description provided for @cloudAutoElsewhereCount.
  ///
  /// In ko, this message translates to:
  /// **'다른 기기에서 바뀐 곡 {n}개'**
  String cloudAutoElsewhereCount(int n);

  /// No description provided for @cloudAutoOff.
  ///
  /// In ko, this message translates to:
  /// **'꺼져 있어요. 켜면 곡이 저절로 올라가요(녹음과 내 소리도 함께). 곡 메뉴에서 하나씩 올릴 수도 있어요.'**
  String get cloudAutoOff;

  /// No description provided for @cloudAutoOpen.
  ///
  /// In ko, this message translates to:
  /// **'클라우드 곡 보기'**
  String get cloudAutoOpen;

  /// No description provided for @cloudBadgeDone.
  ///
  /// In ko, this message translates to:
  /// **'클라우드에 올라가 있어요'**
  String get cloudBadgeDone;

  /// No description provided for @cloudBadgeUploading.
  ///
  /// In ko, this message translates to:
  /// **'클라우드에 올리는 중'**
  String get cloudBadgeUploading;

  /// No description provided for @cloudBadgeWaiting.
  ///
  /// In ko, this message translates to:
  /// **'곧 클라우드에 올려요'**
  String get cloudBadgeWaiting;

  /// No description provided for @cloudBadgeRetry.
  ///
  /// In ko, this message translates to:
  /// **'눌러서 다시 시도해요'**
  String get cloudBadgeRetry;

  /// No description provided for @cloudElsewhereTitle.
  ///
  /// In ko, this message translates to:
  /// **'다른 기기에서 바뀐 곡이 있어요'**
  String get cloudElsewhereTitle;

  /// No description provided for @cloudElsewhereBody.
  ///
  /// In ko, this message translates to:
  /// **'이 PC의 곡은 그대로 두고, 다른 기기에서 바뀐 곡을 새 곡으로 받아요. 두 곡 모두 클라우드에 남아요.'**
  String get cloudElsewhereBody;

  /// No description provided for @cloudElsewhereGet.
  ///
  /// In ko, this message translates to:
  /// **'따로 받기'**
  String get cloudElsewhereGet;

  /// No description provided for @cloudElsewhereLater.
  ///
  /// In ko, this message translates to:
  /// **'나중에'**
  String get cloudElsewhereLater;

  /// No description provided for @gridLockedNotes.
  ///
  /// In ko, this message translates to:
  /// **'잠긴 노트'**
  String get gridLockedNotes;

  /// No description provided for @gridOctaveDown.
  ///
  /// In ko, this message translates to:
  /// **'옥타브 −'**
  String get gridOctaveDown;

  /// No description provided for @gridOctaveUp.
  ///
  /// In ko, this message translates to:
  /// **'옥타브 +'**
  String get gridOctaveUp;

  /// No description provided for @gridLengthShorter.
  ///
  /// In ko, this message translates to:
  /// **'길이 −'**
  String get gridLengthShorter;

  /// No description provided for @gridLengthLonger.
  ///
  /// In ko, this message translates to:
  /// **'길이 +'**
  String get gridLengthLonger;

  /// No description provided for @gridPalmMute.
  ///
  /// In ko, this message translates to:
  /// **'팜뮤트'**
  String get gridPalmMute;

  /// No description provided for @gridHarmonics.
  ///
  /// In ko, this message translates to:
  /// **'하모닉스'**
  String get gridHarmonics;

  /// No description provided for @gridVelocity.
  ///
  /// In ko, this message translates to:
  /// **'세기'**
  String get gridVelocity;

  /// No description provided for @gridPaste.
  ///
  /// In ko, this message translates to:
  /// **'붙여넣기'**
  String get gridPaste;

  /// No description provided for @gridScaleSnap.
  ///
  /// In ko, this message translates to:
  /// **'스케일 맞춤'**
  String get gridScaleSnap;

  /// No description provided for @gridChordStamp.
  ///
  /// In ko, this message translates to:
  /// **'코드 찍기'**
  String get gridChordStamp;

  /// No description provided for @gridNoNotesToAdd.
  ///
  /// In ko, this message translates to:
  /// **'추가할 음이 없습니다.'**
  String get gridNoNotesToAdd;

  /// No description provided for @gridNoNotesToSplit.
  ///
  /// In ko, this message translates to:
  /// **'자를 노트가 없습니다.'**
  String get gridNoNotesToSplit;

  /// No description provided for @gridNoNotesToGlue.
  ///
  /// In ko, this message translates to:
  /// **'붙일 노트가 없습니다.'**
  String get gridNoNotesToGlue;

  /// No description provided for @gridSplit.
  ///
  /// In ko, this message translates to:
  /// **'자르기'**
  String get gridSplit;

  /// No description provided for @gridAtPlayhead.
  ///
  /// In ko, this message translates to:
  /// **'재생 위치에서'**
  String get gridAtPlayhead;

  /// No description provided for @gridAtMiddle.
  ///
  /// In ko, this message translates to:
  /// **'가운데에서'**
  String get gridAtMiddle;

  /// No description provided for @gridChop.
  ///
  /// In ko, this message translates to:
  /// **'나누기'**
  String get gridChop;

  /// No description provided for @gridNoChordsToArpeggiate.
  ///
  /// In ko, this message translates to:
  /// **'펼칠 코드가 없습니다.'**
  String get gridNoChordsToArpeggiate;

  /// No description provided for @gridNoChordsToConvert.
  ///
  /// In ko, this message translates to:
  /// **'변환할 화음이 없습니다.'**
  String get gridNoChordsToConvert;

  /// No description provided for @gridStringsAssigned.
  ///
  /// In ko, this message translates to:
  /// **'줄을 배정했습니다.'**
  String get gridStringsAssigned;

  /// No description provided for @gridNothingToRing.
  ///
  /// In ko, this message translates to:
  /// **'울릴 노트가 없습니다. 먼저 줄을 배정하세요.'**
  String get gridNothingToRing;

  /// No description provided for @gridNoRoomToDuplicate.
  ///
  /// In ko, this message translates to:
  /// **'이 구간에는 복제할 공간이 부족합니다.'**
  String get gridNoRoomToDuplicate;

  /// No description provided for @gridNoRoomToPaste.
  ///
  /// In ko, this message translates to:
  /// **'붙여넣을 공간이 부족합니다. 더 앞쪽의 빈 곳을 눌러주세요.'**
  String get gridNoRoomToPaste;

  /// No description provided for @gridEnlargeEditor.
  ///
  /// In ko, this message translates to:
  /// **'편집 확대'**
  String get gridEnlargeEditor;

  /// No description provided for @gridGuitarTool.
  ///
  /// In ko, this message translates to:
  /// **'기타 연주'**
  String get gridGuitarTool;

  /// No description provided for @gridDrawTool.
  ///
  /// In ko, this message translates to:
  /// **'입력'**
  String get gridDrawTool;

  /// No description provided for @gridSelectTool.
  ///
  /// In ko, this message translates to:
  /// **'선택 편집'**
  String get gridSelectTool;

  /// No description provided for @gridEraserTool.
  ///
  /// In ko, this message translates to:
  /// **'지우개'**
  String get gridEraserTool;

  /// No description provided for @gridMultiSelect.
  ///
  /// In ko, this message translates to:
  /// **'여러 개'**
  String get gridMultiSelect;

  /// No description provided for @gridSelectHint.
  ///
  /// In ko, this message translates to:
  /// **'노트 클릭 · 빈 곳을 끌어 범위 선택'**
  String get gridSelectHint;

  /// No description provided for @gridVelocityLane.
  ///
  /// In ko, this message translates to:
  /// **'강약 막대'**
  String get gridVelocityLane;

  /// No description provided for @gridToolsOneRow.
  ///
  /// In ko, this message translates to:
  /// **'도구 한 줄로 ▴'**
  String get gridToolsOneRow;

  /// No description provided for @gridToolsTwoRows.
  ///
  /// In ko, this message translates to:
  /// **'도구 두 줄로 ▾'**
  String get gridToolsTwoRows;

  /// No description provided for @gridGridSnap.
  ///
  /// In ko, this message translates to:
  /// **'격자 맞춤'**
  String get gridGridSnap;

  /// No description provided for @gridFreeMove.
  ///
  /// In ko, this message translates to:
  /// **'자유 이동'**
  String get gridFreeMove;

  /// No description provided for @gridDefaultValue.
  ///
  /// In ko, this message translates to:
  /// **'기본'**
  String get gridDefaultValue;

  /// No description provided for @gridQuantize.
  ///
  /// In ko, this message translates to:
  /// **'퀀타이즈'**
  String get gridQuantize;

  /// No description provided for @gridGuitarStroke.
  ///
  /// In ko, this message translates to:
  /// **'기타 스트로크'**
  String get gridGuitarStroke;

  /// No description provided for @gridLegato.
  ///
  /// In ko, this message translates to:
  /// **'이어 붙이기'**
  String get gridLegato;

  /// No description provided for @gridChance.
  ///
  /// In ko, this message translates to:
  /// **'확률'**
  String get gridChance;

  /// No description provided for @gridUnlockNotes.
  ///
  /// In ko, this message translates to:
  /// **'잠금 해제'**
  String get gridUnlockNotes;

  /// A chord kind in the chord tool: the chord follows the song key (three notes).
  ///
  /// In ko, this message translates to:
  /// **'다이어토닉'**
  String get chordTypeDiatonic;

  /// A chord kind: follows the song key, four notes (a seventh chord).
  ///
  /// In ko, this message translates to:
  /// **'다이어토닉 7'**
  String get chordTypeDiatonic7;

  /// A chord kind: the power chord. In English only its symbol "5" is shown.
  ///
  /// In ko, this message translates to:
  /// **'파워(5)'**
  String get chordTypePower;

  /// A chord kind: major triad (short, it sits on a chip).
  ///
  /// In ko, this message translates to:
  /// **'메이저'**
  String get chordTypeMajor;

  /// A chord kind: minor triad (short, it sits on a chip).
  ///
  /// In ko, this message translates to:
  /// **'마이너'**
  String get chordTypeMinor;

  /// Arpeggio shape: the chord notes from low to high.
  ///
  /// In ko, this message translates to:
  /// **'위로'**
  String get arpStyleUp;

  /// Arpeggio shape: from high to low.
  ///
  /// In ko, this message translates to:
  /// **'아래로'**
  String get arpStyleDown;

  /// Arpeggio shape: up, then down.
  ///
  /// In ko, this message translates to:
  /// **'위아래'**
  String get arpStyleUpDown;

  /// Arpeggio shape: down, then up.
  ///
  /// In ko, this message translates to:
  /// **'아래위'**
  String get arpStyleDownUp;

  /// Arpeggio shape: the chord notes in random order.
  ///
  /// In ko, this message translates to:
  /// **'무작위'**
  String get arpStyleRandom;

  /// No description provided for @vocalFxGate.
  ///
  /// In ko, this message translates to:
  /// **'노이즈 게이트'**
  String get vocalFxGate;

  /// No description provided for @vocalFxDeess.
  ///
  /// In ko, this message translates to:
  /// **'치찰음 완화'**
  String get vocalFxDeess;

  /// No description provided for @vocalFxTone.
  ///
  /// In ko, this message translates to:
  /// **'톤 보정'**
  String get vocalFxTone;

  /// No description provided for @vocalFxCompressor.
  ///
  /// In ko, this message translates to:
  /// **'컴프레서'**
  String get vocalFxCompressor;

  /// No description provided for @vocalFxSaturation.
  ///
  /// In ko, this message translates to:
  /// **'따뜻한 질감'**
  String get vocalFxSaturation;

  /// A vocal effect (the audio effect, not a song part).
  ///
  /// In ko, this message translates to:
  /// **'코러스'**
  String get vocalFxChorus;

  /// No description provided for @vocalFxDoubler.
  ///
  /// In ko, this message translates to:
  /// **'더블링'**
  String get vocalFxDoubler;

  /// No description provided for @vocalFxFlanger.
  ///
  /// In ko, this message translates to:
  /// **'플랜저'**
  String get vocalFxFlanger;

  /// No description provided for @vocalFxTelephone.
  ///
  /// In ko, this message translates to:
  /// **'전화기'**
  String get vocalFxTelephone;

  /// No description provided for @vocalFxLofi.
  ///
  /// In ko, this message translates to:
  /// **'로파이'**
  String get vocalFxLofi;

  /// No description provided for @vocalFxTremolo.
  ///
  /// In ko, this message translates to:
  /// **'트레몰로'**
  String get vocalFxTremolo;

  /// No description provided for @vocalFxRobot.
  ///
  /// In ko, this message translates to:
  /// **'로봇톤'**
  String get vocalFxRobot;

  /// No description provided for @vocalPresetClean.
  ///
  /// In ko, this message translates to:
  /// **'깔끔한 보컬'**
  String get vocalPresetClean;

  /// No description provided for @vocalPresetWarm.
  ///
  /// In ko, this message translates to:
  /// **'따뜻한 보컬'**
  String get vocalPresetWarm;

  /// No description provided for @vocalPresetDouble.
  ///
  /// In ko, this message translates to:
  /// **'두꺼운 더블링'**
  String get vocalPresetDouble;

  /// No description provided for @vocalPresetChoral.
  ///
  /// In ko, this message translates to:
  /// **'풍성한 코러스'**
  String get vocalPresetChoral;

  /// No description provided for @vocalPresetPhone.
  ///
  /// In ko, this message translates to:
  /// **'전화 속 목소리'**
  String get vocalPresetPhone;

  /// No description provided for @vocalPresetCassette.
  ///
  /// In ko, this message translates to:
  /// **'낡은 테이프'**
  String get vocalPresetCassette;

  /// No description provided for @vocalPresetRobot.
  ///
  /// In ko, this message translates to:
  /// **'로봇 보컬'**
  String get vocalPresetRobot;

  /// No description provided for @vocalPresetUnderwater.
  ///
  /// In ko, this message translates to:
  /// **'물속 목소리'**
  String get vocalPresetUnderwater;

  /// Why a guitar note was not extended to the next strum (a short reason in a list).
  ///
  /// In ko, this message translates to:
  /// **'화음 변경'**
  String get sustainReasonChordChange;

  /// No description provided for @sustainReasonRest.
  ///
  /// In ko, this message translates to:
  /// **'쉼/끊김'**
  String get sustainReasonRest;

  /// No description provided for @sustainReasonNoStroke.
  ///
  /// In ko, this message translates to:
  /// **'스트로크 미적용'**
  String get sustainReasonNoStroke;

  /// No description provided for @sustainReasonArticulation.
  ///
  /// In ko, this message translates to:
  /// **'연주법'**
  String get sustainReasonArticulation;

  /// No description provided for @sustainReasonLockedMuted.
  ///
  /// In ko, this message translates to:
  /// **'잠김/음소거'**
  String get sustainReasonLockedMuted;

  /// No description provided for @sustainReasonNoString.
  ///
  /// In ko, this message translates to:
  /// **'줄 배정 불가'**
  String get sustainReasonNoString;

  /// No description provided for @sustainReasonConflict.
  ///
  /// In ko, this message translates to:
  /// **'충돌'**
  String get sustainReasonConflict;

  /// No description provided for @sustainReasonAlreadyConnected.
  ///
  /// In ko, this message translates to:
  /// **'이미 연결됨'**
  String get sustainReasonAlreadyConnected;

  /// No description provided for @sustainReasonSectionEnd.
  ///
  /// In ko, this message translates to:
  /// **'섹션 끝'**
  String get sustainReasonSectionEnd;

  /// No description provided for @sustainReasonPartialSelection.
  ///
  /// In ko, this message translates to:
  /// **'부분 선택'**
  String get sustainReasonPartialSelection;

  /// No description provided for @sustainReasonSelectionBoundary.
  ///
  /// In ko, this message translates to:
  /// **'선택 경계'**
  String get sustainReasonSelectionBoundary;

  /// Result of "extend to the next strum": how many notes were extended and how many stayed.
  ///
  /// In ko, this message translates to:
  /// **'연장 {extended} · 그대로 {kept}'**
  String sustainSummaryHead(int extended, int kept);

  /// The result line followed by the list of reasons.
  ///
  /// In ko, this message translates to:
  /// **'{head} ({reasons})'**
  String sustainSummaryWithReasons(String head, String reasons);

  /// One reason and how many notes it applies to, e.g. "section end 6".
  ///
  /// In ko, this message translates to:
  /// **'{reason} {count}'**
  String sustainReasonCount(String reason, int count);

  /// How many notes are selected (a short status next to the tools).
  ///
  /// In ko, this message translates to:
  /// **'{count}개 선택'**
  String gridSelectedCount(int count);

  /// After moving guitar notes: notes whose playing technique (palm mute, harmonics) no longer fits their new pitch lost it.
  ///
  /// In ko, this message translates to:
  /// **'음높이가 연주법 지원 범위를 벗어나 일반으로 바뀐 노트 {count}개'**
  String gridTechniqueCleared(int count);

  /// No description provided for @gridStackedNotes.
  ///
  /// In ko, this message translates to:
  /// **'같은 음·같은 시작 노트 {count}개가 겹쳤습니다 (합치지 않음).'**
  String gridStackedNotes(int count);

  /// Split a note into this many equal parts.
  ///
  /// In ko, this message translates to:
  /// **'{parts}등분'**
  String gridSplitParts(int parts);

  /// Result of setting a guitar technique on the selected notes: three counts.
  ///
  /// In ko, this message translates to:
  /// **'적용 {applied}, 지원 범위 밖 {outOfRange}, 채널 부족 {noChannel}'**
  String gridArticulationResult(int applied, int outOfRange, int noChannel);

  /// A place on the guitar neck.
  ///
  /// In ko, this message translates to:
  /// **'{string}번 줄 {fret}프렛'**
  String gridHarmonicSpot(int string, int fret);

  /// No description provided for @gridHarmonicNotNatural.
  ///
  /// In ko, this message translates to:
  /// **'자연 하모닉스 위치 아님/미확인 (음색 근사는 가능)'**
  String get gridHarmonicNotNatural;

  /// {list}: up to three neck positions, each written with gridHarmonicSpot.
  ///
  /// In ko, this message translates to:
  /// **'자연 하모닉스 위치: {list} (정보만 표시)'**
  String gridHarmonicSpots(String list);

  /// No description provided for @gridStringsUnassigned.
  ///
  /// In ko, this message translates to:
  /// **'줄을 배정하지 못한 노트 {count}개 (옮기지 않고 표시했습니다).'**
  String gridStringsUnassigned(int count);

  /// {summary}: the result line (sustainSummaryHead, possibly with reasons).
  ///
  /// In ko, this message translates to:
  /// **'이어 줄 음이 없습니다. 스트로크를 적용한 같은 화음을 같은 줄에서 다시 칠 때만 이어집니다. {summary}'**
  String gridSustainNothing(String summary);

  /// No description provided for @gridStringRefused.
  ///
  /// In ko, this message translates to:
  /// **'{string}번 줄에 놓을 수 없는 노트 {count}개는 바꾸지 않았습니다 (그 줄에서 낼 수 없는 음이거나 같은 화음의 다른 노트가 쓰는 줄).'**
  String gridStringRefused(int string, int count);

  /// A label and its value (how hard the note is played, 1-127, or "Mixed").
  ///
  /// In ko, this message translates to:
  /// **'강약 {value}'**
  String gridVelocityValue(String value);

  /// Button: snap notes to the grid; {value} is the grid size, e.g. 1/16 (not translated).
  ///
  /// In ko, this message translates to:
  /// **'퀀타이즈 {value}'**
  String gridQuantizeValue(String value);

  /// Button with a count: guitar notes that have no string yet.
  ///
  /// In ko, this message translates to:
  /// **'줄 없음 {count}'**
  String gridNoString(int count);

  /// A label and its value: how likely the note plays.
  ///
  /// In ko, this message translates to:
  /// **'확률 {percent}%'**
  String gridChanceValue(int percent);

  /// A label and its value: random change of velocity; {value} is a signed number.
  ///
  /// In ko, this message translates to:
  /// **'세기 변화 {value}'**
  String gridVariationValue(String value);

  /// No description provided for @strokeScopeSelected.
  ///
  /// In ko, this message translates to:
  /// **'선택한 노트 {count}개에 적용'**
  String strokeScopeSelected(int count);

  /// No description provided for @strokeScopeTrack.
  ///
  /// In ko, this message translates to:
  /// **'선택 없음 = 트랙 전체에 적용'**
  String get strokeScopeTrack;

  /// No description provided for @strokeSpreadDown.
  ///
  /// In ko, this message translates to:
  /// **'↓ 간격'**
  String get strokeSpreadDown;

  /// No description provided for @strokeSpreadUp.
  ///
  /// In ko, this message translates to:
  /// **'↑ 간격'**
  String get strokeSpreadUp;

  /// No description provided for @strokeFalloff.
  ///
  /// In ko, this message translates to:
  /// **'줄별 감쇠'**
  String get strokeFalloff;

  /// No description provided for @strokeAccentDown.
  ///
  /// In ko, this message translates to:
  /// **'↓ 세기'**
  String get strokeAccentDown;

  /// No description provided for @strokeAccentUp.
  ///
  /// In ko, this message translates to:
  /// **'↑ 세기'**
  String get strokeAccentUp;

  /// No description provided for @strokeAccentDownDesktop.
  ///
  /// In ko, this message translates to:
  /// **'↓ 강약'**
  String get strokeAccentDownDesktop;

  /// No description provided for @strokeAccentUpDesktop.
  ///
  /// In ko, this message translates to:
  /// **'↑ 강약'**
  String get strokeAccentUpDesktop;

  /// No description provided for @strokeSpreadNote.
  ///
  /// In ko, this message translates to:
  /// **'간격은 현재 BPM에서 박자 단위로 저장됩니다. BPM을 바꾼 뒤 다시 적용하면 다시 계산됩니다.'**
  String get strokeSpreadNote;

  /// No description provided for @strokeBackToNormal.
  ///
  /// In ko, this message translates to:
  /// **'일반으로 되돌리기'**
  String get strokeBackToNormal;

  /// No description provided for @strokeApplyDown.
  ///
  /// In ko, this message translates to:
  /// **'↓ 적용'**
  String get strokeApplyDown;

  /// No description provided for @strokeApplyUp.
  ///
  /// In ko, this message translates to:
  /// **'↑ 적용'**
  String get strokeApplyUp;

  /// No description provided for @strokeTechnique.
  ///
  /// In ko, this message translates to:
  /// **'연주법'**
  String get strokeTechnique;

  /// No description provided for @strokeTechniqueNormal.
  ///
  /// In ko, this message translates to:
  /// **'일반'**
  String get strokeTechniqueNormal;

  /// No description provided for @strokeTechniqueShort.
  ///
  /// In ko, this message translates to:
  /// **'짧게'**
  String get strokeTechniqueShort;

  /// No description provided for @strokeTechniquePalmTone.
  ///
  /// In ko, this message translates to:
  /// **'팜뮤트 근사'**
  String get strokeTechniquePalmTone;

  /// No description provided for @strokeTechniqueHarmonicTone.
  ///
  /// In ko, this message translates to:
  /// **'하모닉스 근사'**
  String get strokeTechniqueHarmonicTone;

  /// Three lines explaining the three guitar playing techniques; the numbers are milliseconds and MIDI note numbers.
  ///
  /// In ko, this message translates to:
  /// **'짧게: 같은 기타 소리를 {ms} ms로 짧게 (팜뮤트 아님).\n팜뮤트 근사: GM 뮤트 기타 음색(일렉) — 실제 나일론 팜뮤트 녹음 아님. 음역 MIDI {palmLo}–{palmHi}.\n하모닉스 근사: GM 하모닉스 음색. 소리 나는 음 MIDI {harmonicLo}–{harmonicHi}만 지원 (범위 밖은 바꾸지 않음).'**
  String strokeTechniqueNote(
    int ms,
    int palmLo,
    int palmHi,
    int harmonicLo,
    int harmonicHi,
  );

  /// No description provided for @strokeStringsTitle.
  ///
  /// In ko, this message translates to:
  /// **'기타 줄 (표준 튜닝, 1번 = 높은 E)'**
  String get strokeStringsTitle;

  /// No description provided for @strokeKeepStringsRinging.
  ///
  /// In ko, this message translates to:
  /// **'줄별 울림 유지'**
  String get strokeKeepStringsRinging;

  /// No description provided for @strokeUndoRinging.
  ///
  /// In ko, this message translates to:
  /// **'울림 되돌리기'**
  String get strokeUndoRinging;

  /// No description provided for @strokeHideStringNumbers.
  ///
  /// In ko, this message translates to:
  /// **'줄 번호 숨기기'**
  String get strokeHideStringNumbers;

  /// No description provided for @strokeShowStringNumbers.
  ///
  /// In ko, this message translates to:
  /// **'줄 번호 보기'**
  String get strokeShowStringNumbers;

  /// No description provided for @strokeKeepRingingNote.
  ///
  /// In ko, this message translates to:
  /// **'줄별 울림 유지: 같은 화음을 다시 칠 때까지 각 줄을 자연스럽게 이어 줍니다. 화음이 바뀌거나 쉼이 있으면 그대로 둡니다.'**
  String get strokeKeepRingingNote;

  /// No description provided for @strokeSetString.
  ///
  /// In ko, this message translates to:
  /// **'줄 직접 지정'**
  String get strokeSetString;

  /// No description provided for @strokeStringAuto.
  ///
  /// In ko, this message translates to:
  /// **'자동'**
  String get strokeStringAuto;

  /// No description provided for @strokeStringRulesNote.
  ///
  /// In ko, this message translates to:
  /// **'같은 줄을 다시 치면 앞 음이 끊기고, 다른 줄은 계속 울립니다. 같은 음 높이를 두 줄에서 겹쳐 치면(유니즌) 한 MIDI 채널에서 함께 울릴 수 없어 앞 음이 뒤 음의 시작에서 끝납니다. 놓을 수 없는 음은 옮기지 않고 표시만 합니다.'**
  String get strokeStringRulesNote;

  /// No description provided for @strokeGrooveNote.
  ///
  /// In ko, this message translates to:
  /// **'이 트랙에는 그루브가 있습니다. 울림과 줄 끊김은 노트 데이터로 계산되고 그루브는 재생·내보내기 때 시작점을 옮기므로, 끊기는 지점이 그루브 이동량만큼 어긋날 수 있습니다.'**
  String get strokeGrooveNote;

  /// {techniques}: "Palm mute", "Harmonics" or both joined with strokeTechniqueJoin. English does not name them.
  ///
  /// In ko, this message translates to:
  /// **'음색 근사 불가 (채널 부족): 이 트랙의 {techniques} 노트는 일반 음으로 재생됩니다.'**
  String strokeToneUnavailable(String techniques);

  /// Joins two technique names.
  ///
  /// In ko, this message translates to:
  /// **'{first}·{second}'**
  String strokeTechniqueJoin(String first, String second);

  /// Button: apply the strum pattern; {pattern} is arrows such as ↓↑ (not translated).
  ///
  /// In ko, this message translates to:
  /// **'패턴 적용 {pattern}'**
  String strokeApplyPatternNamed(String pattern);

  /// No description provided for @guitarBoardCouldNotSaveTryAgain.
  ///
  /// In ko, this message translates to:
  /// **'저장에 실패했습니다. 다시 시도하세요.'**
  String get guitarBoardCouldNotSaveTryAgain;

  /// No description provided for @guitarBoardOutputDevice.
  ///
  /// In ko, this message translates to:
  /// **'출력 장치'**
  String get guitarBoardOutputDevice;

  /// No description provided for @guitarBoardGuitarInput.
  ///
  /// In ko, this message translates to:
  /// **'기타 입력'**
  String get guitarBoardGuitarInput;

  /// No description provided for @guitarBoardNoDevices.
  ///
  /// In ko, this message translates to:
  /// **'장치 없음'**
  String get guitarBoardNoDevices;

  /// No description provided for @guitarBoardSelectDevice.
  ///
  /// In ko, this message translates to:
  /// **'장치 선택'**
  String get guitarBoardSelectDevice;

  /// No description provided for @guitarBoardBackToPedalboard.
  ///
  /// In ko, this message translates to:
  /// **'페달보드로 돌아가기'**
  String get guitarBoardBackToPedalboard;

  /// No description provided for @guitarBoardRefreshDevices.
  ///
  /// In ko, this message translates to:
  /// **'장치 새로고침'**
  String get guitarBoardRefreshDevices;

  /// No description provided for @guitarBoardCheckInput.
  ///
  /// In ko, this message translates to:
  /// **'입력 확인'**
  String get guitarBoardCheckInput;

  /// No description provided for @guitarBoardListenOnSelectedOutput.
  ///
  /// In ko, this message translates to:
  /// **'선택한 출력으로 듣기'**
  String get guitarBoardListenOnSelectedOutput;

  /// No description provided for @guitarBoardStopAudio.
  ///
  /// In ko, this message translates to:
  /// **'입출력 정지'**
  String get guitarBoardStopAudio;

  /// No description provided for @guitarBoardGuitarInputLevel.
  ///
  /// In ko, this message translates to:
  /// **'기타 입력 레벨'**
  String get guitarBoardGuitarInputLevel;

  /// No description provided for @guitarBoardAppOutputLevel.
  ///
  /// In ko, this message translates to:
  /// **'앱 출력 레벨'**
  String get guitarBoardAppOutputLevel;

  /// No description provided for @guitarBoardAudioStoppedCheckYourDevicesBefore.
  ///
  /// In ko, this message translates to:
  /// **'오디오 연결이 중단됐습니다. 다시 들으려면 장치를 확인하세요.'**
  String get guitarBoardAudioStoppedCheckYourDevicesBefore;

  /// Button while recording; {seconds} is the elapsed time.
  ///
  /// In ko, this message translates to:
  /// **'녹음 마치기  {seconds}s'**
  String guitarBoardFinishRecording(String seconds);

  /// No description provided for @guitarBoardRecordThisSection.
  ///
  /// In ko, this message translates to:
  /// **'이 구간 녹음'**
  String get guitarBoardRecordThisSection;

  /// No description provided for @guitarBoardSaveTake.
  ///
  /// In ko, this message translates to:
  /// **'곡에 저장  {seconds}s'**
  String guitarBoardSaveTake(String seconds);

  /// No description provided for @guitarBoardDiscardTake.
  ///
  /// In ko, this message translates to:
  /// **'테이크 버리기'**
  String get guitarBoardDiscardTake;

  /// No description provided for @guitarBoardMonitorGain.
  ///
  /// In ko, this message translates to:
  /// **'출력 음량'**
  String get guitarBoardMonitorGain;

  /// No description provided for @guitarPedalOverdrive.
  ///
  /// In ko, this message translates to:
  /// **'오버드라이브'**
  String get guitarPedalOverdrive;

  /// No description provided for @guitarPedalDistortion.
  ///
  /// In ko, this message translates to:
  /// **'디스토션'**
  String get guitarPedalDistortion;

  /// No description provided for @guitarPedalAmp.
  ///
  /// In ko, this message translates to:
  /// **'앰프'**
  String get guitarPedalAmp;

  /// No description provided for @guitarDetailEchoMix.
  ///
  /// In ko, this message translates to:
  /// **'반복음 비율'**
  String get guitarDetailEchoMix;

  /// No description provided for @guitarDetailDrive.
  ///
  /// In ko, this message translates to:
  /// **'강도'**
  String get guitarDetailDrive;

  /// No description provided for @guitarDetailLevel.
  ///
  /// In ko, this message translates to:
  /// **'페달 음량'**
  String get guitarDetailLevel;

  /// No description provided for @guitarDetailDelayTime.
  ///
  /// In ko, this message translates to:
  /// **'반복 간격'**
  String get guitarDetailDelayTime;

  /// No description provided for @guitarDetailFeedback.
  ///
  /// In ko, this message translates to:
  /// **'피드백'**
  String get guitarDetailFeedback;

  /// No description provided for @guitarDetailThreshold.
  ///
  /// In ko, this message translates to:
  /// **'문턱값'**
  String get guitarDetailThreshold;

  /// No description provided for @guitarDetailRelease.
  ///
  /// In ko, this message translates to:
  /// **'닫히는 시간'**
  String get guitarDetailRelease;

  /// No description provided for @guitarDetailGain.
  ///
  /// In ko, this message translates to:
  /// **'게인'**
  String get guitarDetailGain;

  /// No description provided for @guitarDetailBass.
  ///
  /// In ko, this message translates to:
  /// **'저음'**
  String get guitarDetailBass;

  /// No description provided for @guitarDetailMiddle.
  ///
  /// In ko, this message translates to:
  /// **'중음'**
  String get guitarDetailMiddle;

  /// No description provided for @guitarDetailTreble.
  ///
  /// In ko, this message translates to:
  /// **'고음'**
  String get guitarDetailTreble;

  /// No description provided for @guitarDetailMaster.
  ///
  /// In ko, this message translates to:
  /// **'마스터'**
  String get guitarDetailMaster;

  /// No description provided for @guitarDetailHold.
  ///
  /// In ko, this message translates to:
  /// **'유지 시간'**
  String get guitarDetailHold;

  /// No description provided for @guitarDetailRate.
  ///
  /// In ko, this message translates to:
  /// **'흔들림 속도'**
  String get guitarDetailRate;

  /// No description provided for @guitarDetailDepth.
  ///
  /// In ko, this message translates to:
  /// **'흔들림 깊이'**
  String get guitarDetailDepth;

  /// No description provided for @guitarDetailMix.
  ///
  /// In ko, this message translates to:
  /// **'효과음 비율'**
  String get guitarDetailMix;

  /// No description provided for @guitarDetailDecay.
  ///
  /// In ko, this message translates to:
  /// **'잔향 길이'**
  String get guitarDetailDecay;

  /// No description provided for @guitarDetailDamping.
  ///
  /// In ko, this message translates to:
  /// **'고음 감쇠'**
  String get guitarDetailDamping;

  /// No description provided for @guitarBoardPedalLibrary.
  ///
  /// In ko, this message translates to:
  /// **'페달 보관함'**
  String get guitarBoardPedalLibrary;

  /// No description provided for @guitarBoardOn.
  ///
  /// In ko, this message translates to:
  /// **'켜짐'**
  String get guitarBoardOn;

  /// No description provided for @guitarBoardOff.
  ///
  /// In ko, this message translates to:
  /// **'꺼짐'**
  String get guitarBoardOff;

  /// No description provided for @guitarBoardAmpControls.
  ///
  /// In ko, this message translates to:
  /// **'앰프 조절'**
  String get guitarBoardAmpControls;

  /// No description provided for @guitarBoardAmpPower.
  ///
  /// In ko, this message translates to:
  /// **'앰프 전원'**
  String get guitarBoardAmpPower;

  /// No description provided for @guitarBoardAddAPedalFromTheLibrary.
  ///
  /// In ko, this message translates to:
  /// **'보관함에서 페달을 추가하세요.'**
  String get guitarBoardAddAPedalFromTheLibrary;

  /// No description provided for @guitarBoardGuitarPedalboard.
  ///
  /// In ko, this message translates to:
  /// **'기타 페달보드'**
  String get guitarBoardGuitarPedalboard;

  /// No description provided for @guitarBoardLibrary.
  ///
  /// In ko, this message translates to:
  /// **'보관함'**
  String get guitarBoardLibrary;

  /// No description provided for @guitarBoardAudioStoppedCheckDevicesInInstrument.
  ///
  /// In ko, this message translates to:
  /// **'오디오 연결이 중단됐습니다. 악기에서 장치를 확인하세요.'**
  String get guitarBoardAudioStoppedCheckDevicesInInstrument;

  /// Tooltip of a pedal's switch; {pedal} is the pedal name.
  ///
  /// In ko, this message translates to:
  /// **'{pedal} · 끄기'**
  String guitarPedalTurnOff(String pedal);

  /// No description provided for @guitarPedalTurnOn.
  ///
  /// In ko, this message translates to:
  /// **'{pedal} · 켜기'**
  String guitarPedalTurnOn(String pedal);

  /// Screen-reader label of a pedal's knobs.
  ///
  /// In ko, this message translates to:
  /// **'{pedal} 조절'**
  String guitarPedalControls(String pedal);

  /// No description provided for @guitarPedalRemove.
  ///
  /// In ko, this message translates to:
  /// **'{pedal} · 보드에서 빼기'**
  String guitarPedalRemove(String pedal);

  /// No description provided for @guitarPedalAdd.
  ///
  /// In ko, this message translates to:
  /// **'{pedal} · 보드에 추가'**
  String guitarPedalAdd(String pedal);

  /// No description provided for @midiImportNewTrack.
  ///
  /// In ko, this message translates to:
  /// **'새 트랙'**
  String get midiImportNewTrack;

  /// No description provided for @midiImportSkipPart.
  ///
  /// In ko, this message translates to:
  /// **'건너뛰기'**
  String get midiImportSkipPart;

  /// No description provided for @midiImportNoTrackArticulation.
  ///
  /// In ko, this message translates to:
  /// **'새 트랙 불가: 남은 채널을 기타 주법 소리가 쓰고 있습니다.'**
  String get midiImportNoTrackArticulation;

  /// No description provided for @midiImportNoTrackSections.
  ///
  /// In ko, this message translates to:
  /// **'새 트랙 불가: 섹션마다 추가 트랙 구성이 달라 채널을 정할 수 없습니다.'**
  String get midiImportNoTrackSections;

  /// No description provided for @midiImportNoTrackChannels.
  ///
  /// In ko, this message translates to:
  /// **'새 트랙 불가: 독립 악기 채널을 모두 쓰고 있습니다.'**
  String get midiImportNoTrackChannels;

  /// No description provided for @midiImportNotInsertable.
  ///
  /// In ko, this message translates to:
  /// **'템포가 바뀌거나 4/4가 아닌 파일은 섹션으로 넣을 수 없습니다(참고용).'**
  String get midiImportNotInsertable;

  /// No description provided for @midiImportTempoKept.
  ///
  /// In ko, this message translates to:
  /// **'곡 템포({bpm})를 유지합니다. 마디 단위 위치는 같고 빠르기만 곡을 따릅니다.'**
  String midiImportTempoKept(int bpm);

  /// {root} is a note name such as C, {scale} the scale id (not translated).
  ///
  /// In ko, this message translates to:
  /// **'모든 음이 곡 키({root} {scale}) 안에 있습니다.'**
  String midiImportAllInKey(String root, String scale);

  /// No description provided for @midiImportOutsideKey.
  ///
  /// In ko, this message translates to:
  /// **'곡 키({root} {scale}) 밖 음 {count}개 — 자동으로 바꾸지 않습니다. 필요하면 그리드의 [스케일에 맞추기]를 쓰세요.'**
  String midiImportOutsideKey(String root, String scale, int count);

  /// No description provided for @midiImportInstrumentsNote.
  ///
  /// In ko, this message translates to:
  /// **'기존 트랙의 악기는 바뀌지 않습니다. 파일의 악기(GM)는 참고용입니다.'**
  String get midiImportInstrumentsNote;

  /// No description provided for @midiImportUseFileInstrument.
  ///
  /// In ko, this message translates to:
  /// **'새 트랙에 파일 악기 사용'**
  String get midiImportUseFileInstrument;

  /// No description provided for @midiImportTitleSection.
  ///
  /// In ko, this message translates to:
  /// **'MIDI 구간을 새 섹션으로'**
  String get midiImportTitleSection;

  /// No description provided for @midiImportTitlePassage.
  ///
  /// In ko, this message translates to:
  /// **'MIDI 참고 구간 가져오기'**
  String get midiImportTitlePassage;

  /// No description provided for @midiImportStartBar.
  ///
  /// In ko, this message translates to:
  /// **'시작 마디 (1부터)'**
  String get midiImportStartBar;

  /// No description provided for @midiImportBars.
  ///
  /// In ko, this message translates to:
  /// **'{count}마디'**
  String midiImportBars(int count);

  /// No description provided for @midiImportPartToTrack.
  ///
  /// In ko, this message translates to:
  /// **'파트 → 트랙'**
  String get midiImportPartToTrack;

  /// No description provided for @midiImportPartsToImport.
  ///
  /// In ko, this message translates to:
  /// **'가져올 파트'**
  String get midiImportPartsToImport;

  /// No description provided for @midiImportWhatComes.
  ///
  /// In ko, this message translates to:
  /// **'음정·강약·타이밍을 가져옵니다. 원본의 자동화·효과·음색은 동일하게 재현되지 않습니다.'**
  String get midiImportWhatComes;

  /// No description provided for @midiImportViewDifferences.
  ///
  /// In ko, this message translates to:
  /// **'원본과 다른 부분 확인'**
  String get midiImportViewDifferences;

  /// No description provided for @midiImportAddAsNewSection.
  ///
  /// In ko, this message translates to:
  /// **'새 섹션으로 추가'**
  String get midiImportAddAsNewSection;

  /// No description provided for @midiImportImportAsNewSong.
  ///
  /// In ko, this message translates to:
  /// **'새 작업으로 가져오기'**
  String get midiImportImportAsNewSong;

  /// {error}: the technical reason (not translated).
  ///
  /// In ko, this message translates to:
  /// **'MIDI를 열지 못했습니다: {error}'**
  String midiImportOpenFailed(String error);

  /// Title of the groove settings; {track} is the track name. Groove = a timing feel applied at playback.
  ///
  /// In ko, this message translates to:
  /// **'그루브 — {track}'**
  String grooveTitleFor(String track);

  /// A slider label with its value: how strongly grooves apply to the whole song.
  ///
  /// In ko, this message translates to:
  /// **'전체 양 {percent}%'**
  String grooveAmountValue(int percent);

  /// No description provided for @grooveTimingValue.
  ///
  /// In ko, this message translates to:
  /// **'타이밍 {percent}%'**
  String grooveTimingValue(int percent);

  /// No description provided for @grooveVelocityValue.
  ///
  /// In ko, this message translates to:
  /// **'세기 {percent}%'**
  String grooveVelocityValue(int percent);

  /// No description provided for @grooveQuantizeValue.
  ///
  /// In ko, this message translates to:
  /// **'퀀타이즈 {percent}%'**
  String grooveQuantizeValue(int percent);

  /// No description provided for @grooveSwingNote.
  ///
  /// In ko, this message translates to:
  /// **'Swing 노브는 그루브가 없는 트랙에 적용됩니다. 그루브는 재생할 때만 적용되고 노트는 바뀌지 않습니다.'**
  String get grooveSwingNote;

  /// No description provided for @grooveGrooveName.
  ///
  /// In ko, this message translates to:
  /// **'그루브 이름'**
  String get grooveGrooveName;

  /// No description provided for @grooveScopeSection.
  ///
  /// In ko, this message translates to:
  /// **'이 섹션만'**
  String get grooveScopeSection;

  /// No description provided for @grooveNone.
  ///
  /// In ko, this message translates to:
  /// **'그루브 없음 (Swing)'**
  String get grooveNone;

  /// No description provided for @grooveClearOverride.
  ///
  /// In ko, this message translates to:
  /// **'섹션 덮어쓰기 해제'**
  String get grooveClearOverride;

  /// No description provided for @grooveMakeLength.
  ///
  /// In ko, this message translates to:
  /// **'만들기 길이'**
  String get grooveMakeLength;

  /// No description provided for @grooveFromLastTake.
  ///
  /// In ko, this message translates to:
  /// **'마지막 녹음에서 만들기'**
  String get grooveFromLastTake;

  /// No description provided for @grooveFromTrack.
  ///
  /// In ko, this message translates to:
  /// **'이 트랙에서 만들기'**
  String get grooveFromTrack;

  /// Name of the live guitar input track in the track picker.
  ///
  /// In ko, this message translates to:
  /// **'기타 입력 · 페달보드'**
  String get editGuitarInputLabel;

  /// No description provided for @editRecordFullSection.
  ///
  /// In ko, this message translates to:
  /// **'녹음은 전체 구간에서 진행합니다. 비교용 구간 반복을 해제했습니다.'**
  String get editRecordFullSection;

  /// No description provided for @editLoopListenTitle.
  ///
  /// In ko, this message translates to:
  /// **'반복 · 구간 듣기'**
  String get editLoopListenTitle;

  /// After a MIDI passage became a new section: its name and three counts.
  ///
  /// In ko, this message translates to:
  /// **'섹션 \'{name}\' 추가 · 노트 {notes} · 건너뜀 {skipped} · 스케일 밖 {outOfScale}'**
  String midiSectionAdded(String name, int notes, int skipped, int outOfScale);

  /// No description provided for @sectionDuplicateLinked.
  ///
  /// In ko, this message translates to:
  /// **'복제 (함께 수정됨)'**
  String get sectionDuplicateLinked;

  /// No description provided for @sectionMakeUnique.
  ///
  /// In ko, this message translates to:
  /// **'독립시키기'**
  String get sectionMakeUnique;

  /// No description provided for @editRecordGuitar.
  ///
  /// In ko, this message translates to:
  /// **'기타 녹음'**
  String get editRecordGuitar;

  /// No description provided for @drumStackedHits.
  ///
  /// In ko, this message translates to:
  /// **'같은 줄·같은 위치 히트 {count}개가 겹쳤습니다 (합치지 않음).'**
  String drumStackedHits(int count);

  /// A label and its value: how hard the drum hit is (1-127).
  ///
  /// In ko, this message translates to:
  /// **'세기 {value}'**
  String drumVelocityValue(int value);

  /// The note under the pointer and its play chance. {note} is a note name such as C4 (not translated).
  ///
  /// In ko, this message translates to:
  /// **'{note} · {percent}%'**
  String laneNoteChance(String note, int percent);

  /// The note under the pointer and its velocity (a number or "Default", possibly followed by a variation such as (+3)).
  ///
  /// In ko, this message translates to:
  /// **'{note} · {velocity}'**
  String laneNoteVelocity(String note, String velocity);

  /// Added to the note line when the note is locked.
  ///
  /// In ko, this message translates to:
  /// **'{detail} · 잠김'**
  String laneLocked(String detail);

  /// No description provided for @drumToolDraw.
  ///
  /// In ko, this message translates to:
  /// **'그리기'**
  String get drumToolDraw;

  /// No description provided for @drumToolSelect.
  ///
  /// In ko, this message translates to:
  /// **'선택'**
  String get drumToolSelect;

  /// No description provided for @laneHintSimple.
  ///
  /// In ko, this message translates to:
  /// **'막대를 위아래로 끌어 조절'**
  String get laneHintSimple;

  /// No description provided for @laneHintSelect.
  ///
  /// In ko, this message translates to:
  /// **'노트 선택 후 막대를 위아래로 끌기'**
  String get laneHintSelect;

  /// No description provided for @lanePlayChance.
  ///
  /// In ko, this message translates to:
  /// **'재생 확률'**
  String get lanePlayChance;

  /// No description provided for @laneHelp.
  ///
  /// In ko, this message translates to:
  /// **'빈 원은 기본 세기입니다. 같은 시각의 화음은 위 그리드에서 노트를 먼저 선택하세요. 여러 노트는 강약 차이를 유지하며 함께 조절합니다.'**
  String get laneHelp;

  /// No description provided for @laneHelpDesktop.
  ///
  /// In ko, this message translates to:
  /// **'빈 원은 기본 강약입니다. 같은 시각의 화음은 위 그리드에서 노트를 먼저 선택하세요. 여러 노트는 강약 차이를 유지하며 함께 조절합니다.'**
  String get laneHelpDesktop;

  /// No description provided for @workspaceTimeline.
  ///
  /// In ko, this message translates to:
  /// **'타임라인'**
  String get workspaceTimeline;

  /// No description provided for @workspaceFitLoop.
  ///
  /// In ko, this message translates to:
  /// **'반복 구간 확대'**
  String get workspaceFitLoop;

  /// No description provided for @workspaceFitAll.
  ///
  /// In ko, this message translates to:
  /// **'전체 보기'**
  String get workspaceFitAll;

  /// No description provided for @workspaceHideTimeline.
  ///
  /// In ko, this message translates to:
  /// **'타임라인 접기'**
  String get workspaceHideTimeline;

  /// No description provided for @workspaceResize.
  ///
  /// In ko, this message translates to:
  /// **'작업 영역 크기 조절'**
  String get workspaceResize;

  /// No description provided for @workspaceResizeHint.
  ///
  /// In ko, this message translates to:
  /// **'위아래로 끌어 크기 조절 · 두 번 클릭해 초기화'**
  String get workspaceResizeHint;

  /// No description provided for @auditionRangeLoopOn.
  ///
  /// In ko, this message translates to:
  /// **'구간 반복 켬'**
  String get auditionRangeLoopOn;

  /// No description provided for @auditionFullLoop.
  ///
  /// In ko, this message translates to:
  /// **'전체 반복'**
  String get auditionFullLoop;

  /// A label before two pickers: first bar and last bar of the loop.
  ///
  /// In ko, this message translates to:
  /// **'마디'**
  String get auditionBarsLabel;

  /// A slider label with its value: how far notes move toward the grid.
  ///
  /// In ko, this message translates to:
  /// **'강도 {percent}%'**
  String quantizeStrengthValue(int percent);

  /// A slider label with its value: random timing change.
  ///
  /// In ko, this message translates to:
  /// **'타이밍 {percent}%'**
  String humanizeTimingValue(int percent);

  /// A slider label with its value: random velocity change (1-127 scale).
  ///
  /// In ko, this message translates to:
  /// **'강약 ±{value}'**
  String humanizeVelocityValue(int value);

  /// A slider label with its value: over how many octaves the arpeggio runs.
  ///
  /// In ko, this message translates to:
  /// **'옥타브 {count}'**
  String arpOctavesValue(int count);

  /// No description provided for @auditionFirstBar.
  ///
  /// In ko, this message translates to:
  /// **'시작 마디'**
  String get auditionFirstBar;

  /// No description provided for @auditionLastBar.
  ///
  /// In ko, this message translates to:
  /// **'끝 마디 (포함)'**
  String get auditionLastBar;

  /// Button: {count} tracks are soloed; pressing compares with the full mix.
  ///
  /// In ko, this message translates to:
  /// **'Solo {count} · 전체와 비교'**
  String auditionSoloCompare(int count);

  /// No description provided for @auditionClearSolo.
  ///
  /// In ko, this message translates to:
  /// **'Solo 해제'**
  String get auditionClearSolo;

  /// No description provided for @instrumentKeysPickAllowed.
  ///
  /// In ko, this message translates to:
  /// **'문자·숫자 키를 선택하세요.'**
  String get instrumentKeysPickAllowed;

  /// No description provided for @instrumentKeysTaken.
  ///
  /// In ko, this message translates to:
  /// **'이미 사용 중인 키입니다.'**
  String get instrumentKeysTaken;

  /// No description provided for @instrumentKeysTitle.
  ///
  /// In ko, this message translates to:
  /// **'연주 키 설정'**
  String get instrumentKeysTitle;

  /// No description provided for @instrumentKeysHelp.
  ///
  /// In ko, this message translates to:
  /// **'버튼을 선택하고 새 키를 누르세요. 키는 자판의 물리적 위치를 따릅니다.'**
  String get instrumentKeysHelp;

  /// No description provided for @instrumentKeysReset.
  ///
  /// In ko, this message translates to:
  /// **'기본값'**
  String get instrumentKeysReset;

  /// No description provided for @quantizeEndsToo.
  ///
  /// In ko, this message translates to:
  /// **'끝도 맞추기'**
  String get quantizeEndsToo;

  /// No description provided for @soloIssueQuiet.
  ///
  /// In ko, this message translates to:
  /// **'노트 세기 {min}–{max}/127 · 매우 작게 들릴 수 있어요'**
  String soloIssueQuiet(int min, int max);

  /// No description provided for @arrangeHeaderTracks.
  ///
  /// In ko, this message translates to:
  /// **'트랙 · 악기'**
  String get arrangeHeaderTracks;

  /// No description provided for @arrangeResizeLabels.
  ///
  /// In ko, this message translates to:
  /// **'좌우로 끌어 이름 영역 조절'**
  String get arrangeResizeLabels;

  /// No description provided for @arpSheetTitle.
  ///
  /// In ko, this message translates to:
  /// **'펼치기 (아르페지오)'**
  String get arpSheetTitle;

  /// No description provided for @arpKeepChord.
  ///
  /// In ko, this message translates to:
  /// **'원래 코드는 소리 끄고 남기기'**
  String get arpKeepChord;

  /// No description provided for @chordSheetTitle.
  ///
  /// In ko, this message translates to:
  /// **'코드 종류'**
  String get chordSheetTitle;

  /// No description provided for @chordSheetInversion.
  ///
  /// In ko, this message translates to:
  /// **'전위 (클릭 위치에 찍을 때)'**
  String get chordSheetInversion;

  /// No description provided for @gridZoomOutWheel.
  ///
  /// In ko, this message translates to:
  /// **'가로 축소 (Ctrl+휠)'**
  String get gridZoomOutWheel;

  /// No description provided for @gridZoomInWheel.
  ///
  /// In ko, this message translates to:
  /// **'가로 확대 (Ctrl+휠)'**
  String get gridZoomInWheel;

  /// No description provided for @exportMidiTechniqueNote.
  ///
  /// In ko, this message translates to:
  /// **'MIDI에는 기타 연주법의 실제 음높이와 길이가 담깁니다. 팜뮤트·하모닉스 노트는 겹친 음이 끊기지 않도록 별도 채널에 담기지만 음색은 트랙의 GM 소리입니다. 근사 음색은 WAV·스템에만 들어갑니다.'**
  String get exportMidiTechniqueNote;

  /// Adding a track failed: every separate instrument channel is in use.
  ///
  /// In ko, this message translates to:
  /// **'독립 악기 채널을 모두 쓰고 있습니다.'**
  String get editInstrumentLimit;

  /// No description provided for @ltFirstSongHintSignedIn.
  ///
  /// In ko, this message translates to:
  /// **'녹음 → 저장\n무료로 시작해요.'**
  String get ltFirstSongHintSignedIn;

  /// No description provided for @updateBannerTitle.
  ///
  /// In ko, this message translates to:
  /// **'새 버전이 나왔어요 ({version})'**
  String updateBannerTitle(String version);

  /// No description provided for @updateTitle.
  ///
  /// In ko, this message translates to:
  /// **'새 버전이 나왔어요'**
  String get updateTitle;

  /// No description provided for @updateNow.
  ///
  /// In ko, this message translates to:
  /// **'업데이트'**
  String get updateNow;

  /// No description provided for @updateLater.
  ///
  /// In ko, this message translates to:
  /// **'나중에'**
  String get updateLater;

  /// No description provided for @updateRequiredTitle.
  ///
  /// In ko, this message translates to:
  /// **'업데이트가 필요해요'**
  String get updateRequiredTitle;

  /// No description provided for @updateRequiredBody.
  ///
  /// In ko, this message translates to:
  /// **'이 버전은 더 쓸 수 없어요. 새 버전으로 업데이트해 주세요.'**
  String get updateRequiredBody;

  /// No description provided for @updateDialogBody.
  ///
  /// In ko, this message translates to:
  /// **'설치하는 동안 프로그램이 닫혔다가 새 버전으로 다시 켜져요. 만든 곡은 그대로 있어요.'**
  String get updateDialogBody;

  /// No description provided for @updateSize.
  ///
  /// In ko, this message translates to:
  /// **'{version} · {mb}MB'**
  String updateSize(String version, String mb);

  /// No description provided for @updateDownloading.
  ///
  /// In ko, this message translates to:
  /// **'내려받는 중 {percent}%'**
  String updateDownloading(int percent);

  /// No description provided for @updateVerifying.
  ///
  /// In ko, this message translates to:
  /// **'받은 파일을 확인하는 중'**
  String get updateVerifying;

  /// No description provided for @updateStarting.
  ///
  /// In ko, this message translates to:
  /// **'설치를 시작해요. 프로그램이 닫혀요.'**
  String get updateStarting;

  /// No description provided for @updateFailDownload.
  ///
  /// In ko, this message translates to:
  /// **'내려받지 못했어요. 인터넷 연결을 확인하고 다시 해 주세요.'**
  String get updateFailDownload;

  /// No description provided for @updateFailDamaged.
  ///
  /// In ko, this message translates to:
  /// **'받은 파일이 올바르지 않아서 지웠어요. 다시 해 주세요.'**
  String get updateFailDamaged;

  /// No description provided for @updateFailStart.
  ///
  /// In ko, this message translates to:
  /// **'설치를 시작하지 못했어요. 홈페이지에서 설치 파일을 받아 주세요.'**
  String get updateFailStart;

  /// No description provided for @updateFromWeb.
  ///
  /// In ko, this message translates to:
  /// **'홈페이지에서 받기'**
  String get updateFromWeb;

  /// No description provided for @updateQuit.
  ///
  /// In ko, this message translates to:
  /// **'프로그램 닫기'**
  String get updateQuit;

  /// No description provided for @settingsVersion.
  ///
  /// In ko, this message translates to:
  /// **'버전'**
  String get settingsVersion;

  /// No description provided for @updateCheck.
  ///
  /// In ko, this message translates to:
  /// **'업데이트 확인'**
  String get updateCheck;

  /// No description provided for @updateChecking.
  ///
  /// In ko, this message translates to:
  /// **'{version} · 확인하는 중'**
  String updateChecking(String version);

  /// No description provided for @updateUpToDate.
  ///
  /// In ko, this message translates to:
  /// **'{version} · 최신 버전이에요'**
  String updateUpToDate(String version);

  /// No description provided for @updateAvailableSub.
  ///
  /// In ko, this message translates to:
  /// **'{version} → {next} 업데이트가 있어요'**
  String updateAvailableSub(String version, String next);

  /// No description provided for @updateCheckFailed.
  ///
  /// In ko, this message translates to:
  /// **'{version} · 확인하지 못했어요'**
  String updateCheckFailed(String version);

  /// ui-020 C: 폰 편곡 보기의 섹션 줄 오른쪽 안내. 섹션 도구가 나와 있지 않을 때만
  ///
  /// In ko, this message translates to:
  /// **'섹션을 누르면 길이 · 반복 · 복제가 나와요'**
  String get phoneSectionHint;

  /// ui-020 C: 폰 섹션 줄의 + 버튼 이름(길게 누르면 나옴)
  ///
  /// In ko, this message translates to:
  /// **'섹션 추가'**
  String get phoneSectionAdd;

  /// ui-020 F: 폰 트랙 창. 트랙을 한 칸 위로
  ///
  /// In ko, this message translates to:
  /// **'위로'**
  String get phoneTrackMoveUp;

  /// ui-020 F: 폰 트랙 창. 트랙을 한 칸 아래로
  ///
  /// In ko, this message translates to:
  /// **'아래로'**
  String get phoneTrackMoveDown;

  /// No description provided for @phonePadRange.
  ///
  /// In ko, this message translates to:
  /// **'음역'**
  String get phonePadRange;

  /// No description provided for @phoneDrumSounds.
  ///
  /// In ko, this message translates to:
  /// **'소리 {n}/{max}'**
  String phoneDrumSounds(int n, int max);

  /// No description provided for @phoneKitChange.
  ///
  /// In ko, this message translates to:
  /// **'킷 바꾸기'**
  String get phoneKitChange;

  /// No description provided for @songCardEmpty.
  ///
  /// In ko, this message translates to:
  /// **'아직 음이 없어요'**
  String get songCardEmpty;

  /// No description provided for @songCardTracks.
  ///
  /// In ko, this message translates to:
  /// **'트랙 {n}개'**
  String songCardTracks(int n);

  /// No description provided for @songEditedNow.
  ///
  /// In ko, this message translates to:
  /// **'방금'**
  String get songEditedNow;

  /// No description provided for @songEditedMinutes.
  ///
  /// In ko, this message translates to:
  /// **'{n}분 전'**
  String songEditedMinutes(int n);

  /// No description provided for @songEditedHours.
  ///
  /// In ko, this message translates to:
  /// **'{n}시간 전'**
  String songEditedHours(int n);

  /// No description provided for @songEditedYesterday.
  ///
  /// In ko, this message translates to:
  /// **'어제'**
  String get songEditedYesterday;

  /// No description provided for @songEditedDays.
  ///
  /// In ko, this message translates to:
  /// **'{n}일 전'**
  String songEditedDays(int n);

  /// No description provided for @phoneExportReady.
  ///
  /// In ko, this message translates to:
  /// **'파일을 만들었어요'**
  String get phoneExportReady;

  /// No description provided for @phoneExportShare.
  ///
  /// In ko, this message translates to:
  /// **'보내기 · 저장하기'**
  String get phoneExportShare;

  /// No description provided for @phoneExportListen.
  ///
  /// In ko, this message translates to:
  /// **'들어 보기'**
  String get phoneExportListen;

  /// No description provided for @phoneExportStop.
  ///
  /// In ko, this message translates to:
  /// **'멈추기'**
  String get phoneExportStop;

  /// No description provided for @phoneExportStemsCount.
  ///
  /// In ko, this message translates to:
  /// **'스템 {n}개'**
  String phoneExportStemsCount(int n);

  /// No description provided for @phoneExportFreeSpent.
  ///
  /// In ko, this message translates to:
  /// **'무료 내보내기 한 번을 썼어요. 다음부터는 PRO에서 할 수 있어요.'**
  String get phoneExportFreeSpent;

  /// No description provided for @phoneExportFailedWrite.
  ///
  /// In ko, this message translates to:
  /// **'파일을 저장하지 못했어요. 폰의 저장 공간을 확인해 주세요.'**
  String get phoneExportFailedWrite;

  /// No description provided for @payBenefitExportSubPhone.
  ///
  /// In ko, this message translates to:
  /// **'오디오 · MIDI · 스템'**
  String get payBenefitExportSubPhone;

  /// No description provided for @playCountIn.
  ///
  /// In ko, this message translates to:
  /// **'준비 박자'**
  String get playCountIn;

  /// No description provided for @playCountInSub.
  ///
  /// In ko, this message translates to:
  /// **'녹음 전에 네 번'**
  String get playCountInSub;

  /// No description provided for @playLoopRange.
  ///
  /// In ko, this message translates to:
  /// **'구간 반복'**
  String get playLoopRange;

  /// No description provided for @playTapTempo.
  ///
  /// In ko, this message translates to:
  /// **'탭해서 맞추기'**
  String get playTapTempo;

  /// No description provided for @acctCloudSongs.
  ///
  /// In ko, this message translates to:
  /// **'클라우드에서 곡 받기'**
  String get acctCloudSongs;

  /// No description provided for @acctCloudSongsCount.
  ///
  /// In ko, this message translates to:
  /// **'올려 둔 곡 {n}개'**
  String acctCloudSongsCount(int n);

  /// No description provided for @cloudSongsGet.
  ///
  /// In ko, this message translates to:
  /// **'받기'**
  String get cloudSongsGet;

  /// No description provided for @cloudSongsHere.
  ///
  /// In ko, this message translates to:
  /// **'이 기기에 있어요'**
  String get cloudSongsHere;

  /// No description provided for @cloudSongsAgain.
  ///
  /// In ko, this message translates to:
  /// **'한 번 더 받을까요? 새 곡으로 하나 더 생겨요.'**
  String get cloudSongsAgain;

  /// No description provided for @cloudSongsTakes.
  ///
  /// In ko, this message translates to:
  /// **'녹음 {n}개'**
  String cloudSongsTakes(int n);

  /// No description provided for @cloudBadgeNotKept.
  ///
  /// In ko, this message translates to:
  /// **'클라우드에 올리지 않아요'**
  String get cloudBadgeNotKept;

  /// No description provided for @cloudKeep.
  ///
  /// In ko, this message translates to:
  /// **'클라우드에 올리기'**
  String get cloudKeep;

  /// No description provided for @cloudDeleteAsk.
  ///
  /// In ko, this message translates to:
  /// **'클라우드에 올려 둔 것도 지울까요?'**
  String get cloudDeleteAsk;

  /// No description provided for @cloudDeleteBoth.
  ///
  /// In ko, this message translates to:
  /// **'둘 다 지우기'**
  String get cloudDeleteBoth;

  /// No description provided for @cloudDeleteDeviceOnly.
  ///
  /// In ko, this message translates to:
  /// **'이 기기에서만 지우기'**
  String get cloudDeleteDeviceOnly;

  /// No description provided for @cloudDeleteCopyFailed.
  ///
  /// In ko, this message translates to:
  /// **'클라우드에 올려 둔 것은 지우지 못했어요. 클라우드의 곡 목록에서 다시 지워 주세요.'**
  String get cloudDeleteCopyFailed;

  /// No description provided for @cloudWifiOnly.
  ///
  /// In ko, this message translates to:
  /// **'Wi-Fi에서만 올리기'**
  String get cloudWifiOnly;

  /// No description provided for @cloudAutoWifiWaiting.
  ///
  /// In ko, this message translates to:
  /// **'{n}개가 Wi-Fi를 기다려요'**
  String cloudAutoWifiWaiting(int n);

  /// No description provided for @cloudBadgeWifi.
  ///
  /// In ko, this message translates to:
  /// **'Wi-Fi를 기다려요'**
  String get cloudBadgeWifi;

  /// No description provided for @cloudAutoAskTitle.
  ///
  /// In ko, this message translates to:
  /// **'클라우드 자동 백업을 켤까요?'**
  String get cloudAutoAskTitle;

  /// No description provided for @cloudAutoAskBody.
  ///
  /// In ko, this message translates to:
  /// **'켜면 곡을 저장할 때마다 클라우드에 저절로 올라가요.'**
  String get cloudAutoAskBody;

  /// No description provided for @cloudAutoAskSongs.
  ///
  /// In ko, this message translates to:
  /// **'곡과 그 안의 음'**
  String get cloudAutoAskSongs;

  /// No description provided for @cloudAutoAskVoice.
  ///
  /// In ko, this message translates to:
  /// **'보컬 녹음(목소리)'**
  String get cloudAutoAskVoice;

  /// No description provided for @cloudAutoAskSounds.
  ///
  /// In ko, this message translates to:
  /// **'내가 만든 소리'**
  String get cloudAutoAskSounds;

  /// No description provided for @cloudAutoAskWifi.
  ///
  /// In ko, this message translates to:
  /// **'Wi-Fi일 때만 올려요(계정 창에서 바꿀 수 있어요)'**
  String get cloudAutoAskWifi;

  /// No description provided for @cloudAutoAskNote.
  ///
  /// In ko, this message translates to:
  /// **'올린 것은 다른 기기에서 곡을 받는 데만 써요. 계정 창에서 언제든 끌 수 있어요.'**
  String get cloudAutoAskNote;

  /// No description provided for @cloudAutoAskNo.
  ///
  /// In ko, this message translates to:
  /// **'켜지 않기'**
  String get cloudAutoAskNo;

  /// No description provided for @cloudAutoAskYes.
  ///
  /// In ko, this message translates to:
  /// **'켜기'**
  String get cloudAutoAskYes;

  /// No description provided for @phoneHumTitle.
  ///
  /// In ko, this message translates to:
  /// **'허밍 · {track}'**
  String phoneHumTitle(String track);

  /// No description provided for @phoneHumMeta.
  ///
  /// In ko, this message translates to:
  /// **'섹션 {section} · {bars}마디 · {bpm} BPM'**
  String phoneHumMeta(String section, int bars, int bpm);

  /// No description provided for @phoneLoopRangeOnly.
  ///
  /// In ko, this message translates to:
  /// **'구간만'**
  String get phoneLoopRangeOnly;

  /// No description provided for @phoneLoopFromStart.
  ///
  /// In ko, this message translates to:
  /// **'처음부터'**
  String get phoneLoopFromStart;

  /// No description provided for @phoneApplyToNotes.
  ///
  /// In ko, this message translates to:
  /// **'음 {n}개에 적용'**
  String phoneApplyToNotes(int n);

  /// No description provided for @phoneApplyToTrack.
  ///
  /// In ko, this message translates to:
  /// **'트랙 전체에 적용'**
  String get phoneApplyToTrack;

  /// No description provided for @phoneSongsPicked.
  ///
  /// In ko, this message translates to:
  /// **'{n}곡 고름'**
  String phoneSongsPicked(int n);

  /// No description provided for @phoneSongsDeleteTitle.
  ///
  /// In ko, this message translates to:
  /// **'곡 {n}개를 삭제할까요?'**
  String phoneSongsDeleteTitle(int n);

  /// No description provided for @phoneSongsNewCard.
  ///
  /// In ko, this message translates to:
  /// **'새 곡 만들기'**
  String get phoneSongsNewCard;

  /// No description provided for @phoneListenSpeaker.
  ///
  /// In ko, this message translates to:
  /// **'스피커 · 소리 없이 녹음'**
  String get phoneListenSpeaker;

  /// No description provided for @phoneVocalCut.
  ///
  /// In ko, this message translates to:
  /// **'자르기'**
  String get phoneVocalCut;

  /// No description provided for @phoneVocalOverdubTip.
  ///
  /// In ko, this message translates to:
  /// **'겹쳐 부르려면 보컬 트랙을 하나 더 만들어요'**
  String get phoneVocalOverdubTip;

  /// No description provided for @phonePadLeft.
  ///
  /// In ko, this message translates to:
  /// **'왼쪽 {n}'**
  String phonePadLeft(int n);

  /// No description provided for @phonePadRight.
  ///
  /// In ko, this message translates to:
  /// **'오른쪽 {n}'**
  String phonePadRight(int n);

  /// No description provided for @phonePadAdd.
  ///
  /// In ko, this message translates to:
  /// **'패드 추가'**
  String get phonePadAdd;

  /// No description provided for @phoneMySoundEmpty.
  ///
  /// In ko, this message translates to:
  /// **'내 소리는 PC에서 만들 수 있어요'**
  String get phoneMySoundEmpty;

  /// No description provided for @phoneNotesCount.
  ///
  /// In ko, this message translates to:
  /// **'음 {count}개'**
  String phoneNotesCount(int count);

  /// No description provided for @phonePitchDown.
  ///
  /// In ko, this message translates to:
  /// **'음 내리기'**
  String get phonePitchDown;

  /// No description provided for @phonePitchUp.
  ///
  /// In ko, this message translates to:
  /// **'음 올리기'**
  String get phonePitchUp;

  /// No description provided for @phonePadRangeDown.
  ///
  /// In ko, this message translates to:
  /// **'낮은 음 쪽으로'**
  String get phonePadRangeDown;

  /// No description provided for @phonePadRangeUp.
  ///
  /// In ko, this message translates to:
  /// **'높은 음 쪽으로'**
  String get phonePadRangeUp;

  /// No description provided for @phoneRowSize.
  ///
  /// In ko, this message translates to:
  /// **'줄 크게 · 작게'**
  String get phoneRowSize;

  /// No description provided for @phoneRowSmaller.
  ///
  /// In ko, this message translates to:
  /// **'줄 작게'**
  String get phoneRowSmaller;

  /// No description provided for @phoneRowLarger.
  ///
  /// In ko, this message translates to:
  /// **'줄 크게'**
  String get phoneRowLarger;

  /// No description provided for @phoneZoom.
  ///
  /// In ko, this message translates to:
  /// **'좌우 확대 · 축소'**
  String get phoneZoom;

  /// No description provided for @phoneZoomOut.
  ///
  /// In ko, this message translates to:
  /// **'축소'**
  String get phoneZoomOut;

  /// No description provided for @phoneZoomIn.
  ///
  /// In ko, this message translates to:
  /// **'확대'**
  String get phoneZoomIn;

  /// ui-022 C: 폰 드럼 패드. 곡에 든 내 소리의 파일이 이 기기에 없을 때 패드 이름 아래에
  ///
  /// In ko, this message translates to:
  /// **'이 소리는 이 기기에 없어요'**
  String get phoneMySoundAbsent;

  /// ui-022 C: 곡을 열 때 한 번 뜨는 알림
  ///
  /// In ko, this message translates to:
  /// **'이 기기에 없는 내 소리가 {n}개 있어요'**
  String phoneMySoundAbsentCount(int n);
}

class _L10nDelegate extends LocalizationsDelegate<L10n> {
  const _L10nDelegate();

  @override
  Future<L10n> load(Locale locale) {
    return SynchronousFuture<L10n>(lookupL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ko'].contains(locale.languageCode);

  @override
  bool shouldReload(_L10nDelegate old) => false;
}

L10n lookupL10n(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return L10nEn();
    case 'ko':
      return L10nKo();
  }

  throw FlutterError(
    'L10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
