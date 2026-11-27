// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class L10nKo extends L10n {
  L10nKo([String locale = 'ko']) : super(locale);

  @override
  String get appName => 'HumTrack';

  @override
  String get ok => '확인';

  @override
  String get cancel => '취소';

  @override
  String get save => '저장';

  @override
  String get delete => '삭제';

  @override
  String get rename => '이름 바꾸기';

  @override
  String get later => '나중에';

  @override
  String get retry => '다시 시도';

  @override
  String get close => '닫기';

  @override
  String get done => '완료';

  @override
  String get apply => '적용';

  @override
  String get use => '사용';

  @override
  String get tabSongs => '내 작업물';

  @override
  String get tabCloud => '클라우드';

  @override
  String get navStudio => 'STUDIO';

  @override
  String get navSongs => 'SONGS';

  @override
  String get navMixer => 'MIXER';

  @override
  String get actionUpgradeToPro => 'Pro 로 업그레이드';

  @override
  String get freeCloudHeadline => '아직 클라우드가 없어요';

  @override
  String freeCloudSub(int gb) {
    return 'Pro 로 전환하면 ${gb}GB 클라우드를 받아\n모든 기기에서 작업물을 이어 만들 수 있어요.';
  }

  @override
  String valueCloudStorage(int gb) {
    return '${gb}GB 클라우드 보관';
  }

  @override
  String get valueExportUnlimited => '무제한 내보내기';

  @override
  String get valueAnalysisPriority => '우선 분석 처리';

  @override
  String get valuePersistentVocal => '영구 보관';

  @override
  String get trialStartCta => '7일 무료 체험 시작';

  @override
  String trialPriceFootnote(String price) {
    return '$price/월 (체험 후 자동 결제)';
  }

  @override
  String cloudUsageLabel(String used, String total) {
    return '$used / $total 사용 중';
  }

  @override
  String get projectActionUploadToCloud => '클라우드에 올리기';

  @override
  String get projectActionRefreshCloud => '클라우드 최신화';

  @override
  String get projectActionDownloadFromCloud => '내 기기에 받기';

  @override
  String get projectActionDeleteFromCloud => '클라우드에서만 삭제';

  @override
  String get projectActionDeleteFromCloudSub => '내 기기 작업물은 그대로 남아요';

  @override
  String get syncInProgress => '클라우드에 올리는 중...';

  @override
  String get downloadInProgress => '내 기기로 받는 중...';

  @override
  String get syncFailed => '동기화 실패 — 탭하여 재시도';

  @override
  String get settingsCloudHeader => '내 클라우드';

  @override
  String get settingsAutoSync => '자동 동기화';

  @override
  String get settingsAutoSyncDesc => '변경된 작업물을 자동으로 클라우드에 올려요';

  @override
  String get menuLanguage => '언어';

  @override
  String get languageScreenTitle => '언어';

  @override
  String get languageSystemDefault => '시스템 기본';

  @override
  String get languageSystemDefaultSub => '기기 설정 언어를 따라가요';

  @override
  String get languageNameKorean => '한국어';

  @override
  String get languageNameEnglish => 'English';

  @override
  String get songsTitle => 'Songs';

  @override
  String get songsEmptyTitle => '새 곡 작업을 시작하세요';

  @override
  String get songsEmptySub => '흥얼거리면 악기로 변환되고, 녹음부터 편집까지 한 번에';

  @override
  String get songsEmptyCta => '작업 시작';

  @override
  String get songsCardInCloud => '클라우드에 있음';

  @override
  String songsTrackCountChip(int count) {
    return '$count트랙';
  }

  @override
  String projectDurationLabel(int min, String sec) {
    return '$min분 $sec초';
  }

  @override
  String get agoJustNow => '방금 전';

  @override
  String agoMinutes(int n) {
    return '$n분 전';
  }

  @override
  String agoHours(int n) {
    return '$n시간 전';
  }

  @override
  String agoDays(int n) {
    return '$n일 전';
  }

  @override
  String get agoJustUploaded => '방금 올림';

  @override
  String agoMonthDay(int month, int day) {
    return '$month월 $day일';
  }

  @override
  String get agoJustEdited => '방금 수정';

  @override
  String agoSecondsAgo(int n) {
    return '$n초 전';
  }

  @override
  String get accountTitle => '계정';

  @override
  String get accountNotSignedIn => '로그인되지 않음';

  @override
  String accountProviderSuffix(String provider) {
    return '$provider 계정';
  }

  @override
  String get accountLinked => '계정 연동됨';

  @override
  String get accountSignInHint => '로그인하면 결제와 동기화가 가능해요';

  @override
  String get accountSignIn => '로그인';

  @override
  String get subFreePlan => '무료 플랜';

  @override
  String get subFreePlanSub => '내보내기와 무제한 곡 만들기는 Pro 에서 잠금이 풀려요';

  @override
  String get subTrial => '무료 체험 중';

  @override
  String subTrialBillsOn(String date) {
    return '$date에 자동 결제 시작';
  }

  @override
  String subTrialNDays(int days) {
    return '$days일 체험';
  }

  @override
  String get subActive => 'Humming Pro';

  @override
  String subActiveRenewsOn(String date) {
    return '$date 자동 갱신';
  }

  @override
  String get subActiveAllOn => '모든 기능 활성화됨';

  @override
  String get subCancelled => 'Pro · 해지 예약';

  @override
  String subCancelledValidUntil(String date) {
    return '$date까지 이용 가능';
  }

  @override
  String get subCancelledUntilExpiry => '만료 전까지 사용 가능';

  @override
  String get subExpired => '구독이 만료됐어요';

  @override
  String get subExpiredRestoreHint => '다시 구독하면 즉시 복원돼요';

  @override
  String get accountMenuManage => '구독 관리';

  @override
  String get accountMenuCloudRecover => '클라우드에서 가져오기';

  @override
  String get accountMenuCloudRecoverSub => '작업물은 직접 삭제하기 전까지 보관됨';

  @override
  String get accountMenuLanguage => '언어 / Language';

  @override
  String get accountMenuFaq => 'FAQ';

  @override
  String get accountMenuContact => '문의하기';

  @override
  String get accountMenuTerms => '서비스 약관';

  @override
  String get accountMenuPrivacy => '개인정보처리방침';

  @override
  String get accountMenuRefund => '환불 정책';

  @override
  String get devModeTitle => '개발자 모드';

  @override
  String get devSubscriptionLabel => '구독 상태 (디버그 빌드만 노출)';

  @override
  String get devCloudMockLabel => '클라우드 mock 데이터';

  @override
  String get accountDetailTitle => '계정 정보';

  @override
  String get labelEmail => '이메일';

  @override
  String get labelSignInMethod => '로그인 방법';

  @override
  String get labelAccountId => '계정 ID';

  @override
  String get withdrawHint =>
      '계정을 삭제하면 계정 데이터가 영구 삭제돼요.\nApp Store / Google Play 구독은 계정 삭제로 해지되지 않으니, 계속 결제되지 않도록 스토어에서 별도로 해지해 주세요.';

  @override
  String get withdrawCta => '회원 탈퇴';

  @override
  String get withdrawConfirmTitle => '정말 탈퇴하시겠어요?';

  @override
  String get withdrawConfirmBody => '계정과 모든 데이터가 영구 삭제되고 복구할 수 없어요.';

  @override
  String get withdrawConfirmAction => '탈퇴';

  @override
  String withdrawFailed(String err) {
    return '탈퇴 실패: $err';
  }

  @override
  String get withdrawCompleted => '탈퇴가 완료됐어요';

  @override
  String get subScreenTitle => '구독 관리';

  @override
  String get subStatusActive => 'Humming Pro · 활성';

  @override
  String subStatusActiveRenewsOn(String date) {
    return '$date에 자동 갱신돼요';
  }

  @override
  String get subStatusActiveAutoOn => '자동 갱신 활성';

  @override
  String subStatusTrialBillsOn(String date) {
    return '$date에 자동 결제';
  }

  @override
  String subStatusTrialNDays(int days) {
    return '$days일 무료 체험';
  }

  @override
  String get subStatusCancelled => '해지 예약됨';

  @override
  String subStatusCancelledUntil(String date) {
    return '$date까지 Pro 사용 가능';
  }

  @override
  String get subStatusExpiredBody => '다시 구독하면 Pro 기능이 즉시 복원돼요';

  @override
  String get subStatusAnonymous => '구독 정보 없음';

  @override
  String get subStatusAnonymousBody => '먼저 로그인하고 결제를 시작해 주세요';

  @override
  String get subCurrentEntitlements => '현재 권한';

  @override
  String get subFeatureCloudSync => '무제한 곡 만들기';

  @override
  String get subFeatureExport => '무제한 내보내기 (WAV / MIDI)';

  @override
  String get subFeatureVocalBackup => '스템 내보내기';

  @override
  String get subFeaturePriority => 'MIDI 내보내기';

  @override
  String subStoreNoticeActive(String store) {
    return '결제 정보 변경, 구독 해지, 환불 요청은 $store 의 구독 설정에서 진행할 수 있어요.';
  }

  @override
  String subStoreNoticeCancelled(String store) {
    return '만료일까지 모든 기능을 그대로 쓸 수 있어요.\n해지 취소(재활성화)는 $store 의 구독 설정에서 가능합니다.';
  }

  @override
  String get subResubCta => 'Pro 다시 구독하기';

  @override
  String get subResubHint => '만든 곡은 이 기기에 그대로 있어요 — 재구독하면 다시 내보낼 수 있어요';

  @override
  String get subStartCta => '구독 시작';

  @override
  String get subCancelConfirmTitle => '정말 해지하시겠어요?';

  @override
  String get subCancelConfirmBody => '만료일까지는 모든 Pro 기능을 그대로 사용하실 수 있어요.';

  @override
  String get subCancelConfirmAction => '해지';

  @override
  String get paywallHeadlineExport => '내보내려면 Pro 가 필요해요';

  @override
  String get paywallHeadlineSync => '무제한 곡 만들기는 Pro';

  @override
  String get paywallHeadlineBackup => '스템 내보내기';

  @override
  String get paywallHeadlineDefault => 'Humming Pro';

  @override
  String get paywallSubExport => 'WAV · MIDI 파일로 저장하고 공유하세요';

  @override
  String get paywallSubSync => '무료 플랜 곡 개수 제한 없이 만들기';

  @override
  String get paywallSubBackup => '트랙별 WAV 로 분리 내보내기';

  @override
  String get paywallSubDefault => '무제한 곡 · WAV / MIDI / 스템 내보내기';

  @override
  String get looptapPaywallTriggerExport =>
      '내보내기는 Pro 전용 기능입니다 — 구독하시면 MIDI / 오디오를 저장할 수 있어요.';

  @override
  String get looptapPaywallTriggerSongQuota =>
      '무료 플랜의 곡 개수 한도에 도달했어요. Pro 로 업그레이드하면 무제한으로 만들 수 있습니다.';

  @override
  String get paywallFeatureCloudTitle => '무제한 곡';

  @override
  String get paywallFeatureCloudSub => '무료 플랜은 4곡까지';

  @override
  String get paywallFeatureBackupTitle => 'MIDI 내보내기';

  @override
  String get paywallFeatureBackupSub => '어떤 DAW 에서도 열리는 .mid';

  @override
  String get paywallFeatureExportTitle => '무제한 내보내기';

  @override
  String get paywallFeatureExportSub => 'WAV · MIDI · 스템 모두';

  @override
  String get paywallFeaturePriorityTitle => '스템 내보내기';

  @override
  String get paywallFeaturePrioritySub => '트랙별 WAV 분리';

  @override
  String get paywallPlanYearly => '연 구독';

  @override
  String paywallPlanYearlyPrice(String price) {
    return '$price / 년';
  }

  @override
  String paywallPlanYearlyHint(String monthly) {
    return '월 $monthly 환산';
  }

  @override
  String get paywallPlanMonthly => '월 구독';

  @override
  String paywallPlanMonthlyPrice(String price) {
    return '$price / 월';
  }

  @override
  String get paywallPlanMonthlyHint => '언제든 해지';

  @override
  String get paywallCtaProcessing => '결제 처리 중…';

  @override
  String paywallCtaStartTrial(int days) {
    return '$days일 무료로 시작하기';
  }

  @override
  String get paywallFooterTrial => '체험 종료 전 알림 · 언제든 해지 가능';

  @override
  String get paywallRestoreLink => '구매 복원';

  @override
  String get loginTitle => '로그인';

  @override
  String get loginSub => 'Pro 구독과 구매 복원에 사용돼요';

  @override
  String get loginFailedTitle => '로그인 실패';

  @override
  String get loginTermsPrefix => 'HumTrack ';

  @override
  String get loginTermsBetween => ' 및 ';

  @override
  String get loginTermsSuffix => '을 읽었으며 이에 동의합니다.';

  @override
  String get loginTermsLinkTerms => '서비스 약관';

  @override
  String get loginTermsLinkPrivacy => '개인정보 처리방침';

  @override
  String get appleSignInCta => 'Apple로 계속하기';

  @override
  String get googleSignInCta => 'Google로 계속하기';

  @override
  String get logoutConfirmTitle => '로그아웃 하시겠어요?';

  @override
  String get logoutConfirmBody => '이 기기의 곡은 그대로 남아있어요.';

  @override
  String get logoutCta => '로그아웃';

  @override
  String get restoreOkTitle => '복원 완료';

  @override
  String get restoreEmptyTitle => '복원할 구매가 없어요';

  @override
  String get restoreOkBody => 'Pro 기능이 다시 활성화됐어요.';

  @override
  String get restoreEmptyBody => '구독한 계정으로 로그인했는지 확인해 주세요.';

  @override
  String get projectOptionUploadProBadge => 'Pro 필요';

  @override
  String projectOptionRefreshSyncedAt(String ago) {
    return '$ago 동기됨';
  }

  @override
  String get projectOptionOpen => '열기';

  @override
  String get projectOptionRename => '이름 바꾸기';

  @override
  String get projectOptionDuplicate => '복제';

  @override
  String get projectOptionExport => '내보내기';

  @override
  String get projectOptionExportSub => 'WAV · MIDI';

  @override
  String get projectOptionDelete => '삭제';

  @override
  String get projectOptionDeleteSub => '되돌릴 수 없어요';

  @override
  String projectUploadedToast(String title) {
    return '$title — 클라우드에 올렸어요';
  }

  @override
  String projectHeaderMeta(int count, String dur, String ago) {
    return '$count개 트랙 · $dur · $ago';
  }

  @override
  String projectDeleteTitle(String title) {
    return '\"$title\" 삭제';
  }

  @override
  String get projectDeleteBody => '로컬 파일이 영구 삭제돼요. 이 작업은 되돌릴 수 없어요.';

  @override
  String get cloudFreeImageHeadline => '아직 클라우드가 없어요';

  @override
  String get cloudFreeImageSub =>
      'Pro 로 전환하면 5GB 클라우드를 받아\n모든 기기에서 작업물을 이어 만들 수 있어요.';

  @override
  String get cloudValueBackupTitle => '영구 보관';

  @override
  String get cloudValueBackupSub => '기기 변경 · 분실에도 안전';

  @override
  String get cloudValueAutoSyncTitle => '자동 이어쓰기';

  @override
  String get cloudValueAutoSyncSub => '다른 기기 로그인만 하면 그대로';

  @override
  String get cloudValueExportTitle => '무제한 내보내기';

  @override
  String get cloudValueExportSub => 'WAV · MIDI · 스템 모두';

  @override
  String cloudUpgradeFootnote(int days, String price) {
    return '$days일 무료 체험 · 이후 $price/월';
  }

  @override
  String get cloudProEmptyTitle => '클라우드가 비어있어요';

  @override
  String get cloudProEmptySub =>
      '내 작업물 탭에서 작업물의 ⋯ 메뉴를 열고\n\"클라우드에 올리기\"를 눌러 보세요.';

  @override
  String get cloudGoToLocalTab => '내 작업물 탭으로 가기';

  @override
  String get cloudGraceTitle => 'Pro 가 만료됐어요';

  @override
  String get cloudGraceBody =>
      '데이터는 그대로 보관돼 있어요. 다운로드는 언제든 가능하고, 재구독하면 동기화가 다시 켜져요.';

  @override
  String get cloudGraceEmpty => '클라우드 보관함이 비어있어요';

  @override
  String get cloudUsageInUse => '사용 중';

  @override
  String get cloudUsageStored => '보관 중';

  @override
  String get cloudUsageReadOnly => '읽기 전용';

  @override
  String cloudUsageCount(int n) {
    return '$n개 작업물 보관 중';
  }

  @override
  String cloudUsageCountStored(int n) {
    return '$n개 작업물';
  }

  @override
  String get cloudCardThisDevice => '이 기기';

  @override
  String get cloudCardDownload => '받기';

  @override
  String cloudOptionsSubtitle(String uploadedAt, String size) {
    return '☁ 클라우드 · $uploadedAt 올림 · $size';
  }

  @override
  String get cloudOptionsDownloadAgain => '내 기기에 다시 받기';

  @override
  String get cloudOptionsDownload => '내 기기에 받기';

  @override
  String settingsCloudPercentUsed(int pct) {
    return '$pct% 사용';
  }

  @override
  String settingsCloudFree(String free) {
    return '$free 여유';
  }

  @override
  String get settingsCloudUsageDetail => '사용량 자세히';

  @override
  String get settingsCloudUsageDetailLink => '사용량 자세히 →';

  @override
  String get syncProgressUpload => '클라우드에 올리는 중';

  @override
  String get syncProgressDownload => '내 기기로 받는 중';

  @override
  String get comingSoonFeature => '기능';

  @override
  String comingSoonToast(String label) {
    return '$label — 준비중입니다';
  }

  @override
  String get proWelcomeTitle => '클라우드가 활성화됐어요';

  @override
  String get proWelcomeBody => '이제 어디서나 작업물을 이어 만들 수 있어요.';

  @override
  String get proWelcomeBadgeLabel => '내 클라우드';

  @override
  String get proWelcomeStep1Prefix => '내 작업물의 ⋯ 메뉴에서 ';

  @override
  String get proWelcomeStep1Bold => '클라우드에 올리기';

  @override
  String get proWelcomeStep2 => '다른 기기에서 로그인 → 클라우드 자동 표시';

  @override
  String get proWelcomeStep3 => '양쪽 어디서든 자유롭게 작업';

  @override
  String get proWelcomeCta => '클라우드 둘러보기';

  @override
  String get recPermDenied => '마이크 권한이 필요합니다. 다시 허용해주세요.';

  @override
  String get recPermPermanentlyDenied => '설정 > 개인정보 > 마이크에서 권한을 켜주세요.';

  @override
  String get recPermRestricted => '이 기기에서는 마이크 사용이 제한되어 있어 녹음할 수 없습니다.';

  @override
  String get recPermChecking => '마이크 권한을 확인 중입니다…';

  @override
  String get recPermRequest => '권한 요청';

  @override
  String get recPermOpenSettings => '설정 열기';

  @override
  String recScreenTitle(String role) {
    return '$role 녹음';
  }

  @override
  String recRecordingTitle(String role) {
    return 'Recording · $role';
  }

  @override
  String get recHumOrSing => '흥얼거리거나 노래해주세요';

  @override
  String get recReadyHint => '준비되면 아래 버튼을 누르세요';

  @override
  String get recTapToStop => '탭하면 녹음 종료';

  @override
  String get recTapToStart => '탭하면 녹음 시작';

  @override
  String get faqTitle => 'FAQ';

  @override
  String get faq1Q => '무료로 어디까지 쓸 수 있나요?';

  @override
  String get faq1A =>
      '녹음 → 분석 → 편집까지 모든 기능을 자유롭게 써 보실 수 있어요. 무료 플랜은 4곡까지 저장되고, 무제한 곡 만들기와 WAV · MIDI · 스템 내보내기는 Pro 구독에서 잠금이 풀려요.';

  @override
  String get faq2Q => '어떤 악기로 변환되나요?';

  @override
  String get faq2A =>
      '피아노 · 신스 · 어쿠스틱 기타 · 일렉 기타 · 베이스 · 드럼 그리고 보컬 원본까지 — 카드 탭으로 즉시 전환할 수 있어요.';

  @override
  String get faq3Q => '내 목소리는 누가 들을 수 있나요?';

  @override
  String get faq3A => '모든 처리는 기기 안에서 이뤄지고, 허밍 분석에 필요한 오디오만 서버로 전송된 뒤 보관되지 않아요.';

  @override
  String get faq4Q => '구독을 해지하면 만든 곡은 어떻게 되나요?';

  @override
  String get faq4A =>
      '만든 곡은 이 기기에 그대로 남아 편집할 수 있어요. 새로운 내보내기와 무제한 곡 만들기는 일시 정지되고, 다시 구독하면 즉시 복원됩니다.';

  @override
  String get faq5Q => '환불은 가능한가요?';

  @override
  String get faq5A => '결제는 앱 마켓 정책을 따릅니다. 결제 페이지에서 직접 요청해 주세요.';

  @override
  String get contactTitle => '문의하기';

  @override
  String get contactHeadline => '무엇을 도와드릴까요?';

  @override
  String get contactSub => '대부분의 답변은 FAQ 에 있어요. 그 외엔 아래로 알려주세요.';

  @override
  String get contactEmail => '이메일';

  @override
  String get contactBug => '버그 신고';

  @override
  String get contactBugSub => '재현 단계와 함께 적어주시면 큰 도움이 돼요';

  @override
  String get contactFeature => '기능 제안';

  @override
  String get contactFeatureSub => '이런 기능이 있었으면 좋겠어요';

  @override
  String get termsTitle => '서비스 약관';

  @override
  String get privacyTitle => '개인정보처리방침';

  @override
  String get refundScreenTitle => '환불 정책';

  @override
  String legalEffectiveDate(String date) {
    return '시행일: $date';
  }

  @override
  String legalLastUpdated(String date) {
    return '최종개정: $date';
  }

  @override
  String get cloudDownloadTitle => '클라우드에서 가져오기';

  @override
  String get cloudDownloadBanner =>
      '구독이 만료된 동안엔 새 업로드 / 동기화는 잠금돼요. 이전 작업물은 그대로 두고 언제든 다운로드하거나 삭제할 수 있어요.';

  @override
  String get cloudDownloadCta => '받기';

  @override
  String get cloudDownloadActionLabel => '다운로드';

  @override
  String get cloudRenameLabel => '클라우드 이름 바꾸기';

  @override
  String get editHeaderDone => '완료';

  @override
  String get editTrackInfoLabel => '트랙 정보';

  @override
  String get editConverting => '변환 중…';

  @override
  String editRecLabelRecord(String role) {
    return '$role 녹음';
  }

  @override
  String editRecLabelReRecord(String role) {
    return '$role 다시 녹음';
  }

  @override
  String get editMicPermNeededTitle => '마이크 권한이 필요해요';

  @override
  String get editMicPermNeededBody =>
      'iPad 설정 → 개인정보 보호 → 마이크에서 HumTrack 을 허용해 주세요.';

  @override
  String get editMicPermLabel => '마이크 권한이 필요합니다';

  @override
  String get editOpenSettings => '설정 열기';

  @override
  String get editPlayNoActiveTrack => '활성 트랙이 없습니다(사이드바 탭)';

  @override
  String get editPlayRecordFirst => '먼저 녹음하세요';

  @override
  String editPlayFailed(String err) {
    return '재생 실패: $err';
  }

  @override
  String get editOriginalPlayFailed => '원본 재생 실패';

  @override
  String get editSplitNotPossible => '현재 위치에서는 분할할 수 없음';

  @override
  String editTrackDeleteTitle(String role) {
    return '$role 트랙 삭제';
  }

  @override
  String get editTrackDeleteBody => '녹음과 노트가 모두 삭제됩니다.';

  @override
  String get editChunkVolumeTitle => '청크 볼륨';

  @override
  String get editNoteVolumeTitle => '노트 볼륨';

  @override
  String get editTransportOriginal => '원본';

  @override
  String get editSaveSaving => '저장 중...';

  @override
  String get editSaveJust => '방금 저장됨';

  @override
  String editSaveAt(String time) {
    return '$time 저장됨';
  }

  @override
  String get ctxActionPitch => '음정';

  @override
  String get ctxActionChord => '코드';

  @override
  String get ctxActionUnchord => '코드 해제';

  @override
  String get ctxActionVolume => '볼륨';

  @override
  String get ctxActionDelete => '삭제';

  @override
  String get ctxActionSplit => '분할';

  @override
  String get ctxActionCopy => '복사';

  @override
  String get ctxActionRerecord => '재녹음';

  @override
  String get ctxActionLoop => '루프';

  @override
  String get ctxActionUnloop => '루프 해제';

  @override
  String get ctxActionMute => '뮤트';

  @override
  String get ctxActionUnmute => '뮤트 해제';

  @override
  String get ctxActionBassPlace => '저음 배치';

  @override
  String get ctxActionBassUnplace => '배치 해제';

  @override
  String get timelineLoop => '루프';

  @override
  String get timelineRerecord => '재녹음';

  @override
  String get timelineRecordStart => '녹음 시작';

  @override
  String get timelinePitchAssist => '피치 어시스트';

  @override
  String get timelineRecCompleteVocal => '녹음 완료 — 보컬을 사용할까요?';

  @override
  String timelineRecCompleteNotes(int n) {
    return '녹음 완료 — 노트 $n개를 사용할까요?';
  }

  @override
  String get timelineRecCompleteGeneric => '녹음 완료 — 사용할까요?';

  @override
  String get pendingRecTitle => '녹음 완료';

  @override
  String get pendingAnalyzing => '분석 중…';

  @override
  String pendingVocalUseQ(String sec) {
    return '$sec초 보컬을 사용할까요?';
  }

  @override
  String pendingNotesUseQ(String sec, int n) {
    return '$sec초 · 노트 $n개를 사용할까요?';
  }

  @override
  String get pendingPreview => '미리듣기';

  @override
  String get pendingStop => '정지';

  @override
  String get addTrackTitle => '트랙 추가';

  @override
  String get addTrackPiano => '피아노';

  @override
  String get addTrackAcousticGuitar => '어쿠스틱 기타';

  @override
  String get addTrackElectricGuitar => '일렉 기타';

  @override
  String get addTrackSynth => '신스';

  @override
  String get addTrackOrgan => '오르간';

  @override
  String get addTrackStrings => '스트링';

  @override
  String get addTrackBassGuitar => '베이스 기타';

  @override
  String get addTrackSynthBass => '신스 베이스';

  @override
  String get addTrackDrumKit => '드럼 키트';

  @override
  String get addTrackVocal => '원본 보컬';

  @override
  String get addTrackVocalSub => '원본 그대로';

  @override
  String get anchorKeyTitle => '프로젝트 키 정하기';

  @override
  String get anchorKeySub => '이 키로 모든 트랙을 자동 정리합니다. 맞는 키를 골라주세요.';

  @override
  String get anchorKeyTagDetected => '감지됨';

  @override
  String get anchorKeyTagRelative => '상대조';

  @override
  String get anchorKeyTagCandidate => '후보';

  @override
  String get scaleMajor => '장조';

  @override
  String get scaleMinor => '단조';

  @override
  String instrumentPickerTitle(String role) {
    return '악기 선택 · $role';
  }

  @override
  String get instrumentPickerVocalOnly => '원본 보컬 트랙입니다';

  @override
  String get chordModeTitle => '코드 모드';

  @override
  String get chordModeSub => '단음을 자동 화음으로';

  @override
  String get chordModeMono => '단음';

  @override
  String get chordModeChord => '코드';

  @override
  String get keyPickerTitle => '키 선택';

  @override
  String get keyPickerSub => 'Auto = 추천 키 자동 적용';

  @override
  String get keyPickerAuto => 'Auto (추천)';

  @override
  String get keyPickerMainRole => '메인 키 기준 트랙 (전체 트랙이 이 키로)';

  @override
  String get keyPickerMajor => '메이저';

  @override
  String get keyPickerMinor => '마이너';

  @override
  String get keyAuto => 'AUTO';

  @override
  String get keyManual => '수동';

  @override
  String noteWheelTitle(int idx) {
    return '노트 보정 · #$idx';
  }

  @override
  String get noteWheelRecommended => '추천';

  @override
  String get noteWheelOriginal => '원음';

  @override
  String get noteWheelOriginalHint => '원음 = 부른 그대로';

  @override
  String get chordPickerTitle => '코드 변환';

  @override
  String get chordPickerScopeChunk => '청크';

  @override
  String get chordPickerScopeRoot => '루트';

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
    return ' · 키: $label';
  }

  @override
  String get chordPickerNoKey => ' (키 미감지)';

  @override
  String get chordPickerCurrent => ' · 현재 코드';

  @override
  String get chordPickerMono => '원음';

  @override
  String get chordPickerMonoSub => '단음 (코드 해제)';

  @override
  String exportTitle(String title) {
    return '내보내기 · $title';
  }

  @override
  String get exportCloudSaveLabel => '클라우드 저장';

  @override
  String get exportCloudSaveTitle => '프로젝트에 저장';

  @override
  String get exportCloudSaveSub => '클라우드 동기화 · 언제든 재편집';

  @override
  String get exportMidiTitle => 'MIDI 내보내기';

  @override
  String get exportMidiSub => '.mid';

  @override
  String get exportAudioTitle => '오디오 내보내기';

  @override
  String get exportAudioSub => '.wav · 믹스 렌더';

  @override
  String get exportShareLabel => '공유';

  @override
  String get exportShareSub => '링크 · Instagram · TikTok';

  @override
  String exportFailed(String err) {
    return '내보내기 실패: $err';
  }

  @override
  String get metronomeTitle => '메트로놈';

  @override
  String get metronomeOn => '메트로놈 켜기';

  @override
  String get metronomeOff => '메트로놈 끄기';

  @override
  String get metronomeNote =>
      'BPM 은 프로젝트 전체에 적용돼요. 박자 보정 카드의 그리드도 이 BPM 을 기준으로 정렬합니다.';

  @override
  String metronomeBeatSec(String sec) {
    return '1박 = $sec초';
  }

  @override
  String get tempoVerySlow => '느린 발라드';

  @override
  String get tempoBallad => '보통 발라드';

  @override
  String get tempoMidPop => '팝/미디엄';

  @override
  String get tempoDance => '댄스/업비트';

  @override
  String get tempoFast => '빠른 곡';

  @override
  String get tempoVeryFast => '매우 빠름';

  @override
  String get quantizeTitle => '박자 보정';

  @override
  String get quantizeBpmHint => 'BPM 은 전체 프로젝트 설정이라 트랜스포트의 메트로놈 버튼에서 조정해요.';

  @override
  String get quantizeGridLabel => '박자 단위';

  @override
  String quantizeGridDetail(int n) {
    return '1박을 $n등분';
  }

  @override
  String get quantizeStrength => '강도';

  @override
  String get quantizeStrengthMin => '0%: 원본 그대로';

  @override
  String get quantizeStrengthMax => '100%: 완벽 정렬';

  @override
  String get quantizeFooter =>
      '여러 트랙의 박자가 미세하게 어긋날 때 같은 BPM/박자 단위로 맞추면 자동으로 동기화돼요.';

  @override
  String get quantizeOff => 'off';

  @override
  String quantizeSummary(int grid, int pct, int bpm) {
    return '1/$grid · $pct% · BPM $bpm';
  }

  @override
  String get cardInstrumentLabel => 'INSTRUMENT';

  @override
  String get cardInstrumentFallback => '악기';

  @override
  String get helpInstrumentBody =>
      '이 트랙을 어떤 악기 소리로 재생할지 선택해요. 분석된 음정에 SoundFont 악기 음색을 입혀 들려줘요.';

  @override
  String get cardKeyLabel => 'KEY';

  @override
  String get helpKeyBody =>
      '곡의 으뜸음(C, D…)과 모드(메이저/마이너)예요. AUTO = 분석이 자동 추정한 키. 카드를 탭하면 수동으로 바꿀 수 있어요. 신뢰도 = 추정이 얼마나 확실한지 (0~1).';

  @override
  String get keyAnalysisPending => '녹음 후 분석';

  @override
  String keyConfidence(String conf, String tier) {
    return '신뢰도 $conf$tier';
  }

  @override
  String get cardAssistLabel => '피치 어시스트';

  @override
  String get helpAssistBody =>
      '키 밖으로 살짝 빗나간 음을 가장 가까운 in-key 음으로 자동 보정해 줘요. \"보정됨\" 숫자 = 실제로 끌어당겨진 노트 개수.';

  @override
  String get assistCorrected => '보정됨';

  @override
  String get assistDesc => '키 밖 음 자동 정리';

  @override
  String get cardQuantizeLabel => '박자 보정';

  @override
  String get helpQuantizeBody =>
      '여러 트랙의 박자가 미세하게 어긋날 때 같은 BPM/박자 단위로 맞추면 자동으로 동기화돼요. 원본 timing 은 그대로 보존돼, 토글을 꺼면 원래대로 돌아옵니다.';

  @override
  String get conflictTitle => '양쪽 모두 변경됐어요';

  @override
  String conflictSub(String title) {
    return '$title · 내 작업물과 클라우드에서 모두 수정됐어요';
  }

  @override
  String get conflictLocalHeader => '📱 내 작업물 (이 기기)';

  @override
  String get conflictCloudHeader => '☁ 클라우드 (다른 곳)';

  @override
  String conflictTrackInfo(int count, String size) {
    return '$count트랙 · $size';
  }

  @override
  String get conflictKeepBoth => '둘 다 보관 (사본으로)';

  @override
  String get conflictBadgeRecommended => '추천';

  @override
  String get conflictOverwriteCloud => '이 기기 버전을 클라우드에 덮어쓰기';

  @override
  String get conflictPullFromCloud => '클라우드 버전을 이 기기에 가져오기';

  @override
  String get authErrDisabled => 'Auth 비활성 (Supabase 키 미설정)';

  @override
  String get authErrIdentityBlockedGeneric =>
      '이미 다른 방법으로 가입된 이메일이에요.\n처음 가입했던 방법으로 로그인해 주세요.';

  @override
  String authErrIdentityBlockedSpecific(String providers) {
    return '이미 $providers 로 가입된 이메일이에요.\n$providers 로 로그인해 주세요.';
  }

  @override
  String get authErrGoogleNoIdToken =>
      'Google: idToken 누락 (serverClientId/iOS client 미스매치 가능)';

  @override
  String authErrAppleCode(String code, String message) {
    return 'Apple $code: $message';
  }

  @override
  String authErrGeneric(String provider, String raw) {
    return '$provider: $raw';
  }

  @override
  String get authProviderKakao => '카카오';

  @override
  String get authProviderNaver => '네이버';

  @override
  String get accountErrNoSession => '로그인 세션이 없어요. 다시 시도해 주세요.';

  @override
  String accountErrServerDelete(int status, String detail) {
    return '서버 삭제 실패 ($status)$detail';
  }

  @override
  String get payTitle => 'HumTrack Pro';

  @override
  String payBenefits(int n) {
    return '무제한 곡 만들기 (무료 플랜은 $n곡까지) · WAV / MIDI / 스템 내보내기.';
  }

  @override
  String payLapsedTrial(String date) {
    return '무료 체험이 $date에 끝났어요. 계속 쓰려면 구독이 필요해요.';
  }

  @override
  String payLapsedSub(String date) {
    return '구독이 $date에 만료됐어요. 다시 구독하면 바로 이어서 쓸 수 있어요.';
  }

  @override
  String get payPlanYearly => '연간';

  @override
  String get payPlanMonthly => '월간';

  @override
  String payPerMonthEquiv(String price) {
    return '월 $price 꼴';
  }

  @override
  String get payBilledMonthly => '매월 결제';

  @override
  String get payPeriodYear => '년';

  @override
  String get payPeriodMonth => '월';

  @override
  String payPerPeriod(String period) {
    return ' / $period';
  }

  @override
  String payDisclosureTrial(int days, String price, String period) {
    return '신규 구독자에 한해 $days일 무료 체험 후 $period $price 결제. 해지 전까지 자동 갱신되며, 갱신 24시간 전까지 설정에서 언제든 해지할 수 있어요.';
  }

  @override
  String payDisclosureNoTrial(String price, String period) {
    return '$period $price 결제. 해지 전까지 자동 갱신되며, 갱신 24시간 전까지 설정에서 언제든 해지할 수 있어요.';
  }

  @override
  String get paySubscribe => '구독하기';

  @override
  String get payPendingButton => '승인 대기 중…';

  @override
  String get payDesktopInfo =>
      '휴대폰 HumTrack 앱에서 Pro를 구독한 뒤 같은 계정으로 로그인해 주세요. 이 프로그램에서는 결제하지 않으며, 서버에서 계정의 구독 상태를 확인합니다.';

  @override
  String get payDesktopRefresh => '계정 Pro 상태 확인';

  @override
  String get payRestore => '구매 복원';

  @override
  String get payStoreUnavailable => '스토어를 사용할 수 없어요';

  @override
  String get payStoreUnavailableDevice => '이 기기에서는 스토어를 사용할 수 없어요.';

  @override
  String get payAccountProOnly =>
      '이 버전에서는 앱 안에서 구독할 수 없어요. App Store나 Google Play에서 구독한 계정으로 로그인하면 Pro가 자동으로 적용돼요.';

  @override
  String get payPurchaseFailed => '구매를 완료하지 못했어요. 다시 시도해 주세요.';

  @override
  String get payPendingApproval => '승인 대기 중이에요. 스토어에서 결제가 확인되면 Pro 가 활성화돼요.';

  @override
  String get payVerifyFailed =>
      '결제가 확인됐어요 — Pro 를 활성화하는 중입니다. 반영되지 않으면 \'구매 복원\'을 눌러 주세요.';

  @override
  String get paySignInRequired => '구독하려면 로그인해 주세요.';

  @override
  String get payRestoreDone => 'Pro 가 복원됐어요. 다시 오신 걸 환영해요!';

  @override
  String get payRestoreAlready => '이미 Pro 를 이용 중이에요.';

  @override
  String get payRestoreEmpty => '이 계정에 활성 구독이 없어요. 구독한 계정으로 로그인했는지 확인해 주세요.';

  @override
  String get payRestoreError => '구매를 복원하지 못했어요. 연결을 확인하고 다시 시도해 주세요.';

  @override
  String get acctTitle => '마이 페이지';

  @override
  String get acctSignedIn => '로그인됨';

  @override
  String acctSignedInWith(String provider) {
    return '로그인됨 · $provider';
  }

  @override
  String get acctProActive => 'HumTrack Pro · 이용 중';

  @override
  String get acctProBenefits => '무제한 곡 · WAV / MIDI / 스템 내보내기';

  @override
  String acctProUntil(String date) {
    return '$date까지';
  }

  @override
  String get acctUpgrade => 'Pro 로 업그레이드';

  @override
  String get acctSignOut => '로그아웃';

  @override
  String get acctSignInTitle => 'HumTrack 에 로그인';

  @override
  String get acctSignInSub => 'Pro 구독과 구매 복원에 로그인이 필요해요.';

  @override
  String get acctSignInWithEmail => '이메일로 로그인';

  @override
  String get acctEmailHint => '이메일';

  @override
  String get acctPasswordHint => '비밀번호';

  @override
  String get acctEnterEmailPassword => '이메일과 비밀번호를 입력해 주세요.';

  @override
  String get acctSigningIn => '로그인 중…';

  @override
  String get acctSignIn => '로그인';

  @override
  String get acctDeleteNotSignedIn => '로그인되어 있지 않아요.';

  @override
  String acctDeleteRejected(int code) {
    return '탈퇴 실패 ($code)';
  }

  @override
  String get acctDeleteNetwork => '네트워크 오류예요. 연결을 확인하고 다시 시도해 주세요.';

  @override
  String get authNotConfigured => '이 빌드에는 로그인이 설정되어 있지 않아요.';

  @override
  String get authFailedGeneric => '로그인에 실패했어요. 다시 시도해 주세요.';

  @override
  String get authUnavailable => '지금은 로그인을 사용할 수 없어요.';

  @override
  String get authGoogleNoIdToken =>
      'Google 로그인에서 ID 토큰을 받지 못했어요. 다시 시도하거나 Apple 로그인을 이용해 주세요.';

  @override
  String authAppleFailed(String code, String message) {
    return 'Apple 로그인 실패 ($code). $message';
  }

  @override
  String authProviderFailed(String provider) {
    return '$provider 로그인에 실패했어요. 다시 시도해 주세요.';
  }

  @override
  String get authSessionExpired => '세션이 만료됐어요. 다시 로그인해 주세요.';

  @override
  String get ltCardMore => '더 보기';

  @override
  String get ltSettingsDeleteAccount => '회원 탈퇴';

  @override
  String get ltSettingsDeleteAccountConfirmTitle => '회원 탈퇴할까요?';

  @override
  String get ltSettingsDeleteAccountConfirmBody =>
      '계정과 모든 데이터가 영구적으로 삭제돼요. 되돌릴 수 없어요.';

  @override
  String ltSettingsDeleteAccountFailed(String err) {
    return '탈퇴 실패: $err';
  }

  @override
  String get ltSettingsDeleteAccountPending =>
      '탈퇴 요청을 접수했어요. 로그아웃되며 서버 데이터 삭제는 계속 진행됩니다. 이 기기에 저장한 곡은 그대로 남아요.';

  @override
  String get ltSettingsDeleteAccountDone => '회원 탈퇴가 완료됐어요.';

  @override
  String ltExportTitle(String title) {
    return '\"$title\" 내보내기';
  }

  @override
  String ltExportMeta(int count, int bars, int bpm) {
    return '섹션 $count개 · $bars마디 · $bpm BPM';
  }

  @override
  String get ltExportMidiTitle => 'MIDI 파일';

  @override
  String get ltExportMidiSub => '전체 곡 · 피아노 · 베이스 · 드럼 (ch10)';

  @override
  String get ltExportWavTitle => '오디오 (WAV)';

  @override
  String get ltExportWavSub => '믹스된 전체 곡';

  @override
  String get ltExportStemsTitle => '스템';

  @override
  String get ltExportStemsSub => '트랙별 WAV 분리';

  @override
  String get ltExportNewVariation => '다른 변주로';

  @override
  String get ltExportNewVariationSub => '확률·세기 변화를 새로 뽑습니다 (되돌리기 가능)';

  @override
  String get ltExportNewVariationDone => '새 변주를 만들었습니다';

  @override
  String get ltExportMidiAllNotes => 'MIDI: 확률 무시하고 모든 노트 포함';

  @override
  String get ltExportShareTitle => '공유';

  @override
  String get ltExportShareSub => '다른 앱으로 보내기';

  @override
  String get ltExportScopeLabel => '내보낼 범위';

  @override
  String get ltExportScopeAll => '전체 곡';

  @override
  String ltExportSaved(String filename) {
    return '$filename 저장됨';
  }

  @override
  String ltExportVocalSkipped(int count) {
    return '이전 형식 보컬 $count개는 믹스에 포함되지 않았어요';
  }

  @override
  String get ltExportFailed => '파일 내보내기에 실패했어요.';

  @override
  String get ltExportFooter =>
      '섹션은 순서대로(반복 포함) 렌더링됩니다. MIDI는 모든 DAW 에서 열립니다. WAV·스템은 사운드폰트로 렌더된 오디오입니다.';

  @override
  String get ltSettingsTitle => '설정';

  @override
  String get ltSettingsMetronome => '메트로놈 클릭';

  @override
  String get ltSettingsMetronomeSub => '녹음 중 클릭음 재생';

  @override
  String get ltSettingsHaptics => '햅틱';

  @override
  String get ltSettingsHapticsSub => '패드 탭 시 진동';

  @override
  String get ltSettingsAnalytics => '익명 사용 통계';

  @override
  String get ltSettingsAnalyticsSub => '제품 개선용 Clarity·Firebase 분석 허용';

  @override
  String get ltSettingsVocalSync => '보컬 싱크';

  @override
  String get ltSettingsVocalSyncSub => '녹음이 늦으면 늘리고, 빠르면 줄여요';

  @override
  String get ltSettingsAbout => '정보';

  @override
  String get ltSettingsAboutSub => 'HumTrack · v0.4';

  @override
  String get ltSettingsLegalSection => '약관 및 정책';

  @override
  String get ltSettingsOpenSource => '오픈소스 라이선스';

  @override
  String get ltSettingsContact => '문의하기';

  @override
  String get ltSongsTagline => '탭으로 만드는 비트';

  @override
  String get ltSongsNewSong => '새 곡';

  @override
  String get ltSongsNewCard => '새 루프 만들기';

  @override
  String ltSongCardMeta(String key, String scale, int bpm, int bars) {
    return '$key $scale · $bpm BPM · $bars마디';
  }

  @override
  String get ltScalePenta => '펜타토닉';

  @override
  String get ltScaleDorian => '도리안';

  @override
  String get ltKeySheetTitle => '키 & 스케일';

  @override
  String get ltKeyRoot => '루트';

  @override
  String get ltKeyScale => '스케일';

  @override
  String get ltKeyHint => '키에 맞는 음만 패드에 나와요 — 틀린 음을 누를 일이 없어요.';

  @override
  String get ltMixerTitle => '믹서';

  @override
  String ltInstrumentSheetTitle(String track) {
    return '$track 악기';
  }

  @override
  String get ltInstrumentFavorites => '즐겨찾기';

  @override
  String get ltInstrumentFavoriteAdd => '즐겨찾기에 추가';

  @override
  String get ltInstrumentFavoriteRemove => '즐겨찾기에서 제거';

  @override
  String get ltInstrumentCloudSounds => '클라우드 사운드';

  @override
  String get ltTransportCountIn => '카운트인';

  @override
  String get ltTransportLoopAlwaysOn => '루프 (항상 켜짐)';

  @override
  String get ltTransportClearTrack => '트랙 비우기';

  @override
  String get ltTransportSwing => '스윙';

  @override
  String get ltTransportSetBpm => 'BPM 설정';

  @override
  String get ltSectionsLabel => '곡';

  @override
  String get ltSectionPlaySong => '곡 재생';

  @override
  String get ltSectionStopSong => '곡 정지';

  @override
  String get ltArrangeAddTrack => '트랙';

  @override
  String get ltEditorBack => '뒤로';

  @override
  String get ltEditorUndo => '실행 취소';

  @override
  String get ltEditorRedo => '다시 실행';

  @override
  String get ltEditorSaved => '저장됨';

  @override
  String get ltEditorUnsaved => '저장 안 됨';

  @override
  String ltEditorSectionMenuTitle(String name) {
    return '섹션 $name';
  }

  @override
  String get ltEditorMoveLeft => '왼쪽으로 이동';

  @override
  String get ltEditorMoveRight => '오른쪽으로 이동';

  @override
  String get ltEditorTrackCleared => '트랙을 비웠어요';

  @override
  String get ltEditorLaneFull => '레인이 가득 찼어요 — 새 테이크는 맨 앞에서 겹쳐 시작해요';

  @override
  String get ltEditorSoundDownloadFailed => '사운드를 받지 못했어요 — 연결을 확인해주세요';

  @override
  String ltEditorSoundDownloadAsk(String name) {
    return '이 곳에 쓰인 사운드 $name을(를) 받을까요? 받기 전에는 기본 악기로 들려요.';
  }

  @override
  String ltEditorSoundDownloadAskSized(String name, String size) {
    return '이 곳에 쓰인 사운드 $name을(를) 받을까요? $size 이며, 받기 전에는 기본 악기로 들려요.';
  }

  @override
  String get ltEditorSoundDownloadNow => '받기';

  @override
  String get ltEditorSoundReady => '악기 준비 완료';

  @override
  String get ltEditorAutotuneTitle => '오토튠';

  @override
  String ltEditorAutotuneSub(String key, String scale) {
    return '$key $scale 에 맞춰 음정을 잡아줘요. 원본 테이크는 그대로 남아요.';
  }

  @override
  String get ltEditorAutotuneNatural => '자연스럽게';

  @override
  String get ltEditorAutotuneNaturalSub => '살짝만 보정해서 원래 느낌을 살려요';

  @override
  String get ltEditorAutotuneStrong => '강하게';

  @override
  String get ltEditorAutotuneStrongSub => '딱 붙는 그 소리';

  @override
  String get ltEditorAutotuneFailed => '오토튠은 연결이 필요해요';

  @override
  String ltEditorAutotuneProgress(int done, int total) {
    return '테이크 $done/$total 보정 중';
  }

  @override
  String ltEditorHumAdded(int count) {
    return '허밍에서 노트 $count개를 넣었어요';
  }

  @override
  String get ltEditorHumErrTooLong => '녹음이 너무 길어요';

  @override
  String get ltEditorHumErrBusy => '서버가 혼잡해요. 잠시 후 다시 시도해주세요';

  @override
  String get ltEditorHumErrWaking => '서버에 연결하지 못했어요. 인터넷 연결을 확인하고 다시 시도해주세요.';

  @override
  String get ltEditorHumErrGeneric => '허밍을 변환하지 못했어요';

  @override
  String get ltEditorHumErrNoNotes => '노트를 찾지 못했어요 — 조금 더 크게 불러보세요';

  @override
  String get ltEditorModePads => '패드';

  @override
  String get ltEditorModeGrid => '그리드';

  @override
  String get ltEditorPowerChord => '파워';

  @override
  String get ltEditorOctaveDown => '옥타브 내리기';

  @override
  String get ltEditorOctaveUp => '옥타브 올리기';

  @override
  String get ltEditorHumToMidi => '허밍 to MIDI';

  @override
  String get ltEditorHintGridDrums => '셀을 탭해서 켜고 끄기';

  @override
  String get ltEditorHintGridPitched => '입력 · 영역 선택 · 복사/붙여넣기';

  @override
  String get ltEditorHintGridPhone => '탭: 노트 추가 · 노트 탭: 선택 · 빈 곳 끌기: 여러 개 선택';

  @override
  String get ltEditorHintPads => '녹음을 켠 상태에서 연주';

  @override
  String get ltDrumBeatGrid => '비트 그리드';

  @override
  String ltDrumGridMeta(int bars) {
    return '$bars마디 · 4/4';
  }

  @override
  String ltDrumGridMetaEditable(int bars) {
    return '$bars마디 · 4/4 · 탭해서 편집';
  }

  @override
  String get ltDrumHihat => '하이햇';

  @override
  String get ltDrumSnare => '스네어';

  @override
  String get ltDrumKick => '킥';

  @override
  String get ltDrumShaker => '셰이커';

  @override
  String get ltDrumTambourine => '탬버린';

  @override
  String get ltDrumClap => '클랩';

  @override
  String get ltDrumCowbell => '카우벨';

  @override
  String get ltDrumMaracas => '마라카스';

  @override
  String get ltDrumClaves => '클라베스';

  @override
  String get ltDrumRimshot => '림샷';

  @override
  String get ltDrumWoodblockHi => '우드블럭+';

  @override
  String get ltDrumWoodblockLo => '우드블럭−';

  @override
  String get ltDrumRide => '라이드';

  @override
  String get ltDrumCrash => '크래시';

  @override
  String get ltDrumTriangle => '트라이앵글';

  @override
  String get ltFillPadSound => '패드 사운드';

  @override
  String ltPadsDegree(int n) {
    return '$n도';
  }

  @override
  String ltHumModalTitle(String track) {
    return '허밍 to MIDI · $track';
  }

  @override
  String get ltHumCountIn => '준비하세요 — 박자에 맞춰 흥얼거려요.';

  @override
  String get ltHumListen => '떠오르는 멜로디를 흥얼거려요 — 키와 박자에 맞춰 정리해드려요.';

  @override
  String get ltHumConverting => '노트로 변환 중…';

  @override
  String get ltHumDone => '완료! 노트를 넣었어요.';

  @override
  String get ltHumConvert => '변환';

  @override
  String get ltHumConversionFailed => '허밍을 변환하지 못했어요';

  @override
  String get ltHumRecordingKept => '녹음은 이 창에 남아 있어요. 같은 녹음으로 다시 시도할 수 있어요.';

  @override
  String get ltHumRetryRecording => '같은 녹음으로 다시 시도';

  @override
  String get ltHumDiscardRecording => '녹음 버리고 닫기';

  @override
  String get ltHumDiscardTitle => '이 녹음을 버릴까요?';

  @override
  String get ltHumDiscardBody => '이 녹음을 버리면 같은 녹음으로 다시 시도할 수 없어요.';

  @override
  String get ltHumKeepRecording => '녹음 유지하기';

  @override
  String get ltRecErrUnavailable => '녹음을 시작할 수 없어요';

  @override
  String get ltRecErrNoCodec => '이 기기에서 쓸 수 있는 녹음 형식이 없어요';

  @override
  String get ltRecErrInterrupted => '녹음이 중단됐어요 — 다시 시도해주세요';

  @override
  String get ltRecErrNoAudio => '녹음된 소리가 없어요';

  @override
  String get ltRecErrFailed => '녹음에 실패했어요';

  @override
  String get ltRecErrTooShort => '녹음이 너무 짧아요';

  @override
  String get ltRecErrTooQuiet => '소리가 너무 작아요';

  @override
  String get ltRecSaveFailed => '녹음을 저장하지 못했어요';

  @override
  String get ltVocalRecTitle => '보컬 녹음';

  @override
  String get ltVocalRecCountInNoHeadset =>
      '이어폰이 없어요 — 루프가 마이크에 들어가지 않게 무음으로 녹음해요.';

  @override
  String get ltVocalRecCountIn => '준비하세요 — 루프에 맞춰 불러주세요.';

  @override
  String get ltVocalRecListenMuted => '한 루프 녹음 중 — 기기 소리는 꺼져 있어요.';

  @override
  String get ltVocalRecListen => '한 루프 녹음 중 — 같이 불러주세요.';

  @override
  String get ltVocalRecDone => '완료! 보컬을 녹음했어요.';

  @override
  String get ltVocalLiveAutotune => '실시간 오토튠';

  @override
  String get ltVocalLiveAutotuneOn => '실시간 오토튠 ON';

  @override
  String get ltVocalRecorded => '녹음됨';

  @override
  String get ltVocalTapToRecord => '탭해서 녹음';

  @override
  String get ltVocalRecOverSong => '곡 전체 녹음';

  @override
  String get ltVocalReRecOverSong => '곡 전체 다시 녹음';

  @override
  String get ltVocalClearSongTake => '곡 보컬 지우기';

  @override
  String get ltVocalEdit => '편집';

  @override
  String get ltVocalClear => '지우기';

  @override
  String get ltVocalEditorTitle => '보컬 편집기';

  @override
  String ltVocalEditorMeta(int takes, int bpm, int bars) {
    return '테이크 $takes개 · $bpm BPM · $bars마디';
  }

  @override
  String get ltVocalEditorNoTake => '편집할 테이크가 없어요';

  @override
  String ltVocalEditorTake(int n) {
    return '테이크 $n';
  }

  @override
  String ltVocalEditorFxCount(int n) {
    return 'FX $n';
  }

  @override
  String get ltVocalEditorDragHint => '드래그해서 구간 선택';

  @override
  String get ltVocalEditorDragSet => '구간 선택됨 · 자르기 탭';

  @override
  String get ltVocalEditorTrimmed => '잘림';

  @override
  String ltVocalEditorFadeInReadout(int ms) {
    return '인 ${ms}ms';
  }

  @override
  String ltVocalEditorFadeOutReadout(int ms) {
    return '아웃 ${ms}ms';
  }

  @override
  String get ltVocalEditorEditGroup => '편집';

  @override
  String get ltVocalEditorEffectsGroup => '이펙트';

  @override
  String get ltVocalEditorReset => '편집값 초기화';

  @override
  String get ltVocalEditorServerTag => '서버';

  @override
  String get ltVocalEditorTrim => '자르기';

  @override
  String ltVocalEditorFadeIn(int ms) {
    return '페이드 인 $ms';
  }

  @override
  String ltVocalEditorFadeOut(int ms) {
    return '페이드 아웃 $ms';
  }

  @override
  String get ltVocalEditorGainDown => '게인 −';

  @override
  String get ltVocalEditorGainUp => '게인 +';

  @override
  String get ltVocalEditorNormalize => '노멀라이즈';

  @override
  String get ltVocalEditorProcessFailed => '사운드 가공에 실패했어요';

  @override
  String get ltVocalEditorPreview => '미리듣기 (편집본)';

  @override
  String get ltVocalEditorEarlier => '앞으로 당기기';

  @override
  String get ltVocalEditorLater => '뒤로 밀기';

  @override
  String ltVocalEditorStep(int n) {
    return '스텝 $n';
  }

  @override
  String get ltVocalEditorDeleteTake => '테이크 삭제';

  @override
  String ltVocalEditorFxProcessing(String fx) {
    return '$fx 처리 중…';
  }

  @override
  String ltVocalEditorFxChainItem(int index, String fx) {
    return '$index. $fx';
  }

  @override
  String get ltFxEq => 'EQ';

  @override
  String get ltFxReverb => '리버브';

  @override
  String get ltFxComp => '컴프';

  @override
  String get ltFxDelay => '딜레이';

  @override
  String get ltFxStretch => '속도';

  @override
  String get ltFxPitch => '피치';

  @override
  String get ltFxSlower => '느리게';

  @override
  String get ltFxFaster => '빠르게';

  @override
  String get ltFxPitchUp => '피치 +2';

  @override
  String get ltFxPitchDown => '피치 −2';

  @override
  String get ltSongSaveFailed =>
      '변경 사항을 저장하지 못했어요. 기기의 저장 공간을 확인하고 다시 시도해 주세요.';

  @override
  String get ltLibraryRecovered =>
      '곡 목록 파일을 읽지 못해 마지막으로 저장된 백업에서 되살렸어요. 최근 몇 초의 변경은 빠졌을 수 있어요.';

  @override
  String get ltLibrarySkipped =>
      '일부 곡을 읽지 못해 목록에서 뺐어요. 원본 파일은 지우지 않고 따로 보관했어요.';

  @override
  String get ltLibraryUnreadable =>
      '곡 목록 파일을 읽지 못했어요. 파일은 그대로 두었고, 녹음 파일 정리도 멈췄어요.';

  @override
  String get ltLibraryNewer =>
      '더 새 버전의 HumTrack이 저장한 곡 목록이에요. 볼 수는 있지만 이 버전에서는 저장하지 않아요. 앱을 업데이트해 주세요.';

  @override
  String ltLibraryFolder(String path) {
    return '저장 위치: $path';
  }

  @override
  String get ltCloudMenu => '클라우드에 백업';

  @override
  String get ltCloudTitle => '클라우드 백업';

  @override
  String get ltCloudSettingsSub => '곡을 직접 올리고, 다른 기기에서 새 곡으로 받아요';

  @override
  String get ltCloudBackupTitle => '클라우드에 백업';

  @override
  String get ltCloudBackupBody =>
      '이 곡의 노트·악기·구성을 내 계정 클라우드에 올려요. 자동으로 올라가지 않고, 누를 때만 올라가요.';

  @override
  String ltCloudIncludeAudio(int count) {
    return '녹음 $count개도 함께 올리기';
  }

  @override
  String get ltCloudAudioOn => '녹음 파일이 클라우드에 보관돼요. 클라우드 사본을 지우면 함께 지워져요.';

  @override
  String get ltCloudAudioOff => '녹음은 이 기기에만 남아요. 다른 기기에서 받으면 녹음 자리는 비어 있어요.';

  @override
  String get ltCloudAudioOptOut =>
      '지금 클라우드 사본에는 녹음이 들어 있어요. 녹음 없이 올리면 그 사본이 녹음 없는 사본으로 바뀌고, 클라우드의 이전 녹음은 삭제돼요.';

  @override
  String get ltCloudBackupConfirm => '올리기';

  @override
  String ltCloudBackedUp(String title) {
    return '클라우드에 올렸어요: $title';
  }

  @override
  String ltCloudBackedUpNoAudio(String title) {
    return '녹음 없이 클라우드에 올렸어요: $title';
  }

  @override
  String get ltCloudConflictTitle => '클라우드에 더 최근 사본이 있어요';

  @override
  String get ltCloudConflictBody =>
      '다른 기기에서 이 곡을 그사이에 올렸어요. 어떻게 할까요? 고르기 전에는 아무것도 바뀌지 않아요.';

  @override
  String get ltCloudConflictGone =>
      '이 곡의 클라우드 사본이 다른 기기에서 지워졌거나 다시 만들어졌어요. 어떻게 할까요?';

  @override
  String get ltCloudKeepDevice => '이 기기 것으로 바꾸기';

  @override
  String get ltCloudTakeCloud => '클라우드 것 받기(새 곡)';

  @override
  String get ltCloudKeepBoth => '둘 다 보관';

  @override
  String get ltCloudRestore => '이 기기로 받기';

  @override
  String ltCloudRestored(String title) {
    return '새 곡으로 받았어요: $title';
  }

  @override
  String get ltCloudRestoredNoAudio => '녹음 없이 올린 사본이라 녹음 자리는 비어 있어요.';

  @override
  String get ltCloudDelete => '클라우드에서 삭제';

  @override
  String ltCloudDeleteTitle(String title) {
    return '클라우드에서 ‘$title’ 삭제';
  }

  @override
  String get ltCloudDeleteBody =>
      '클라우드 사본(올린 녹음 포함)만 지워요. 이 기기와 다른 기기에 저장된 곡은 그대로예요. 되돌릴 수 없어요.';

  @override
  String get ltCloudDeleteYes => '삭제';

  @override
  String get ltCloudDeleted => '클라우드 사본을 지웠어요.';

  @override
  String ltCloudUsage(String used, String quota) {
    return '사용량 $used / $quota';
  }

  @override
  String get ltCloudEmpty => '클라우드에 올린 곡이 없어요. 곡 메뉴의 ‘클라우드에 백업’으로 올려 보세요.';

  @override
  String get ltCloudWithAudio => '녹음 포함';

  @override
  String get ltCloudNoAudio => '녹음 제외';

  @override
  String get ltCloudPrivacyNote =>
      '클라우드 사본은 직접 지울 때까지 보관돼요. 구독이 끝나도 받기·삭제는 할 수 있어요.';

  @override
  String get ltCloudUnavailable => '클라우드 백업을 아직 쓸 수 없어요. 아무것도 올리지 않았어요.';

  @override
  String get ltCloudSignIn => '클라우드 백업은 로그인한 뒤 쓸 수 있어요.';

  @override
  String get ltCloudProRequired =>
      '클라우드에 올리기는 Pro에서 쓸 수 있어요. 받기와 삭제는 계속 할 수 있어요.';

  @override
  String get ltCloudQuotaExceeded => '클라우드 용량이 부족해 올리지 않았어요. 기존 사본은 그대로예요.';

  @override
  String get ltCloudDamaged => '받은 파일이 올린 것과 달라 가져오지 않았어요. 아무것도 바뀌지 않았어요.';

  @override
  String get ltCloudAccountChanged =>
      '작업 중에 로그인한 계정이 바뀌어 멈췄어요. 다른 계정에는 아무것도 올리거나 가져오지 않았어요.';

  @override
  String get ltCloudFailed =>
      '연결 문제로 끝내지 못했어요. 기존 곡과 클라우드 사본은 그대로예요. 다시 시도해 주세요.';

  @override
  String get ltCloudGuideTitle => '클라우드 백업은 이렇게 써요';

  @override
  String get ltCloudGuideWhere =>
      '저장 위치: 내 계정의 HumTrack 클라우드에 곡 사본이 보관돼요. 이 기기의 곡은 그대로 남아요.';

  @override
  String get ltCloudGuideUpload =>
      '올리기: 곡 카드의 ⋯ → ‘클라우드에 백업’. Pro가 필요하고, 녹음은 체크했을 때만 함께 올라가요.';

  @override
  String get ltCloudGuideRestore =>
      '받기: 아래 목록에서 ‘이 기기로 받기’를 누르면 새 곡으로 추가돼요. 기존 곡을 덮어쓰지 않아요.';

  @override
  String get ltCloudGuideDelete =>
      '삭제: ‘클라우드에서 삭제’는 클라우드 사본만 지워요. 구독이 끝나도 받기와 삭제는 할 수 있어요.';

  @override
  String get ltCloudSignInAction => '로그인';

  @override
  String get ltCloudProNote =>
      '올리기는 Pro에서 쓸 수 있어요. 이미 올린 사본은 지금도 받거나 지울 수 있어요.';

  @override
  String get ltCloudProAction => 'Pro 보기';

  @override
  String get ltCloudRetry => '다시 시도';

  @override
  String ltCloudLinkedTo(String title) {
    return '이 기기의 ‘$title’과 연결됨';
  }

  @override
  String ltCloudUploading(int percent) {
    return '클라우드에 올리는 중… $percent%';
  }

  @override
  String get ltCloudPreparing => '올릴 파일을 준비하는 중…';

  @override
  String ltCloudLastBackup(String date) {
    return '마지막 백업: $date';
  }

  @override
  String get ltCloudOpen => '보기';

  @override
  String get annTitle => '공지사항';

  @override
  String get annOpenWeb => '웹에서 보기';

  @override
  String get annSettingsSub => '개발 소식과 장애·긴급 안내';

  @override
  String get annKindInfo => '소식';

  @override
  String get annKindImportant => '중요';

  @override
  String get annKindCritical => '긴급';

  @override
  String get annAll => '모두 보기';

  @override
  String annAllWithCount(int count) {
    return '모두 보기 ($count)';
  }

  @override
  String annHomeLink(int count) {
    return '공지사항 $count';
  }

  @override
  String get annUnread => '새 공지';

  @override
  String get annEmpty => '지금 표시할 공지가 없어요.';

  @override
  String get annImageLoading => '이미지를 불러오고 있어요…';

  @override
  String get annImageUnavailable => '이미지를 불러오지 못했어요. 아래 공지 내용은 계속 읽을 수 있어요.';

  @override
  String annStale(String date) {
    return '인터넷에 연결되지 않아 $date에 받은 공지를 보여 드려요. 내용이 바뀌었을 수 있어요.';
  }

  @override
  String get annConfirm => '확인';

  @override
  String get annLater => '나중에';

  @override
  String get ltBackupMake => '백업 파일 만들기';

  @override
  String get ltBackupOpen => '백업 열기';

  @override
  String get ltBackupOpenSub => '다른 기기에서 만든 .humtrack 파일을 새 곡으로 가져와요';

  @override
  String ltBackupMade(String name) {
    return '백업 파일을 만들었어요: $name\n‘내보낸 파일’에서 원하는 폴더에 저장하거나 공유하세요.';
  }

  @override
  String ltBackupMissingTakes(int count) {
    return '녹음 파일 $count개는 이미 없어서 빠졌어요.';
  }

  @override
  String get ltBackupShowFiles => '파일 보기';

  @override
  String get ltSongsImportMidi => 'MIDI 가져오기';

  @override
  String get ltSongsSelect => '작업물 선택';

  @override
  String ltSongsSelected(int count) {
    return '$count개 선택';
  }

  @override
  String get ltSongsSelectAll => '전체 선택';

  @override
  String get ltSongsSelectCancel => '선택 끝내기';

  @override
  String get ltSongsExportPicked => '백업으로 내보내기';

  @override
  String get ltSongsDeletePicked => '삭제';

  @override
  String ltSongsDeletePickedTitle(int count) {
    return '작업물 $count개를 삭제할까요?';
  }

  @override
  String ltSongsExportedPicked(int count) {
    return '백업 파일 $count개를 만들었어요. ‘내보낸 파일’에서 저장하거나 공유하세요.';
  }

  @override
  String get ltCardExport => '내보내기';

  @override
  String get ltBackupFailed => '백업 파일을 만들지 못했어요. 저장 공간을 확인해 주세요. 곡은 그대로예요.';

  @override
  String ltBackupImported(String title) {
    return '백업을 새 곡으로 가져왔어요: $title';
  }

  @override
  String ltBackupImportedMissing(int count) {
    return '원래 기기에서도 없던 녹음 $count개는 빈 자리로 남겼어요(소리 없음).';
  }

  @override
  String get ltBackupNotBackup =>
      'HumTrack 백업 파일(.humtrack)이 아니에요. 아무것도 바꾸지 않았어요.';

  @override
  String get ltBackupNewer => '더 새 버전의 HumTrack에서 만든 백업이에요. 앱을 업데이트한 뒤 열어 주세요.';

  @override
  String get ltBackupUnsafe => '백업 안에 허용되지 않은 파일이 있어 열지 않았어요. 아무것도 바꾸지 않았어요.';

  @override
  String get ltBackupTooLarge => '백업 파일이 너무 커서 열 수 없어요.';

  @override
  String get ltBackupMissingAudio => '곡에 필요한 녹음 파일이 백업에 없어 가져오지 않았어요.';

  @override
  String get ltBackupDamaged => '백업 파일이 손상되어 가져오지 않았어요. 아무것도 바꾸지 않았어요.';

  @override
  String get ltBackupImportFailed =>
      '백업을 가져오지 못했어요. 저장 공간을 확인해 주세요. 기존 곡은 그대로예요.';

  @override
  String get ltExitSaveFailedTitle => '저장하지 못했어요';

  @override
  String get ltExitSaveFailed =>
      '마지막 변경 사항을 저장하지 못해 창을 그대로 두었어요. 저장 공간을 확인한 뒤 다시 저장해 주세요. 편집 내용은 그대로 있어요.';

  @override
  String get ltExitKeepEditing => '계속 편집';

  @override
  String get ltExitRetrySave => '다시 저장';

  @override
  String get ltExitDiscardQuit => '저장하지 않고 종료';

  @override
  String get policyNoticeTitle => '약관 개정 안내';

  @override
  String policyNoticeEffective(String date) {
    return '시행일: $date';
  }

  @override
  String get policyNoticeRead => '내용 보기';

  @override
  String get policyNoticeAcknowledge => '확인했어요';

  @override
  String get policyNoticeBody =>
      '이용약관·개인정보처리방침·환불정책을 개정합니다.\n\nPro 혜택을 실제 제공 기능인 곡 무제한 저장과 WAV·MIDI·스템 내보내기로 정정합니다. 기존에 안내했던 클라우드 동기화·보컬 영구 보관·우선 분석은 제공되지 않았습니다. 혼란을 드려 죄송합니다.\n\n사용 중인 Microsoft Clarity(세션 리플레이·히트맵)와 Sentry(오류·크래시 진단)를 개인정보처리방침에 명시합니다.\n\n작업물은 기기에 저장됩니다. 구독이 만료되어도 저장된 곡은 열람·편집·재생할 수 있습니다. 자세한 내용과 문의 방법은 아래 문서에서 확인해 주세요.';

  @override
  String get ltExportShared => '공유 앱으로 파일을 전달했어요.';

  @override
  String get ltExportShareCancelled => '파일은 생성했지만 공유를 취소했어요.';

  @override
  String get ltExportShareUnconfirmed => '파일을 생성했어요. 공유 완료 여부는 확인할 수 없어요.';

  @override
  String get ltExportShareFailed => '파일은 생성했지만 공유창을 열지 못했어요. 다시 시도해주세요.';

  @override
  String get ltGuidedStart => '허밍으로 시작';

  @override
  String get ltGuidedDirect => '직접 편집하기';

  @override
  String get ltGuidedTitle => '내 목소리로 첫 멜로디';

  @override
  String get ltGuidedHint => '짧게 흥얼거리면 악기 소리로 바꿔드려요.';

  @override
  String get ltGuidedRecord => '멜로디 녹음하기';

  @override
  String get ltGuidedMore => '멜로디 추가 녹음';

  @override
  String get ltGuidedListen => '내 곡 듣기';

  @override
  String get ltGuidedStop => '재생 멈추기';

  @override
  String get ltGuidedSound => '악기 바꾸기';

  @override
  String get ltGuidedSave => '내 곡 저장';

  @override
  String get ltGuidedSaved => '저장했어요. 자세히 편집에서 이어서 만들어보세요.';

  @override
  String get ltGuidedReady => '소리가 준비됐어요. 악기를 바꾸거나 반주와 내 소리를 더해보세요.';

  @override
  String get ltGuidedPrepare =>
      '조용한 곳에서 네 박자 준비 신호 뒤에 멜로디를 흥얼거리고, 다 부르면 \'변환\'을 눌러 멈추세요(최대 20초). 변환에는 인터넷 연결이 필요해요.';

  @override
  String get ltGuidedMelodyReady => '멜로디가 만들어졌어요';

  @override
  String get ltGuidedCompareHint =>
      '내 허밍과 변환된 멜로디를 비교해 들어 보세요. 악기나 키를 바꿔 볼 수도 있어요.';

  @override
  String get ltGuidedMelodyHint => '변환된 멜로디를 들어 보세요. 악기나 키를 바꿔 볼 수도 있어요.';

  @override
  String get ltGuidedPlayTake => '내 허밍';

  @override
  String get ltHumAddTitle => '허밍으로 새 트랙 추가';

  @override
  String get ltHumAddSteps => '1 악기 → 2 허밍 → 3 추가';

  @override
  String get ltHumAddPrepare =>
      '악기를 고르고 멜로디를 흥얼거려 보세요. 녹음하는 동안 지금 곡이 함께 재생돼요(이어폰을 쓰면 더 깨끗해요). 다 부르면 \'변환\'을 누르세요. 변환된 멜로디는 새 트랙으로 추가돼요.';

  @override
  String get ltHumAddInstrument => '새 트랙의 악기';

  @override
  String get ltHumAddRecord => '허밍 녹음하기';

  @override
  String get ltHumAddRecordDesc => '곡에 맞춰 부른 멜로디가 새 트랙이 돼요';

  @override
  String get ltHumAddReady => '새 트랙이 준비됐어요';

  @override
  String get ltHumAddHint => '내 허밍과 비교하거나 곡과 함께 들어 보세요. 마음에 들면 추가하세요.';

  @override
  String get ltHumAddPlaySong => '곡과 함께 듣기';

  @override
  String get ltHumAddRetake => '다시 허밍';

  @override
  String get ltHumAddConfirm => '이 트랙 추가';

  @override
  String get ltGuidedPlayNewKey => '바뀐 키로 듣기';

  @override
  String get ltGuidedPlayMelody => '변환된 멜로디';

  @override
  String get ltGuidedKey => '키 변경';

  @override
  String get ltGuidedMakeSong => '이 멜로디로 곡 만들기';

  @override
  String get ltGuidedVoiceReady => '녹음했어요';

  @override
  String get ltGuidedPlayVoice => '들어보기';

  @override
  String get ltGuidedMakeSongVoice => '이 녹음으로 곡 만들기';

  @override
  String get ltGuidedSteps => '녹음 → 비교 → 곡 만들기';

  @override
  String get ltGuidedRetake => '다시 허밍 녹음하기';

  @override
  String get ltGuidedRetakeHint => '새 변환이 성공할 때까지 지금 멜로디를 유지해요.';

  @override
  String get ltTransportPlay => '재생';

  @override
  String get ltTransportPause => '일시정지';

  @override
  String get ltTransportRecordStart => '녹음 시작';

  @override
  String get ltTransportRecordStop => '녹음 종료';

  @override
  String get ltTransportSettings => '재생 설정';

  @override
  String get ltTransportLoop => '반복 · 구간 듣기';

  @override
  String get ltTransportBars => '마디 수';

  @override
  String get ltTransportTempoUp => '템포 높이기';

  @override
  String get ltTransportTempoDown => '템포 낮추기';

  @override
  String get ltGuidedHumTitle => '허밍으로 멜로디 만들기';

  @override
  String get ltGuidedHumDesc =>
      '흥얼거린 멜로디를 음표로 바꿔요. 악기 소리로 듣고 음을 고칠 수 있어요. 인터넷 연결이 필요해요.';

  @override
  String get ltGuidedVoiceTitle => '목소리 그대로 녹음하기';

  @override
  String get ltGuidedVoiceDesc =>
      '노래나 소리를 녹음 그대로 보컬 트랙에 넣어요. 음표로 바뀌지 않아요(나중에 변환할 수 있어요).';

  @override
  String get ltGuidedVoiceImport => '녹음 파일 불러오기';

  @override
  String get ltSampleTitle => '내 소리 샘플';

  @override
  String get ltSampleHint =>
      '소리를 녹음하거나 WAV 파일을 불러와 원하는 구간만 곡에 넣으세요. PCM16 WAV, 최대 60초·24MB를 지원합니다.';

  @override
  String get ltSampleError => '소리를 처리하지 못했어요. 파일 형식과 저장 공간을 확인하고 다시 시도해 주세요.';

  @override
  String get ltSampleRecord => '소리 녹음';

  @override
  String get ltSampleImport => 'WAV 가져오기';

  @override
  String get ltSampleEmpty => '아직 저장한 샘플이 없어요. 손뼉이나 목소리로 시작해 보세요.';

  @override
  String get ltSampleItem => '샘플';

  @override
  String get ltSampleLoop => '선택 구간 반복 듣기';

  @override
  String get ltSampleSaveCut => '자른 소리 보관';

  @override
  String get ltSampleAdd => '곡에 넣기';

  @override
  String get ltSamplePreview => '선택 구간 듣기';

  @override
  String get ltBackingTitle => '2. 반주를 골라보세요';

  @override
  String get ltBackingHint => '분위기를 고른 뒤 세 후보를 들어보세요. 적용하기 전에는 곡이 바뀌지 않아요.';

  @override
  String get ltBackingCalm => '차분하게';

  @override
  String get ltBackingBounce => '통통 튀게';

  @override
  String get ltBackingDrive => '신나게';

  @override
  String get ltBackingCompare => '후보 A·B·C 비교';

  @override
  String get ltBackingPreview => '미리듣기';

  @override
  String get ltBackingApply => '적용';

  @override
  String get ltBackingApplied => '적용됨';

  @override
  String get ltSongPlan => '곡 구성 보기';

  @override
  String get ltSongPlanTitle => '곡 구성';

  @override
  String get ltSongPlanHint => '구간의 순서와 반복을 정하고, 자동 편곡에서 지킬 트랙을 잠가두세요.';

  @override
  String get ltSongPlanBars => '마디';

  @override
  String get ltSongPlanLocks => '자동 편곡 잠금';

  @override
  String get ltSongPlanLocksHint => '잠근 트랙은 다른 후보를 적용해도 그대로 유지됩니다.';

  @override
  String get ltSongPlanMelody => '내 멜로디';

  @override
  String get ltSongPlanHarmony => '코드';

  @override
  String get ltSongPlanBass => '베이스';

  @override
  String get ltSongPlanDrums => '드럼';

  @override
  String get ltGuidedSample => '내 소리 추가하기';

  @override
  String ltSampleLimit(String seconds) {
    return '곡에 넣을 구간은 $seconds초 이하로 골라주세요. 위치는 직접 편집에서 조정할 수 있어요.';
  }

  @override
  String get ltMelodyReview => '멜로디 확인';

  @override
  String get ltMelodyReviewHint =>
      '변환이 불확실한 음을 먼저 표시했어요. 원음정과 보정음정을 비교하고 필요한 음만 고쳐보세요.';

  @override
  String ltMelodyUncertain(int count) {
    return '확인이 필요한 음 $count개';
  }

  @override
  String get ltMelodyRaw => '원음정 듣기';

  @override
  String get ltMelodyCorrected => '보정음정 듣기';

  @override
  String get ltMelodyOctaveDown => '옥타브 내림';

  @override
  String get ltMelodyOctaveUp => '옥타브 올림';

  @override
  String get ltMelodySplit => '둘로 나누기';

  @override
  String get ltMelodyMerge => '다음 음과 합치기';

  @override
  String ltMelodyConfidence(int percent) {
    return '신뢰도 $percent%';
  }

  @override
  String get ltMelodyNoIssues => '확인이 필요한 음이 없어요.';

  @override
  String get ltMelodyLocked => '내 멜로디 잠금';

  @override
  String get ltMelodyLockedHint => '반주를 바꿔도 이 멜로디는 유지됩니다.';

  @override
  String get ltFirstSongTitle => '첫 곡을 만들어 보세요';

  @override
  String get ltFirstSongHint => '녹음 → 저장\n로그인 없이 무료로 시작해요.';

  @override
  String get ltFilesTitle => '내보낸 파일';

  @override
  String get ltFilesHint =>
      '공유한 파일도 여기에 남습니다. ‘파일에 저장’에서 HumTrack 밖의 저장 위치를 선택하세요.';

  @override
  String get ltFilesIosHint =>
      '공유한 파일도 여기에 남습니다. ‘다시 공유’를 누르고 공유 화면에서 ‘파일에 저장’을 선택하세요.';

  @override
  String get ltFilesEmpty => '아직 내보낸 파일이 없습니다.';

  @override
  String get ltFilesShare => '다시 공유';

  @override
  String get ltFilesSave => '파일에 저장';

  @override
  String get ltFilesSaved => '선택한 위치에 저장했습니다.';

  @override
  String get ltFilesSaveCancelled => '저장을 취소했습니다. 내보낸 파일은 여기에 남아 있습니다.';

  @override
  String get ltFilesActionFailed =>
      '저장하거나 공유하지 못했습니다. 내보낸 파일은 여기에 남아 있으니 다시 시도하세요.';

  @override
  String get ltFilesLoadFailed => '내보낸 파일을 불러오지 못했습니다. 새로고침으로 다시 시도하세요.';

  @override
  String get ltMidiTitle => 'MIDI로 변환';

  @override
  String get ltMidiHint =>
      '한 사람이 부른 멜로디를 악기 트랙으로 만듭니다. 원본 보컬은 그대로 남습니다. 잘라낸 이 클립만 서버로 전송해 분석합니다. 여러 목소리나 반주가 섞이면 정확도가 낮아질 수 있습니다.';

  @override
  String get ltMidiPiano => '피아노';

  @override
  String get ltMidiGuitar => '기타';

  @override
  String get ltMidiSynth => '신스';

  @override
  String get ltMidiConvert => '변환하기';

  @override
  String get ltMidiAnalyzing => '보컬을 분석 중입니다… 안전하게 취소할 수 있습니다.';

  @override
  String get ltMidiInvalidAudio => '이 클립의 오디오를 읽을 수 없습니다. 다른 녹음을 선택하세요.';

  @override
  String get ltMidiOutsideSection =>
      '클립이 현재 구간을 벗어납니다. 구간 안으로 자르거나 이동한 뒤 변환하세요.';

  @override
  String get ltMidiFailed => '보컬을 분석하지 못했습니다. 원본은 안전합니다. 연결을 확인하고 다시 시도하세요.';

  @override
  String get ltMidiPreviewFailed => '미리 듣기를 재생하지 못했습니다. 다시 시도하세요.';

  @override
  String get ltMidiRawPitch => '원래 음높이 사용';

  @override
  String get ltMidiOctaveDown => '옥타브 내리기';

  @override
  String get ltMidiOctaveUp => '옥타브 올리기';

  @override
  String ltMidiOctave(int value) {
    return '옥타브: $value';
  }

  @override
  String get ltMidiOriginal => '보컬 듣기';

  @override
  String get ltMidiInstrument => '악기 듣기';

  @override
  String get ltMidiStop => '미리 듣기 정지';

  @override
  String get ltMidiAddTrack => '악기 트랙 추가';

  @override
  String get ltMidiSelectedClip => '이 녹음의 잘라낸 범위 변환';

  @override
  String get ltMidiTargetSound => '드롭한 트랙의 소리';

  @override
  String get ltGuidedKeepVocal => '목소리 그대로 녹음';

  @override
  String get ltVocalEditorClearFx => '효과 전체 제거';

  @override
  String get ltVocalEditorRestoreOriginal => '원음 복원';

  @override
  String get ltVocalEditorFxSourceMissing =>
      '원본 파일이 없어 효과를 변경할 수 없습니다. 기존 소리는 유지됩니다.';

  @override
  String get ltVocalFxPresets => '보컬 프리셋';

  @override
  String get ltVocalFxPresetHint => '프리셋은 오토튠을 유지하고 나머지 효과를 교체합니다.';

  @override
  String get ltVocalFxLocal => '효과 추가 · 기기에서 처리';

  @override
  String get ltVocalFxAmount => '적용 강도';

  @override
  String get ltVocalFxAmountHint => '다음에 추가할 개별 효과에 적용됩니다.';

  @override
  String get ltVocalFxServer => '기존 효과 · 서버 연결 필요';

  @override
  String get ltVocalPreviewOriginal => '원음 듣기';

  @override
  String get ltVocalPreviewProcessed => '효과음 듣기';

  @override
  String get ltVocalPreviewOriginalPlaying => '원음 재생 중';

  @override
  String get ltVocalPreviewProcessedPlaying => '효과음 재생 중';

  @override
  String get ltVocalPreviewStopped => '재생 정지';

  @override
  String get ltVocalPreviewLoading => '비교음 준비 중…';

  @override
  String get ltVocalPreviewNoEffects => '적용된 효과 없음';

  @override
  String get ltVocalPreviewEffects => '적용 효과';

  @override
  String get ltVocalPreviewLoop => '구간 반복';

  @override
  String get ltVocalPreviewLevel => '음량 맞춤';

  @override
  String get ltVocalPreviewAuto => '적용 후 듣기';

  @override
  String get ltVocalPreviewFailed => '오디오를 재생하지 못했습니다. 파일과 출력 장치를 확인해주세요.';

  @override
  String get topBarBackToSongs => '곡 목록으로';

  @override
  String topBarAutoSaved(String time) {
    return '자동 저장됨 $time';
  }

  @override
  String get topBarBpmTap => '눌러서 BPM 입력';

  @override
  String get topBarKeyTap => '키 바꾸기';

  @override
  String get topBarMore => '더 보기';

  @override
  String get topBarShortcuts => '단축키 보기';

  @override
  String get topBarProBadge => 'PRO';

  @override
  String get topPlaySection => '이 섹션 재생';

  @override
  String get topPlayAll => '곡 전체 재생 (ALL)';

  @override
  String get topMetroOn => '메트로놈 켜짐 · 눌러서 끄기';

  @override
  String get topMetroOff => '메트로놈 꺼짐 · 눌러서 켜기';

  @override
  String get topCountInOn => '카운트인 켜짐 · 눌러서 끄기';

  @override
  String get topCountInOff => '카운트인 꺼짐 · 눌러서 켜기';

  @override
  String get topLoopOn => '구간 반복 켜짐 · 눌러서 끄기';

  @override
  String get topLoopOff => '구간 반복 꺼짐 · 눌러서 켜기';

  @override
  String get bpmPopoverHint => '숫자를 직접 넣거나 − / + 로 바꿔요 · 40~220';

  @override
  String get keyMoveNotes => '넣어 둔 음도 새 키로 옮기기';

  @override
  String get keyMoveNotesHint => '끄면 음은 그대로 두고 기준만 바꿔요. 음 일부가 키 밖으로 나갈 수 있어요.';

  @override
  String keyApply(String from, String to, String scale) {
    String _temp0 = intl.Intl.selectLogic(scale, {
      'pentatonic': '$from → $to으로 바꾸기',
      'dorian': '$from → $to으로 바꾸기',
      'chromatic': '$from → $to으로 바꾸기',
      'other': '$from → $to로 바꾸기',
    });
    return '$_temp0';
  }

  @override
  String get scaleChromatic => '크로매틱';

  @override
  String get topMixer => '믹서';

  @override
  String get mixerPanelHint => '재생하면서 볼륨을 맞춰 보세요';

  @override
  String get mixerSolo => '솔로';

  @override
  String get mixerMute => '음소거';

  @override
  String sectionToolTitle(String name) {
    return '섹션 $name';
  }

  @override
  String get sectionToolRename => '이름';

  @override
  String get sectionToolRenameTip => '섹션 이름 바꾸기';

  @override
  String get sectionToolBars => '마디';

  @override
  String get sectionToolRepeat => '반복';

  @override
  String get sectionToolRepeatLess => '반복 줄이기';

  @override
  String get sectionToolRepeatMore => '반복 늘리기';

  @override
  String get sectionToolDuplicate => '복제';

  @override
  String get sectionToolDuplicateTip => '이 섹션을 바로 뒤에 복제';

  @override
  String get sectionToolDelete => '삭제';

  @override
  String get sectionToolDeleteTip => '이 섹션 삭제';

  @override
  String get sectionToolDeleteOnly => '섹션이 하나뿐이라 지울 수 없어요';

  @override
  String get sectionAddAfter => '고른 섹션 뒤에 섹션 추가';

  @override
  String sectionChipBars(int n) {
    return '$n마디';
  }

  @override
  String get sectionDragHint => '끌어서 순서 바꾸기';

  @override
  String get sectionResizeHint => '끌어서 마디 수 바꾸기';

  @override
  String sectionDeleteConfirm(String name) {
    return '섹션 $name을(를) 지울까요? 안에 있는 음도 함께 지워져요.';
  }

  @override
  String get sectionMenuRename => '이름 바꾸기';

  @override
  String get timelineZoomOut => '축소';

  @override
  String get timelineZoomIn => '확대';

  @override
  String get timelineZoomFit => '두 번 누르면 전체 보기';

  @override
  String get trackKindMelody => '멜로디';

  @override
  String get trackKindBass => '베이스';

  @override
  String get trackKindDrums => '드럼';

  @override
  String get trackKindSamplePad => '샘플 패드';

  @override
  String get trackKindVocal => '보컬';

  @override
  String get trackKindInstrument => '악기 녹음';

  @override
  String get trackMenuTip => '트랙 메뉴';

  @override
  String get trackMenuRename => '이름 바꾸기';

  @override
  String get trackMenuInstrument => '악기 바꾸기';

  @override
  String get trackMenuDuplicate => '트랙 복제';

  @override
  String get trackMenuClear => '노트 모두 지우기';

  @override
  String get trackMenuDelete => '트랙 삭제';

  @override
  String trackDeleteConfirm(String name) {
    return '$name 트랙을 지울까요? 모든 섹션의 음이 함께 지워져요.';
  }

  @override
  String get trackRowHint => '두 번 누르거나 Enter를 누르면 음을 넣는 화면이 열려요';

  @override
  String get trackLimitReached => '이 종류의 트랙은 더 추가할 수 없어요.';

  @override
  String get shortcutRenameTrack => '고른 트랙 이름 바꾸기';

  @override
  String get inspectorAdvanced => '고급';

  @override
  String get inspectorBalance => '좌우';

  @override
  String get balanceCenter => '가운데';

  @override
  String balanceLeft(int n) {
    return '왼쪽 $n';
  }

  @override
  String balanceRight(int n) {
    return '오른쪽 $n';
  }

  @override
  String get balanceLeftEnd => '왼쪽';

  @override
  String get balanceRightEnd => '오른쪽';

  @override
  String get inspectorBalanceHint => '두 번 누르거나 Alt+클릭하면 가운데로';

  @override
  String get editTracksLabel => '트랙';

  @override
  String get editTracksFold => '트랙 목록 접기';

  @override
  String get editTracksUnfold => '트랙 목록 펼치기';

  @override
  String get editTrackPick => '편집할 트랙 고르기';

  @override
  String editSectionChip(String name, String bars) {
    return '$name · $bars';
  }

  @override
  String get addTrackTitleDesktop => '어떤 트랙을 추가할까요?';

  @override
  String get addTrackDescMelody => '피아노 · 기타 · 신스 등';

  @override
  String get addTrackDescBass => '낮은 음을 받쳐 줘요';

  @override
  String get addTrackDescDrums => '킥 · 스네어 · 하이햇';

  @override
  String get addTrackDescSamplePad => '꾸밈 소리와 내가 녹음한 소리';

  @override
  String get addTrackDescVocal => '목소리를 녹음해요';

  @override
  String get addTrackDescInstrument => '기타를 연결해 녹음해요';

  @override
  String get shortcutRecord => '녹음';

  @override
  String get shortcutSave => '저장';

  @override
  String get shortcutUndo => '실행 취소';

  @override
  String get shortcutRedo => '다시 실행';

  @override
  String get shortcutDuplicateLinked => '섹션 연결 복제';

  @override
  String get shortcutRangeLoop => '구간 반복 켜기/끄기';

  @override
  String get shortcutMixer => '믹서';

  @override
  String get shortcutHelp => '단축키 보기';

  @override
  String get shortcutHelpLegatoNote =>
      '피아노롤(선택 편집)에 포커스가 있고 고칠 노트가 있으면 Ctrl/⌘+L은 기존대로 레가토입니다(선택이 없으면 트랙 전체). 그 밖에는 구간 반복입니다.';

  @override
  String get shortcutHelpTypingNote => '글자를 입력하는 중에는 단축키가 동작하지 않습니다.';

  @override
  String get shortcutSectionWorkspace => '작업 공간';

  @override
  String get shortcutSectionPianoRoll => '피아노롤 (그리드 · 선택 편집)';

  @override
  String get shortcutSectionGuitar => '기타 트랙 피아노롤';

  @override
  String get shortcutSectionDrums => '드럼 그리드 (선택 모드)';

  @override
  String get shortcutEditDeselect => '선택 해제';

  @override
  String get shortcutEditSelectAll => '전체 선택';

  @override
  String get shortcutEditArpeggiate => '펼치기 (아르페지오)';

  @override
  String get shortcutEditCopy => '복사 (선택한 노트)';

  @override
  String get shortcutEditPaste => '붙여넣기 (입력 모드에서도)';

  @override
  String get shortcutEditDuplicate => '복제';

  @override
  String get shortcutEditSplitPlayhead => '재생 위치에서 자르기';

  @override
  String get shortcutEditSplitSheet => '자르기 설정';

  @override
  String get shortcutEditGlue => '이어 붙이기';

  @override
  String get shortcutEditLegato => '레가토 (선택한 노트, 선택이 없으면 트랙 전체)';

  @override
  String get shortcutEditQuantize => '퀀타이즈 (선택, 없으면 트랙 전체)';

  @override
  String get shortcutEditQuantizeSettings => '퀀타이즈 설정';

  @override
  String get shortcutEditHumanize => '휴머나이즈 (선택, 없으면 트랙 전체)';

  @override
  String get shortcutEditFitScale => '스케일에 맞추기 (곡에 스케일이 있을 때)';

  @override
  String get shortcutEditChordStampMode => '코드 찍기 모드 켜기/끄기 (모든 도구)';

  @override
  String get shortcutEditDelete => '삭제';

  @override
  String get shortcutEditMute => '소리 끄기/켜기';

  @override
  String get shortcutEditChordBelow => '선택한 노트 아래에 코드 깔기';

  @override
  String get shortcutEditChordType => '코드 종류 고르기';

  @override
  String get shortcutEditMove => '앞뒤로 옮기기';

  @override
  String get shortcutEditLength => '길이 줄이기/늘리기';

  @override
  String get shortcutEditSemitone => '반음 올리기/내리기';

  @override
  String get shortcutEditOctave => '옥타브 올리기/내리기';

  @override
  String get shortcutGuitarStroke => '다운/업 스트로크';

  @override
  String get shortcutGuitarStrings => '줄 배정';

  @override
  String get shortcutGuitarRing => '울림 아르페지오';

  @override
  String get shortcutDrumToggleSelect => '그리기 ⇄ 선택 모드 (모든 모드)';

  @override
  String get shortcutDrumMoveFine => '조금씩 옮기기';

  @override
  String get shortcutDrumVelocity => '세기 올리기/내리기';

  @override
  String get shortcutDrumVelocityBig => '세기 크게 올리기/내리기';

  @override
  String get bandAddSection => '섹션 추가';

  @override
  String get bandChipTooltip =>
      '클릭: 선택 · 두 번 클릭 / F2: 이름 · 우클릭 / Shift+F10: 메뉴 · 휠: 반복 수';

  @override
  String bandLinkedNotice(int count) {
    return '연결된 구간 $count개에 함께 적용';
  }

  @override
  String get bandRenameTitle => '섹션 이름';

  @override
  String get bandRepeats => '반복';

  @override
  String get bandDeleteSection => '섹션 삭제';

  @override
  String get rulerTooltip => '끌어서 반복 구간 지정 · 양 끝을 끌어 조절 · 클릭해서 재생 위치 이동';

  @override
  String get auditionRestart => '같은 구간 처음부터 듣기';

  @override
  String soloCompareFull(int count) {
    return 'Solo $count · 전체와 비교';
  }

  @override
  String get soloCompareBack => '전체 파트 · Solo로 비교';

  @override
  String get soloClear => '해제';

  @override
  String get soloOpenVelocity => '강약 보기';

  @override
  String get soloIssueMuted => '음소거가 켜져 있어요';

  @override
  String get soloIssueZeroVolume => '트랙 음량이 0이에요';

  @override
  String get soloIssueNoNotes => '이 구간에 재생할 노트·오디오가 없어요';

  @override
  String soloIssueVeryQuiet(int min, int max) {
    return '노트 세기 $min–$max/127 · 매우 작게 들릴 수 있어요';
  }

  @override
  String get soloIssueOpenHint => '눌러서 강약 보기';

  @override
  String get shortcutViewToggle => '편곡 ↔ 편집 보기';

  @override
  String get shortcutOpenEditor => '선택한 트랙 편집 (편곡 보기)';

  @override
  String get viewArrange => '편곡';

  @override
  String get viewEdit => '편집';

  @override
  String get viewLocked => '녹음 중에는 보기를 바꿀 수 없어요';

  @override
  String minimapEditing(String track) {
    return '$track 편집 중';
  }

  @override
  String get minimapToArrange => '편곡 보기로';

  @override
  String get minimapOverviewTooltip => '곡 전체 · 클릭: 재생 위치 이동 · 사각형 끌기: 피아노롤 이동';

  @override
  String get shortcutInspector => '인스펙터 접기 / 펼치기';

  @override
  String get inspectorTrack => '트랙';

  @override
  String inspectorNotes(int count) {
    return '노트 $count';
  }

  @override
  String get inspectorCollapse => '인스펙터 접기';

  @override
  String get inspectorExpand => '인스펙터 펼치기';

  @override
  String inspectorSummary(int notes, int bars) {
    return '노트 $notes개 · $bars마디';
  }

  @override
  String get inspectorInstrument => '악기';

  @override
  String get inspectorOctave => '옥타브';

  @override
  String get inspectorVolume => '볼륨';

  @override
  String get inspectorMute => '음소거';

  @override
  String get inspectorMidiImport => 'MIDI 파일에서 가져오기';

  @override
  String get inspectorClear => '노트 모두 지우기';

  @override
  String get inspectorNoNotes => '그리드에서 노트를 고르면 여기서 편집해요';

  @override
  String get inspectorArrangeOnly => '편곡 보기에서는 트랙 탭만 보여요';

  @override
  String inspectorSelectedNotes(int count) {
    return '고른 노트 $count개';
  }

  @override
  String get inspectorPosition => '위치';

  @override
  String get inspectorLength => '길이';

  @override
  String get inspectorGuitar => '기타 스트로크·줄';

  @override
  String get inspectorSettings => '설정';

  @override
  String get inspectorDrumSelectHint => '선택 모드에서 노트를 고르세요';

  @override
  String get velocityLaneRow => '강약';

  @override
  String get velocityLaneFold => '강약 막대 접기';

  @override
  String get velocityLaneUnfold => '강약 막대 펼치기';

  @override
  String gridOutOfKeyCount(int count) {
    return '키 밖 음 $count개';
  }

  @override
  String get humPrimary => '허밍으로 넣기';

  @override
  String get shortcutHum => '허밍으로 넣기';

  @override
  String get shortcutHelpHumNote =>
      '피아노롤·드럼 그리드에 포커스가 있고 고칠 노트가 있으면 Ctrl/⌘+Shift+H는 기존대로 휴머나이즈입니다. 그 밖에는 활성 트랙의 허밍 창을 엽니다.';

  @override
  String get gridToolAdd => '넣기';

  @override
  String get gridToolPick => '고르기';

  @override
  String get gridToolErase => '지우기';

  @override
  String get gridAddSingle => '한 음';

  @override
  String get gridAddChord => '코드';

  @override
  String gridPickedCount(int count) {
    return '$count개 고름';
  }

  @override
  String get gridKeyButton => '키';

  @override
  String get gridKeyOnlyTitle => '키 안의 음만 보기';

  @override
  String gridKeyOnlyHint(String key) {
    return '$key에 없는 줄을 숨겨요';
  }

  @override
  String get gridKeySnapTitle => '키에 맞춰 넣기';

  @override
  String get gridKeySnapHint => '키 밖의 음은 가까운 음으로 옮겨요';

  @override
  String get gridKeyChromatic => '크로매틱에서는 모든 음이 키 안에 있어요';

  @override
  String get gridHum => '허밍';

  @override
  String sectionGrew(int bars) {
    return '섹션을 $bars마디로 늘렸어요';
  }

  @override
  String get sectionGrowMax => '16마디가 가장 길어요';

  @override
  String get inspectorVelocity => '강약';

  @override
  String get inspectorVariation => '강약 변화';

  @override
  String get inspectorRename => '이름 바꾸기';

  @override
  String get inspectorDrumKit => '드럼 세트';

  @override
  String get inspectorClearTake => '녹음 지우기';

  @override
  String get inspectorNotesCleared => '노트를 모두 지웠어요';

  @override
  String get inspectorTakeCleared => '녹음을 지웠어요';

  @override
  String inspectorHasTake(int bars) {
    return '녹음 있음 · $bars마디';
  }

  @override
  String get inspectorNoTake => '녹음 없음';

  @override
  String get noteQuantize => '박자 맞추기';

  @override
  String get noteAddChord => '화음 넣기';

  @override
  String get noteArpeggio => '아르페지오';

  @override
  String get noteSplit => '분할';

  @override
  String get noteGlue => '붙이기';

  @override
  String get noteLegato => '레가토';

  @override
  String get noteFitScale => '스케일에 맞추기';

  @override
  String get noteHumanize => '휴머나이즈';

  @override
  String get noteHumanizeTip => '휴머나이즈 · 길게 누르거나 우클릭하면 설정';

  @override
  String get noteDuplicate => '복제';

  @override
  String get noteMute => '소리 끄기';

  @override
  String get noteUnmute => '소리 켜기';

  @override
  String get noteLock => '잠금';

  @override
  String get noteUnlock => '잠금 풀기';

  @override
  String get noteDelete => '삭제';

  @override
  String get drumToolAdd => '넣기';

  @override
  String get drumToolPick => '고르기';

  @override
  String get drumHandLeft => '왼손';

  @override
  String get drumHandRight => '오른손';

  @override
  String get drumKeys => '연주 키';

  @override
  String get drumKeysTitle => '연주 키 설정';

  @override
  String get drumKeysHint => '한 손에 네 개까지. 상자를 고르고 새 키를 누르세요.';

  @override
  String get drumKeysTaken => '이미 쓰는 키예요';

  @override
  String get drumKeysNotAllowed => '글자, 숫자, 문장 부호 키만 쓸 수 있어요';

  @override
  String get drumKeysReset => '기본값';

  @override
  String get drumSoundsAdd => '소리';

  @override
  String get drumSoundsTitle => '드럼 소리 고르기';

  @override
  String get drumSoundsSoon => '추가 예정';

  @override
  String drumSoundsRemoveAsk(int count) {
    return '이 줄의 음 $count개도 지워요';
  }

  @override
  String get drumOpenHihat => '열린 하이햇';

  @override
  String get drumTomHigh => '탐 (높은)';

  @override
  String get beatbox => '비트박스';

  @override
  String get beatboxTitle => '비트박스로 넣기';

  @override
  String get beatboxHint => '박자에 맞춰 입으로 소리를 내세요';

  @override
  String get beatboxKick => '\"쿵\" → 킥';

  @override
  String get beatboxSnare => '\"탁\" → 스네어';

  @override
  String get beatboxHihat => '\"츠\" → 하이햇';

  @override
  String get beatboxOnly => '이 세 가지 소리만 알아들어요';

  @override
  String get noTracksTitle => '아직 트랙이 없어요';

  @override
  String get noTracksHint => '어떤 트랙부터 만들까요? 나중에 얼마든지 더하거나 지울 수 있어요.';

  @override
  String get noTracksHum => '허밍으로 트랙을 만들 수도 있어요';

  @override
  String get noTracksInspector => '트랙을 추가하면 여기에 설정이 보여요';

  @override
  String get noTracksEditDisabled => '트랙을 먼저 추가하세요';

  @override
  String get firstTrackHint => '줄을 더블클릭하거나 Enter를 누르면 음을 넣는 화면이 열려요';

  @override
  String get emptyGridTitle => '첫 음을 넣어 볼까요?';

  @override
  String get emptyGridTip1 => '칸을 누르면 음이 들어가고, 끌면 길어져요';

  @override
  String get emptyGridTip2 => '밝은 줄은 곡의 키에 어울리는 음이에요';

  @override
  String get emptyGridTip3 => '오른쪽 위 \"허밍\"으로 흥얼거려 넣을 수도 있어요';

  @override
  String get newSongTitle => '새 곡을 어떻게 시작할까요?';

  @override
  String get newSongHum => '허밍으로 시작';

  @override
  String get newSongHumDesc => '흥얼거린 멜로디를 악기 소리로 바꿔서 들어 보고 곡에 넣어요.';

  @override
  String get newSongMidi => 'MIDI 파일로 시작';

  @override
  String get newSongMidiDesc => '만들어 둔 .mid 파일을 골라서 그 곡이 들어간 편집기를 열어요.';

  @override
  String get newSongBlank => '빈 편집기로 시작';

  @override
  String get newSongBlankDesc => '트랙이 하나도 없는 편집기를 바로 열어요.';

  @override
  String get firstSongCardCta => '새 곡 시작하기';

  @override
  String get midiPickFilter => 'MIDI 파일';

  @override
  String midiOpenedToast(String name, int tracks, int bars) {
    return '$name을 열었어요 · 트랙 $tracks개 · $bars마디';
  }

  @override
  String get midiOpenFailedTitle => '이 MIDI 파일을 읽지 못했어요';

  @override
  String get midiOpenFailedBody =>
      '파일이 손상됐거나 지원하지 않는 형식일 수 있어요. 다른 파일로 다시 해 보세요.';

  @override
  String get midiPickAnother => '다른 파일 고르기';

  @override
  String get midiFailTempo => '템포가 중간에 바뀌는 파일은 아직 열 수 없어요';

  @override
  String get midiFailMeter => '4/4 박자가 아닌 파일은 아직 열 수 없어요';

  @override
  String get midiFailBpm => '빠르기가 40~240 BPM의 정수가 아닌 파일은 아직 열 수 없어요';

  @override
  String get midiFailLong => '128마디보다 긴 파일은 아직 열 수 없어요';

  @override
  String get midiFailLanes => '악기 줄이 너무 많은 파일은 아직 열 수 없어요';

  @override
  String get midiFailEmpty => '음이 하나도 없는 파일이에요';

  @override
  String get humStartTitle => '허밍으로 시작';

  @override
  String get humReviewSteps1 => '녹음';

  @override
  String get humReviewSteps2 => '들어 보기';

  @override
  String get humReviewSteps3 => '편집기';

  @override
  String get humReadyTitle => '멜로디를 흥얼거려 주세요';

  @override
  String get humReadyTip1 => '조용한 곳에서, 준비 박자 네 번 뒤에 시작해요';

  @override
  String get humReadyTip2 => '최대 20초까지 녹음돼요';

  @override
  String get humReadyTip3 => '노트로 바꿀 때 인터넷 연결이 필요해요';

  @override
  String get humReadyMicOk => '소리가 잘 들어와요';

  @override
  String get humReadyMicSilent => '소리가 들어오지 않아요';

  @override
  String get humReadyStart => '녹음 시작';

  @override
  String humReadyTempo(int bpm) {
    return '빠르기 $bpm BPM · 메트로놈 소리에 맞춰 불러요';
  }

  @override
  String get humMicDefault => '기본 마이크';

  @override
  String get humMicPick => '마이크 고르기';

  @override
  String get humCountInHint => '준비 박자 · 곧 시작해요';

  @override
  String get humRecording => '녹음 중';

  @override
  String get humRecRestart => '처음부터 다시';

  @override
  String get humRecDone => '다 불렀어요';

  @override
  String get humConvertingTitle => '노트로 바꾸는 중이에요';

  @override
  String get humConvertingHint => '보통 몇 초면 끝나요. 녹음은 안전하게 남아 있어요.';

  @override
  String get humFailTitle => '허밍을 노트로 바꾸지 못했어요';

  @override
  String get humFailKept => '녹음은 그대로 남아 있어서 다시 부르지 않아도 돼요.';

  @override
  String get humFailRetry => '같은 녹음으로 다시 시도';

  @override
  String get humLeave => '나가기';

  @override
  String get humReviewTitle => '허밍이 이렇게 들려요';

  @override
  String get humReviewHint =>
      '악기를 바꿔 가며 들어 보고, 마음에 들면 곡에 넣으세요. 넣은 뒤에도 되돌릴 수 있어요.';

  @override
  String humReviewPlay(String instrument) {
    return '$instrument 듣기';
  }

  @override
  String humReviewPlaying(String instrument) {
    return '$instrument 듣는 중';
  }

  @override
  String get humReviewPlayTake => '내 허밍 원래 소리 듣기';

  @override
  String humReviewKey(String key) {
    return '키 $key';
  }

  @override
  String get humReviewPickInstrument => '어떤 악기로 들을까요?';

  @override
  String get humInstPiano => '피아노';

  @override
  String get humInstAcoustic => '어쿠스틱 기타';

  @override
  String get humInstElectric => '일렉 기타';

  @override
  String get humInstSynth => '신스';

  @override
  String get humInstOrgan => '오르간';

  @override
  String get humInstStrings => '스트링';

  @override
  String get humReviewDiscard => '넣지 않기';

  @override
  String get humReviewRetake => '다시 녹음';

  @override
  String get humReviewApply => '이 멜로디 넣기';

  @override
  String get humDiscardTitle => '이 녹음을 버릴까요?';

  @override
  String get humDiscardBody => '버리면 곡이 만들어지지 않고 곡 목록으로 돌아가요.';

  @override
  String get humDiscardStay => '계속 들어 보기';

  @override
  String get humDiscardLeave => '버리고 나가기';

  @override
  String get humAppliedToast => '멜로디를 넣었어요';

  @override
  String get humAppliedUndo => '실행 취소';

  @override
  String get padAdd => '패드';

  @override
  String padSoundTitle(String key) {
    return '패드 소리 · $key';
  }

  @override
  String get padSoundOpen => '패드 소리 바꾸기';

  @override
  String get padSoundBasic => '기본 소리';

  @override
  String get padSoundMine => '내 소리';

  @override
  String get padSoundSoon => '준비 중';

  @override
  String get padSoundUsed => '다른 패드가 쓰는 소리예요';

  @override
  String get padRemove => '이 패드 빼기';

  @override
  String get vocalRec => '녹음';

  @override
  String get vocalRecStop => '그만';

  @override
  String get vocalRecAgain => '다시 녹음';

  @override
  String get vocalRecHint => '녹음 버튼을 누르면 준비 박자 뒤에 시작해요';

  @override
  String get vocalRecNoBacking => '반주와 박자 소리 없이 녹음돼요';

  @override
  String get vocalRangeSection => '이 섹션';

  @override
  String get vocalRangeSong => '곡 전체';

  @override
  String get vocalRangeSongOff => '섹션이 둘 이상일 때 쓸 수 있어요';

  @override
  String get vocalSoundNone => '효과 없음';

  @override
  String vocalSoundEffects(int n) {
    return '효과 $n개';
  }

  @override
  String vocalSongBars(String name, int bars) {
    return '$name $bars마디';
  }

  @override
  String get vocalViewSound => '소리';

  @override
  String get vocalViewRecord => '녹음';

  @override
  String get vocalPresets => '프리셋';

  @override
  String get vocalPresetsHint => '하나를 고르면 효과가 한 번에 바뀌어요';

  @override
  String get vocalSoundNextTake => '녹음하면 이 소리가 걸려요';

  @override
  String get vocalAutotuneSub => '음정을 맞춰 줘요';

  @override
  String get vocalAutotuneOff => '끔';

  @override
  String get vocalAutotuneOffSub => '음정을 건드리지 않아요';

  @override
  String get vocalNeedsInternet => '인터넷 연결이 필요해요';

  @override
  String get vocalEffects => '효과';

  @override
  String get vocalFxAdd => '효과 추가';

  @override
  String get vocalFxAddTaken => '흐린 것은 이미 넣은 효과예요.';

  @override
  String vocalFxRemove(String name) {
    return '$name 빼기';
  }

  @override
  String get vocalFxReset => '원래 녹음으로';

  @override
  String get vocalFxAmountHint => '다음에 추가할 효과에 적용돼요';

  @override
  String get vocalPreview => '들어 보기';

  @override
  String get vocalPreviewFx => '바꾼 소리';

  @override
  String get vocalGoRecord => '녹음하러 가기';

  @override
  String get vocalSoundBusy => '소리를 바꾸는 중이에요';

  @override
  String get vocalSoundFailed => '소리를 바꾸지 못했어요';

  @override
  String get vocalSoundNotApplied => '소리를 걸지 못해서 녹음만 넣었어요';

  @override
  String get vocalDevice => '장치 설정';

  @override
  String get vocalDeviceMic => '마이크';

  @override
  String get vocalDeviceBacking => '이어폰으로 듣고 있어요';

  @override
  String get vocalDeviceBackingHint =>
      '켜면 녹음할 때 반주와 박자 소리가 나요. 스피커로 들으면 그 소리가 녹음에 섞여요.';

  @override
  String get guitarViewSound => '소리';

  @override
  String get guitarViewRecord => '녹음';

  @override
  String get guitarConnected => '연결한 악기';

  @override
  String get guitarNoDevice => '악기를 골라 주세요';

  @override
  String get guitarListen => '듣기';

  @override
  String get guitarListenOn => '듣는 중';

  @override
  String get guitarDevice => '장치 설정';

  @override
  String get guitarPickFirst => '연결한 악기를 먼저 골라 주세요.';

  @override
  String get guitarNothingRecorded => '녹음된 소리가 없어요';

  @override
  String get guitarAudioLost => '오디오 연결이 끊겨서 녹음을 멈췄어요';

  @override
  String get guitarOutputSound => '나올 소리';

  @override
  String get guitarOutputAmp => '기타 앰프';

  @override
  String get guitarOutputAmpSub => '페달보드를 거친 소리';

  @override
  String get guitarOutputHint => '치는 동안 이 소리로 들리고, 이 소리로 녹음돼요.';

  @override
  String get guitarOutputBass => '베이스';

  @override
  String get guitarOutputViolin => '바이올린';

  @override
  String get guitarOutputCello => '첼로';

  @override
  String get guitarOutputSoon => '준비 중';

  @override
  String get guitarGoRecord => '녹음하러 가기';

  @override
  String guitarSoundChip(int n) {
    return '기타 앰프 · 페달 $n개';
  }

  @override
  String get guitarSongRangeOff => '악기 녹음은 아직 섹션마다 해요';

  @override
  String get saveStateDirty => '저장 안 됨';

  @override
  String saveStateSaved(String time) {
    return '저장됨 · $time';
  }

  @override
  String get saveStateSavedPlain => '저장됨';

  @override
  String saveStateAuto(String time) {
    return '자동 저장됨 · $time';
  }

  @override
  String get saveStateFailed => '저장하지 못했어요';

  @override
  String get saveStateRetry => '다시 저장하기';

  @override
  String get backupMake => '백업 파일 만들기';

  @override
  String get backupMakeHint => '나중에 다시 열 수 있는 작업 파일';

  @override
  String get backupOpen => '백업 파일 열기';

  @override
  String get cardExportHint => '음악 파일로 (오디오 · MIDI · 스템)';

  @override
  String get songsSelectTip => '여러 곡 고르기';

  @override
  String get songsAccountTip => '계정';

  @override
  String get settingsLegal => '약관과 정책';

  @override
  String get exportScope => '범위';

  @override
  String get exportScopeSong => '곡 전체';

  @override
  String exportScopeSection(String name) {
    return '이 섹션만 ($name)';
  }

  @override
  String get exportAudio => '오디오';

  @override
  String get exportAudioDesc => '바로 들을 수 있는 음악 파일이에요. 친구에게 보내거나 올릴 때 써요.';

  @override
  String get exportWavHint => 'WAV는 소리가 가장 좋고 파일이 커요.';

  @override
  String get exportMp3Hint => 'MP3는 파일이 작아서 보내기 편해요.';

  @override
  String get exportMidi => 'MIDI 파일';

  @override
  String get exportMidiDesc =>
      '소리가 아니라 음표 정보만 담긴 파일이에요. 다른 음악 프로그램(DAW)에서 열어 이어서 작업할 때 써요. 녹음한 소리는 들어가지 않아요.';

  @override
  String get exportStems => '스템';

  @override
  String get exportStemsDesc =>
      '트랙마다 따로 저장한 오디오 파일 묶음이에요. 다른 프로그램에서 트랙별로 소리를 다듬을 때 써요.';

  @override
  String get exportGo => '내보내기';

  @override
  String get exportRetry => '다시 시도';

  @override
  String get exportCancel => '취소';

  @override
  String get exportMakingAudio => '오디오를 만드는 중이에요';

  @override
  String get exportMakingMp3 => 'MP3로 바꾸는 중이에요';

  @override
  String get exportMakingMidi => 'MIDI 파일을 만드는 중이에요';

  @override
  String get exportMakingStems => '스템을 만드는 중이에요';

  @override
  String exportDone(String name) {
    return '내보냈어요 · $name';
  }

  @override
  String exportDoneStems(int count) {
    return '내보냈어요 · 스템 $count개';
  }

  @override
  String get exportOpenFolder => '폴더 열기';

  @override
  String get exportProOnly => '내보내기는 PRO에서 쓸 수 있어요';

  @override
  String get exportFailedWrite => '그 자리에 저장하지 못했어요. 다른 폴더를 골라 주세요.';

  @override
  String get exportFailedMp3 => '이 PC에서는 MP3를 만들 수 없어요. WAV로 내보내 주세요.';

  @override
  String get exportFailedNothing => '내보낼 트랙이 없어요.';

  @override
  String get exportWavType => 'WAV 오디오';

  @override
  String get exportMp3Type => 'MP3 오디오';

  @override
  String get exportMidiType => 'MIDI 파일';

  @override
  String get backupType => 'HumTrack 백업 파일';

  @override
  String backupMadeAt(String name) {
    return '백업 파일을 만들었어요 · $name';
  }

  @override
  String backupMadeCount(int count) {
    return '백업 파일 $count개를 만들었어요';
  }

  @override
  String get mySoundEmpty => '아직 없어요. 박수나 목소리를 녹음해 보세요.';

  @override
  String get mySoundRecord => '녹음하기';

  @override
  String get mySoundFromFile => '파일에서';

  @override
  String get mySoundExportKit => '내 소리 묶음 내보내기 (.sf2)';

  @override
  String mySoundSeconds(String seconds) {
    return '$seconds초';
  }

  @override
  String get mySoundPlay => '들어 보기';

  @override
  String get mySoundOnlyInSong => '이 곡에만 있어요';

  @override
  String get mySoundAdopt => '보관함에 넣기';

  @override
  String get mySoundMissing => '소리를 찾을 수 없어요';

  @override
  String mySoundFull(int count) {
    return '보관함이 가득 찼어요 ($count개)';
  }

  @override
  String get mySoundRecording => '녹음 중';

  @override
  String get mySoundStarting => '마이크를 준비하고 있어요';

  @override
  String get mySoundRecordHint => '패드에 올릴 소리를 내세요. 5초까지 녹음돼요.';

  @override
  String get mySoundStop => '그만';

  @override
  String get mySoundMicDenied => '마이크를 쓸 수 없어요. Windows 설정에서 마이크 사용을 허용해 주세요.';

  @override
  String get mySoundMicFailed => '녹음하지 못했어요. 마이크가 연결되어 있는지 확인해 주세요.';

  @override
  String get mySoundReviewTitle => '들어 보고, 바꾸고, 패드에 올리기';

  @override
  String mySoundTrimmed(String seconds) {
    return '앞뒤 조용한 부분을 잘랐어요 · $seconds초';
  }

  @override
  String get mySoundTooQuiet => '소리가 너무 작아요. 다시 녹음해 주세요.';

  @override
  String get mySoundName => '이름';

  @override
  String get mySoundDefaultName => '내 소리';

  @override
  String get mySoundAgain => '다시 녹음';

  @override
  String get mySoundKeep => '패드에 올리기';

  @override
  String get mySoundSaveFailed => '소리를 저장하지 못했어요. 저장 공간을 확인해 주세요.';

  @override
  String get mySoundAgainTitle => '소리 다시 바꾸기';

  @override
  String mySoundLength(String seconds) {
    return '길이 · $seconds초';
  }

  @override
  String get mySoundDragHint => '선을 끌어 고칠 수 있어요';

  @override
  String get mySoundChange => '소리 바꾸기';

  @override
  String get mySoundReset => '처음으로';

  @override
  String get mySoundPitch => '음높이';

  @override
  String get mySoundSpeed => '빠르기';

  @override
  String get mySoundTone => '톤';

  @override
  String get mySoundLevel => '크기';

  @override
  String get mySoundToneMuffled => '먹먹하게';

  @override
  String get mySoundToneNormal => '보통';

  @override
  String get mySoundToneClear => '또렷하게';

  @override
  String get mySoundReverse => '거꾸로';

  @override
  String get mySoundFadeOut => '끝을 서서히';

  @override
  String get mySoundReverb => '울림';

  @override
  String get mySoundReplace => '이대로 바꾸기';

  @override
  String get mySoundOtherFile => '다른 파일';

  @override
  String get mySoundFileCut => '파일의 앞 5초만 가져왔어요';

  @override
  String get mySoundFileBad => '이 파일은 읽을 수 없어요. 16비트 WAV나 MP3를 골라 주세요.';

  @override
  String get mySoundFileType => '소리 파일';

  @override
  String get mySoundMore => '더 보기';

  @override
  String get mySoundEditAgain => '다시 바꾸기';

  @override
  String get mySoundDelete => '지우기';

  @override
  String mySoundDeleteAsk(String name) {
    return '\"$name\"을(를) 보관함에서 지울까요? 이 소리를 쓰는 곡에서는 계속 소리가 나요.';
  }

  @override
  String get mySoundLibrary => '내 소리 보관함';

  @override
  String mySoundCount(int count) {
    return '$count개';
  }

  @override
  String get mySoundKitName => 'HumTrack 내 소리';

  @override
  String get mySoundKitType => '사운드 폰트';

  @override
  String get mySoundKitFailed => '내보내지 못했어요. 저장할 자리를 확인해 주세요.';

  @override
  String get payTitlePro => 'HumTrack PRO';

  @override
  String get payBenefitSongs => '곡을 마음껏';

  @override
  String payBenefitSongsSub(int n) {
    return '무료는 $n곡까지';
  }

  @override
  String get payBenefitExport => '내보내기';

  @override
  String get payBenefitExportSub => '오디오(WAV · MP3) · MIDI · 스템';

  @override
  String get payBenefitCloud => '클라우드 자동 백업';

  @override
  String get payBenefitCloudSub => '다른 컴퓨터나 폰에서 로그인하면 그대로';

  @override
  String get payWebSoon =>
      'PC에서 결제하는 기능은 준비 중이에요. 폰 앱에서 구독하면 같은 계정으로 PC에서도 PRO가 돼요.';

  @override
  String get payHaveSub => '폰에서 이미 구독했어요 · 로그인';

  @override
  String get payCheckAgain => '구독 다시 확인';

  @override
  String get payNoSub => '이 계정에는 구독이 없어요.';

  @override
  String get payCheckFailed => '확인하지 못했어요. 인터넷 연결을 확인해 주세요.';

  @override
  String get payNowPro => 'PRO로 쓰고 있어요.';

  @override
  String get acctTitleDesktop => '계정';

  @override
  String get acctSubscribeTitle => '로그인하고 구독하기';

  @override
  String get acctSubscribeSub =>
      '구독은 계정에 붙어요. 로그인해 두면 다른 컴퓨터나 폰에서도 PRO로 쓸 수 있어요.';

  @override
  String get acctPlanYearly => 'PRO · 연간 구독';

  @override
  String get acctPlanMonthly => 'PRO · 월간 구독';

  @override
  String get acctPlanPro => 'PRO';

  @override
  String get acctPlanTrial => 'PRO · 무료 체험 중';

  @override
  String get acctPlanCancelled => 'PRO · 해지했어요';

  @override
  String acctPlanFree(int n) {
    return '무료 · 곡 $n개까지';
  }

  @override
  String acctNextBilling(String date) {
    return '다음 결제일 $date';
  }

  @override
  String acctTrialBilling(String date) {
    return '$date에 결제가 시작돼요';
  }

  @override
  String acctUntil(String date) {
    return '$date까지 쓸 수 있어요';
  }

  @override
  String acctEnded(String date) {
    return 'PRO가 $date에 끝났어요';
  }

  @override
  String get acctManage => '구독 관리';

  @override
  String get acctManageNote => '구독한 스토어(App Store · Google Play)에서 관리할 수 있어요.';

  @override
  String get acctResubscribe => '다시 구독하기';

  @override
  String get acctLearnPro => 'PRO 알아보기';

  @override
  String get acctChecked => '마지막 구독 확인';

  @override
  String acctCheckedToday(String time) {
    return '오늘 $time';
  }

  @override
  String get acctCheckedNever => '아직 확인하지 못했어요';

  @override
  String proOfflineLeft(int days) {
    return '인터넷에 연결되지 않아 구독을 확인하지 못했어요. $days일 동안은 PRO로 계속 쓸 수 있어요.';
  }

  @override
  String get proOfflineLapsed =>
      '7일 동안 구독을 확인하지 못해 무료로 바뀌었어요. 인터넷에 연결하고 다시 확인해 주세요.';

  @override
  String get proOfflineRetry => '다시 확인';

  @override
  String get exportFreeOnce => '무료로 한 번 내보낼 수 있어요';

  @override
  String get exportFreeUsed => '무료 내보내기를 이미 썼어요';

  @override
  String get exportFreeSignIn => '로그인하면 무료로 한 번 내보낼 수 있어요';

  @override
  String get acctFreeExportTitle => '로그인하고 무료로 내보내기';

  @override
  String get acctFreeExportSub => '무료 내보내기는 계정마다 한 번이에요. 로그인하면 바로 쓸 수 있어요.';

  @override
  String get cloudAutoTitle => '클라우드 자동 백업';

  @override
  String cloudAutoAllDone(int n) {
    return '곡 $n개가 모두 올라가 있어요';
  }

  @override
  String get cloudAutoNone => '아직 올릴 곡이 없어요';

  @override
  String cloudAutoWorking(int n) {
    return '$n개 올리는 중';
  }

  @override
  String cloudAutoFailedCount(int n) {
    return '$n개를 올리지 못했어요';
  }

  @override
  String cloudAutoElsewhereCount(int n) {
    return '다른 기기에서 바뀐 곡 $n개';
  }

  @override
  String get cloudAutoOff => '꺼져 있어요. 곡 메뉴에서 하나씩 올릴 수 있어요.';

  @override
  String get cloudAutoOpen => '클라우드 곡 보기';

  @override
  String get cloudBadgeDone => '클라우드에 올라가 있어요';

  @override
  String get cloudBadgeUploading => '클라우드에 올리는 중';

  @override
  String get cloudBadgeWaiting => '곧 클라우드에 올려요';

  @override
  String get cloudBadgeRetry => '눌러서 다시 시도해요';

  @override
  String get cloudElsewhereTitle => '다른 기기에서 바뀐 곡이 있어요';

  @override
  String get cloudElsewhereBody =>
      '이 PC의 곡은 그대로 두고, 다른 기기에서 바뀐 곡을 새 곡으로 받아요. 두 곡 모두 클라우드에 남아요.';

  @override
  String get cloudElsewhereGet => '따로 받기';

  @override
  String get cloudElsewhereLater => '나중에';

  @override
  String get gridLockedNotes => '잠긴 노트';

  @override
  String get gridOctaveDown => '옥타브 −';

  @override
  String get gridOctaveUp => '옥타브 +';

  @override
  String get gridLengthShorter => '길이 −';

  @override
  String get gridLengthLonger => '길이 +';

  @override
  String get gridMixedValues => '여러 값';

  @override
  String get gridPitch => '음 높이';

  @override
  String get gridPalmMute => '팜뮤트';

  @override
  String get gridHarmonics => '하모닉스';

  @override
  String get gridVelocity => '세기';

  @override
  String get gridEditingTools => '편집 도구';

  @override
  String get gridPaste => '붙여넣기';

  @override
  String get gridScaleSnap => '스케일 맞춤';

  @override
  String get gridChordStamp => '코드 찍기';

  @override
  String get gridMoveOnTheGrid => '격자에 맞춰 이동';

  @override
  String get gridMoveFreely => '자유롭게 이동';

  @override
  String get gridSelectedNotes => '선택한 노트';

  @override
  String get gridNoNotesToAdd => '추가할 음이 없습니다.';

  @override
  String get gridNoNotesToSplit => '자를 노트가 없습니다.';

  @override
  String get gridNoNotesToGlue => '붙일 노트가 없습니다.';

  @override
  String get gridSplit => '자르기';

  @override
  String get gridAtPlayhead => '재생 위치에서';

  @override
  String get gridAtMiddle => '가운데에서';

  @override
  String get gridChop => '나누기';

  @override
  String get gridNoChordsToArpeggiate => '펼칠 코드가 없습니다.';

  @override
  String get gridNoChordsToConvert => '변환할 화음이 없습니다.';

  @override
  String get gridStringsAssigned => '줄을 배정했습니다.';

  @override
  String get gridNothingToRing => '울릴 노트가 없습니다. 먼저 줄을 배정하세요.';

  @override
  String get gridNoRoomToDuplicate => '이 구간에는 복제할 공간이 부족합니다.';

  @override
  String get gridNoRoomToPaste => '붙여넣을 공간이 부족합니다. 더 앞쪽의 빈 곳을 눌러주세요.';

  @override
  String get gridEnlargeEditor => '편집 확대';

  @override
  String get gridGuitarTool => '기타 연주';

  @override
  String get gridDrawTool => '입력';

  @override
  String get gridSelectTool => '선택 편집';

  @override
  String get gridEraserTool => '지우개';

  @override
  String get gridMultiSelect => '여러 개';

  @override
  String get gridSelectHint => '노트 클릭 · 빈 곳을 끌어 범위 선택';

  @override
  String get gridVelocityLane => '강약 막대';

  @override
  String get gridToolsOneRow => '도구 한 줄로 ▴';

  @override
  String get gridToolsTwoRows => '도구 두 줄로 ▾';

  @override
  String get gridGridSnap => '격자 맞춤';

  @override
  String get gridFreeMove => '자유 이동';

  @override
  String get gridDefaultValue => '기본';

  @override
  String get gridQuantize => '퀀타이즈';

  @override
  String get gridChordBelow => '코드 깔기';

  @override
  String get gridGuitarStroke => '기타 스트로크';

  @override
  String get gridArpeggiate => '펼치기';

  @override
  String get gridLegato => '이어 붙이기';

  @override
  String get gridChance => '확률';

  @override
  String get gridVariation => '세기 변화';

  @override
  String get gridUnlockNotes => '잠금 해제';

  @override
  String get chordTypeDiatonic => '다이어토닉';

  @override
  String get chordTypeDiatonic7 => '다이어토닉 7';

  @override
  String get chordTypePower => '파워(5)';

  @override
  String get chordTypeMajor => '메이저';

  @override
  String get chordTypeMinor => '마이너';

  @override
  String get arpStyleUp => '위로';

  @override
  String get arpStyleDown => '아래로';

  @override
  String get arpStyleUpDown => '위아래';

  @override
  String get arpStyleDownUp => '아래위';

  @override
  String get arpStyleRandom => '무작위';

  @override
  String get vocalFxGate => '노이즈 게이트';

  @override
  String get vocalFxDeess => '치찰음 완화';

  @override
  String get vocalFxSaturation => '따뜻한 질감';

  @override
  String get vocalFxChorus => '코러스';

  @override
  String get vocalFxDoubler => '더블링';

  @override
  String get vocalFxFlanger => '플랜저';

  @override
  String get vocalFxTelephone => '전화기';

  @override
  String get vocalFxLofi => '로파이';

  @override
  String get vocalFxTremolo => '트레몰로';

  @override
  String get vocalFxRobot => '로봇톤';

  @override
  String get vocalPresetClean => '깔끔한 보컬';

  @override
  String get vocalPresetWarm => '따뜻한 보컬';

  @override
  String get vocalPresetDouble => '두꺼운 더블링';

  @override
  String get vocalPresetChoral => '풍성한 코러스';

  @override
  String get vocalPresetPhone => '전화 속 목소리';

  @override
  String get vocalPresetCassette => '낡은 테이프';

  @override
  String get vocalPresetRobot => '로봇 보컬';

  @override
  String get vocalPresetUnderwater => '물속 목소리';

  @override
  String get sustainReasonChordChange => '화음 변경';

  @override
  String get sustainReasonRest => '쉼/끊김';

  @override
  String get sustainReasonNoStroke => '스트로크 미적용';

  @override
  String get sustainReasonArticulation => '연주법';

  @override
  String get sustainReasonLockedMuted => '잠김/음소거';

  @override
  String get sustainReasonNoString => '줄 배정 불가';

  @override
  String get sustainReasonConflict => '충돌';

  @override
  String get sustainReasonAlreadyConnected => '이미 연결됨';

  @override
  String get sustainReasonSectionEnd => '섹션 끝';

  @override
  String get sustainReasonPartialSelection => '부분 선택';

  @override
  String get sustainReasonSelectionBoundary => '선택 경계';

  @override
  String sustainSummaryHead(int extended, int kept) {
    return '연장 $extended · 그대로 $kept';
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
    return '$count개 선택';
  }

  @override
  String gridTechniqueCleared(int count) {
    return '음높이가 연주법 지원 범위를 벗어나 일반으로 바뀐 노트 $count개';
  }

  @override
  String gridStackedNotes(int count) {
    return '같은 음·같은 시작 노트 $count개가 겹쳤습니다 (합치지 않음).';
  }

  @override
  String gridSplitParts(int parts) {
    return '$parts등분';
  }

  @override
  String gridArticulationResult(int applied, int outOfRange, int noChannel) {
    return '적용 $applied, 지원 범위 밖 $outOfRange, 채널 부족 $noChannel';
  }

  @override
  String gridHarmonicSpot(int string, int fret) {
    return '$string번 줄 $fret프렛';
  }

  @override
  String get gridHarmonicNotNatural => '자연 하모닉스 위치 아님/미확인 (음색 근사는 가능)';

  @override
  String gridHarmonicSpots(String list) {
    return '자연 하모닉스 위치: $list (정보만 표시)';
  }

  @override
  String gridStringsUnassigned(int count) {
    return '줄을 배정하지 못한 노트 $count개 (옮기지 않고 표시했습니다).';
  }

  @override
  String gridSustainNothing(String summary) {
    return '이어 줄 음이 없습니다. 스트로크를 적용한 같은 화음을 같은 줄에서 다시 칠 때만 이어집니다. $summary';
  }

  @override
  String gridStringRefused(int string, int count) {
    return '$string번 줄에 놓을 수 없는 노트 $count개는 바꾸지 않았습니다 (그 줄에서 낼 수 없는 음이거나 같은 화음의 다른 노트가 쓰는 줄).';
  }

  @override
  String gridVelocityValue(String value) {
    return '강약 $value';
  }

  @override
  String gridQuantizeValue(String value) {
    return '퀀타이즈 $value';
  }

  @override
  String gridChordBelowType(String type) {
    return '코드 깔기 $type';
  }

  @override
  String gridNoString(int count) {
    return '줄 없음 $count';
  }

  @override
  String gridChanceValue(int percent) {
    return '확률 $percent%';
  }

  @override
  String gridVariationValue(String value) {
    return '세기 변화 $value';
  }

  @override
  String strokeScopeSelected(int count) {
    return '선택한 노트 $count개에 적용';
  }

  @override
  String get strokeScopeTrack => '선택 없음 = 트랙 전체에 적용';

  @override
  String get strokeSpreadDown => '↓ 간격';

  @override
  String get strokeSpreadUp => '↑ 간격';

  @override
  String get strokeFalloff => '줄별 감쇠';

  @override
  String get strokeAccentDown => '↓ 세기';

  @override
  String get strokeAccentUp => '↑ 세기';

  @override
  String get strokeSpreadNote =>
      '간격은 현재 BPM에서 박자 단위로 저장됩니다. BPM을 바꾼 뒤 다시 적용하면 다시 계산됩니다.';

  @override
  String get strokeBackToNormal => '일반으로 되돌리기';

  @override
  String get strokeApplyDown => '↓ 적용';

  @override
  String get strokeApplyUp => '↑ 적용';

  @override
  String get strokeApplyPattern => '패턴 적용';

  @override
  String get strokeTechnique => '연주법';

  @override
  String get strokeTechniqueNormal => '일반';

  @override
  String get strokeTechniqueShort => '짧게';

  @override
  String get strokeTechniquePalmTone => '팜뮤트 근사';

  @override
  String get strokeTechniqueHarmonicTone => '하모닉스 근사';

  @override
  String strokeTechniqueNote(
    int ms,
    int palmLo,
    int palmHi,
    int harmonicLo,
    int harmonicHi,
  ) {
    return '짧게: 같은 기타 소리를 $ms ms로 짧게 (팜뮤트 아님).\n팜뮤트 근사: GM 뮤트 기타 음색(일렉) — 실제 나일론 팜뮤트 녹음 아님. 음역 MIDI $palmLo–$palmHi.\n하모닉스 근사: GM 하모닉스 음색. 소리 나는 음 MIDI $harmonicLo–$harmonicHi만 지원 (범위 밖은 바꾸지 않음).';
  }

  @override
  String get strokeStringsTitle => '기타 줄 (표준 튜닝, 1번 = 높은 E)';

  @override
  String get strokeKeepStringsRinging => '줄별 울림 유지';

  @override
  String get strokeUndoRinging => '울림 되돌리기';

  @override
  String get strokeHideStringNumbers => '줄 번호 숨기기';

  @override
  String get strokeShowStringNumbers => '줄 번호 보기';

  @override
  String get strokeKeepRingingNote =>
      '줄별 울림 유지: 같은 화음을 다시 칠 때까지 각 줄을 자연스럽게 이어 줍니다. 화음이 바뀌거나 쉼이 있으면 그대로 둡니다.';

  @override
  String get strokeSetString => '줄 직접 지정';

  @override
  String get strokeStringAuto => '자동';

  @override
  String get strokeStringRulesNote =>
      '같은 줄을 다시 치면 앞 음이 끊기고, 다른 줄은 계속 울립니다. 같은 음 높이를 두 줄에서 겹쳐 치면(유니즌) 한 MIDI 채널에서 함께 울릴 수 없어 앞 음이 뒤 음의 시작에서 끝납니다. 놓을 수 없는 음은 옮기지 않고 표시만 합니다.';

  @override
  String get strokeGrooveNote =>
      '이 트랙에는 그루브가 있습니다. 울림과 줄 끊김은 노트 데이터로 계산되고 그루브는 재생·내보내기 때 시작점을 옮기므로, 끊기는 지점이 그루브 이동량만큼 어긋날 수 있습니다.';

  @override
  String strokeToneUnavailable(String techniques) {
    return '음색 근사 불가 (채널 부족): 이 트랙의 $techniques 노트는 일반 음으로 재생됩니다.';
  }

  @override
  String strokeTechniqueJoin(String first, String second) {
    return '$first·$second';
  }

  @override
  String strokeApplyPatternNamed(String pattern) {
    return '패턴 적용 $pattern';
  }

  @override
  String get guitarBoardCouldNotSaveTryAgain => '저장에 실패했습니다. 다시 시도하세요.';

  @override
  String get guitarBoardOutputDevice => '출력 장치';

  @override
  String get guitarBoardGuitarInput => '기타 입력';

  @override
  String get guitarBoardNoDevices => '장치 없음';

  @override
  String get guitarBoardSelectDevice => '장치 선택';

  @override
  String get guitarBoardBackToPedalboard => '페달보드로 돌아가기';

  @override
  String get guitarBoardRefreshDevices => '장치 새로고침';

  @override
  String get guitarBoardCheckInput => '입력 확인';

  @override
  String get guitarBoardListenOnSelectedOutput => '선택한 출력으로 듣기';

  @override
  String get guitarBoardStopAudio => '입출력 정지';

  @override
  String get guitarBoardGuitarInputLevel => '기타 입력 레벨';

  @override
  String get guitarBoardAppOutputLevel => '앱 출력 레벨';

  @override
  String get guitarBoardAudioStoppedCheckYourDevicesBefore =>
      '오디오 연결이 중단됐습니다. 다시 들으려면 장치를 확인하세요.';

  @override
  String guitarBoardFinishRecording(String seconds) {
    return '녹음 마치기  ${seconds}s';
  }

  @override
  String get guitarBoardRecordThisSection => '이 구간 녹음';

  @override
  String guitarBoardSaveTake(String seconds) {
    return '곡에 저장  ${seconds}s';
  }

  @override
  String get guitarBoardDiscardTake => '테이크 버리기';

  @override
  String get guitarBoardMonitorGain => '출력 음량';

  @override
  String get guitarPedalOverdrive => '오버드라이브';

  @override
  String get guitarPedalDistortion => '디스토션';

  @override
  String get guitarPedalAmp => '앰프';

  @override
  String get guitarDetailEchoMix => '반복음 비율';

  @override
  String get guitarDetailDrive => '강도';

  @override
  String get guitarDetailLevel => '페달 음량';

  @override
  String get guitarDetailDelayTime => '반복 간격';

  @override
  String get guitarDetailFeedback => '피드백';

  @override
  String get guitarDetailThreshold => '문턱값';

  @override
  String get guitarDetailRelease => '닫히는 시간';

  @override
  String get guitarDetailGain => '게인';

  @override
  String get guitarDetailBass => '저음';

  @override
  String get guitarDetailMiddle => '중음';

  @override
  String get guitarDetailTreble => '고음';

  @override
  String get guitarDetailMaster => '마스터';

  @override
  String get guitarDetailHold => '유지 시간';

  @override
  String get guitarDetailRate => '흔들림 속도';

  @override
  String get guitarDetailDepth => '흔들림 깊이';

  @override
  String get guitarDetailMix => '효과음 비율';

  @override
  String get guitarDetailDecay => '잔향 길이';

  @override
  String get guitarDetailDamping => '고음 감쇠';

  @override
  String get guitarBoardTurnOff => '끄기';

  @override
  String get guitarBoardTurnOn => '켜기';

  @override
  String get guitarBoardControls => '조절';

  @override
  String get guitarBoardPedalLibrary => '페달 보관함';

  @override
  String get guitarBoardRemoveFromBoard => '보드에서 빼기';

  @override
  String get guitarBoardAddToBoard => '보드에 추가';

  @override
  String get guitarBoardOn => '켜짐';

  @override
  String get guitarBoardOff => '꺼짐';

  @override
  String get guitarBoardAmpControls => '앰프 조절';

  @override
  String get guitarBoardAmpPower => '앰프 전원';

  @override
  String get guitarBoardAddAPedalFromTheLibrary => '보관함에서 페달을 추가하세요.';

  @override
  String get guitarBoardGuitarPedalboard => '기타 페달보드';

  @override
  String get guitarBoardLibrary => '보관함';

  @override
  String get guitarBoardAudioStoppedCheckDevicesInInstrument =>
      '오디오 연결이 중단됐습니다. 악기에서 장치를 확인하세요.';

  @override
  String guitarPedalTurnOff(String pedal) {
    return '$pedal · 끄기';
  }

  @override
  String guitarPedalTurnOn(String pedal) {
    return '$pedal · 켜기';
  }

  @override
  String guitarPedalControls(String pedal) {
    return '$pedal 조절';
  }

  @override
  String guitarPedalRemove(String pedal) {
    return '$pedal · 보드에서 빼기';
  }

  @override
  String guitarPedalAdd(String pedal) {
    return '$pedal · 보드에 추가';
  }

  @override
  String get midiImportCouldNotOpenMidi => 'MIDI를 열지 못했습니다';

  @override
  String get midiImportNewTrack => '새 트랙';

  @override
  String get midiImportSkipPart => '건너뛰기';

  @override
  String get midiImportNoTrackArticulation =>
      '새 트랙 불가: 남은 채널을 기타 주법 소리가 쓰고 있습니다.';

  @override
  String get midiImportNoTrackSections =>
      '새 트랙 불가: 섹션마다 추가 트랙 구성이 달라 채널을 정할 수 없습니다.';

  @override
  String get midiImportNoTrackChannels => '새 트랙 불가: 독립 악기 채널을 모두 쓰고 있습니다.';

  @override
  String get midiImportNotInsertable =>
      '템포가 바뀌거나 4/4가 아닌 파일은 섹션으로 넣을 수 없습니다(참고용).';

  @override
  String midiImportTempoKept(int bpm) {
    return '곡 템포($bpm)를 유지합니다. 마디 단위 위치는 같고 빠르기만 곡을 따릅니다.';
  }

  @override
  String midiImportAllInKey(String root, String scale) {
    return '모든 음이 곡 키($root $scale) 안에 있습니다.';
  }

  @override
  String midiImportOutsideKey(String root, String scale, int count) {
    return '곡 키($root $scale) 밖 음 $count개 — 자동으로 바꾸지 않습니다. 필요하면 그리드의 [스케일에 맞추기]를 쓰세요.';
  }

  @override
  String get midiImportInstrumentsNote =>
      '기존 트랙의 악기는 바뀌지 않습니다. 파일의 악기(GM)는 참고용입니다.';

  @override
  String get midiImportUseFileInstrument => '새 트랙에 파일 악기 사용';

  @override
  String get midiImportTitleSection => 'MIDI 구간을 새 섹션으로';

  @override
  String get midiImportTitlePassage => 'MIDI 참고 구간 가져오기';

  @override
  String get midiImportStartBar => '시작 마디 (1부터)';

  @override
  String midiImportBars(int count) {
    return '$count마디';
  }

  @override
  String get midiImportPartToTrack => '파트 → 트랙';

  @override
  String get midiImportPartsToImport => '가져올 파트';

  @override
  String get midiImportWhatComes =>
      '음정·강약·타이밍을 가져옵니다. 원본의 자동화·효과·음색은 동일하게 재현되지 않습니다.';

  @override
  String get midiImportViewDifferences => '원본과 다른 부분 확인';

  @override
  String get midiImportAddAsNewSection => '새 섹션으로 추가';

  @override
  String get midiImportImportAsNewSong => '새 작업으로 가져오기';

  @override
  String midiImportOpenFailed(String error) {
    return 'MIDI를 열지 못했습니다: $error';
  }

  @override
  String grooveTitleFor(String track) {
    return '그루브 — $track';
  }

  @override
  String grooveAmountValue(int percent) {
    return '전체 양 $percent%';
  }

  @override
  String grooveTimingValue(int percent) {
    return '타이밍 $percent%';
  }

  @override
  String grooveVelocityValue(int percent) {
    return '세기 $percent%';
  }

  @override
  String grooveQuantizeValue(int percent) {
    return '퀀타이즈 $percent%';
  }

  @override
  String get grooveSwingNote =>
      'Swing 노브는 그루브가 없는 트랙에 적용됩니다. 그루브는 재생할 때만 적용되고 노트는 바뀌지 않습니다.';

  @override
  String get grooveGrooveName => '그루브 이름';

  @override
  String get grooveScopeSection => '이 섹션만';

  @override
  String get grooveNone => '그루브 없음 (Swing)';

  @override
  String get grooveClearOverride => '섹션 덮어쓰기 해제';

  @override
  String get grooveMakeLength => '만들기 길이';

  @override
  String get grooveFromLastTake => '마지막 녹음에서 만들기';

  @override
  String get grooveFromTrack => '이 트랙에서 만들기';

  @override
  String get editGuitarInputLabel => '기타 입력 · 페달보드';

  @override
  String get editRecordFullSection => '녹음은 전체 구간에서 진행합니다. 비교용 구간 반복을 해제했습니다.';

  @override
  String get editLoopListenTitle => '반복 · 구간 듣기';

  @override
  String get grooveTooFewBeats => '박이 너무 적어요.';

  @override
  String grooveDefaultName(int number) {
    return '내 그루브 $number';
  }

  @override
  String get editTimelineHidden => '타임라인 접힘';

  @override
  String get editEditorEnlarged => '편집 확대 중';

  @override
  String get editShowTimeline => '타임라인 펼치기';

  @override
  String midiSectionAdded(String name, int notes, int skipped, int outOfScale) {
    return '섹션 \'$name\' 추가 · 노트 $notes · 건너뜀 $skipped · 스케일 밖 $outOfScale';
  }

  @override
  String get sectionDuplicateLinked => '복제 (함께 수정됨)';

  @override
  String get sectionMakeUnique => '독립시키기';

  @override
  String get editRecordGuitar => '기타 녹음';

  @override
  String drumStackedHits(int count) {
    return '같은 줄·같은 위치 히트 $count개가 겹쳤습니다 (합치지 않음).';
  }

  @override
  String drumVelocityValue(int value) {
    return '세기 $value';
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
    return '$detail · 잠김';
  }

  @override
  String get drumToolDraw => '그리기';

  @override
  String get drumToolSelect => '선택';

  @override
  String get laneHintSimple => '막대를 위아래로 끌어 조절';

  @override
  String get laneHintSelect => '노트 선택 후 막대를 위아래로 끌기';

  @override
  String get lanePlayChance => '재생 확률';

  @override
  String get laneHelp =>
      '빈 원은 기본 세기입니다. 같은 시각의 화음은 위 그리드에서 노트를 먼저 선택하세요. 여러 노트는 강약 차이를 유지하며 함께 조절합니다.';

  @override
  String get workspaceTimeline => '타임라인';

  @override
  String get workspaceFitLoop => '반복 구간 확대';

  @override
  String get workspaceFitAll => '전체 보기';

  @override
  String get workspaceHideTimeline => '타임라인 접기';

  @override
  String get workspaceResizeTracks => '트랙과 편집 영역 크기 조절';

  @override
  String get workspaceResizeTracksHint => '위아래로 끌기 · 두 번 눌러 초기화';

  @override
  String get workspaceResize => '작업 영역 크기 조절';

  @override
  String get workspaceResizeHint => '위아래로 끌어 크기 조절 · 두 번 클릭해 초기화';

  @override
  String get auditionRangeLoopOn => '구간 반복 켬';

  @override
  String get auditionFullLoop => '전체 반복';

  @override
  String get auditionBarsLabel => '마디';

  @override
  String quantizeStrengthValue(int percent) {
    return '강도 $percent%';
  }

  @override
  String humanizeTimingValue(int percent) {
    return '타이밍 $percent%';
  }

  @override
  String humanizeVelocityValue(int value) {
    return '강약 ±$value';
  }

  @override
  String arpOctavesValue(int count) {
    return '옥타브 $count';
  }

  @override
  String get auditionFirstBar => '시작 마디';

  @override
  String get auditionLastBar => '끝 마디 (포함)';

  @override
  String auditionSoloCompare(int count) {
    return 'Solo $count · 전체와 비교';
  }

  @override
  String get auditionClearSolo => 'Solo 해제';

  @override
  String get instrumentKeysPickAllowed => '문자·숫자 키를 선택하세요.';

  @override
  String get instrumentKeysTaken => '이미 사용 중인 키입니다.';

  @override
  String get instrumentKeysTitle => '연주 키 설정';

  @override
  String get instrumentKeysHelp => '버튼을 선택하고 새 키를 누르세요. 키는 자판의 물리적 위치를 따릅니다.';

  @override
  String get instrumentKeysReset => '기본값';

  @override
  String get quantizeEndsToo => '끝도 맞추기';

  @override
  String soloIssueQuiet(int min, int max) {
    return '노트 세기 $min–$max/127 · 매우 작게 들릴 수 있어요';
  }

  @override
  String get arrangeHeaderTracks => '트랙 · 악기';

  @override
  String get arrangeResizeLabels => '좌우로 끌어 이름 영역 조절';

  @override
  String get arpSheetTitle => '펼치기 (아르페지오)';

  @override
  String get arpKeepChord => '원래 코드는 소리 끄고 남기기';

  @override
  String get chordSheetTitle => '코드 종류';

  @override
  String get chordSheetInversion => '전위 (클릭 위치에 찍을 때)';

  @override
  String get gridZoomOutWheel => '가로 축소 (Ctrl+휠)';

  @override
  String get gridZoomInWheel => '가로 확대 (Ctrl+휠)';

  @override
  String sectionLinkedNotice(int count) {
    return '연결된 구간 $count개에 함께 적용';
  }

  @override
  String get mixerGrooveChip => '그루브';

  @override
  String get exportMidiTechniqueNote =>
      'MIDI에는 기타 연주법의 실제 음높이와 길이가 담깁니다. 팜뮤트·하모닉스 노트는 겹친 음이 끊기지 않도록 별도 채널에 담기지만 음색은 트랙의 GM 소리입니다. 근사 음색은 WAV·스템에만 들어갑니다.';

  @override
  String get editInstrumentLimit => '독립 악기 채널을 모두 쓰고 있습니다.';
}
