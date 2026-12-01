// biz-002 (docs/specs/biz/biz-002-desktop-sign-in-first.md): the Windows
// program starts signed in. Until someone is, the song list's place is taken
// by the sign-in screen; once signed in it is not asked again (the session is
// kept on the PC, so the program also starts without the internet).
//
// Only the home is gated: a song that is open stays open when the session
// goes (nobody's work is interrupted) and the gate is there when one comes
// back to the list. A build without sign-in keys cannot sign anyone in, so it
// is not gated (public builds are refused without keys when packaged).
//
// The screen is the mark, the two buttons and the two legal links, nothing
// that explains (Heo, 2026-12-02). Two quiet links sit in the bottom corners:
// the mail sign-in for an account made beforehand, and "contact us".
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../screens/legal_doc_screen.dart';
import '../../services/auth_service.dart';
import '../state/loop_store.dart';
import '../theme/tokens.dart';
import '../widgets/sheets/account_sheet.dart'
    show EmailLoginForm, SocialButtonBusy, showAuthErrorDialog;
import '../widgets/social_sign_in_buttons.dart';
import '../widgets/support_mail.dart';
import '../widgets/update_notice.dart';

class SignInGate extends StatefulWidget {
  const SignInGate({super.key, required this.child});

  /// What a signed-in person sees (the song list).
  final Widget child;

  @override
  State<SignInGate> createState() => _SignInGateState();
}

class _SignInGateState extends State<SignInGate> {
  StreamSubscription<AuthSession>? _sub;

  @override
  void initState() {
    super.initState();
    // the store learns of the session only after it has read the songs; the
    // gate must know at once, or a signed-in start would flash this screen
    _sub = AuthService.instance.onSession.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LoopStore>();
    final needed =
        signInFirst(defaultTargetPlatform) && store.authEnabled;
    final signedIn = store.isSignedIn || AuthService.instance.current.isSignedIn;
    if (!needed || signedIn) return widget.child;
    return const SignInScreen();
  }
}

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  String? _busy; // 'google' / 'apple' / 'email'
  bool _emailOpen = false;

  Future<void> _social(String provider) async {
    if (_busy != null) return;
    final store = context.read<LoopStore>();
    setState(() => _busy = provider);
    final ok = await store.signInWith(provider);
    if (!mounted) return;
    setState(() => _busy = null);
    // started: the browser has it now. A "no" from there comes back as an
    // auth event and is said by AuthEventListener (app.dart)
    if (ok) return;
    final err = store.lastAuthError;
    // cancelled by the person: nothing to say
    if (err == null && store.authEnabled) return;
    await showAuthErrorDialog(context, err, authEnabled: store.authEnabled);
  }

  Future<bool> _email(String email, String password) async {
    if (_busy != null) return false;
    final store = context.read<LoopStore>();
    setState(() => _busy = 'email');
    final ok = await store.signInWithEmail(email, password);
    if (!mounted) return ok;
    setState(() => _busy = null);
    if (!ok) {
      await showAuthErrorDialog(context, store.lastAuthError, authEnabled: store.authEnabled);
    }
    return ok;
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final busy = _busy;
    return Scaffold(
      key: const ValueKey('sign-in-gate'),
      backgroundColor: LT.bg,
      body: SafeArea(
        child: Column(
          children: [
            // ops-002: someone who cannot get in with this version can still
            // be told of, and get, a newer one
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 28),
              child: UpdateBanner(),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.asset(
                              'assets/icon/app_icon.png',
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                              cacheWidth: 168,
                              // the picture names nothing: the wordmark below does
                              excludeFromSemantics: true,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text.rich(
                          TextSpan(
                            style: LTType.inter(
                              size: 26,
                              weight: FontWeight.w800,
                              color: LT.t1,
                              letterSpacing: -0.6,
                            ),
                            children: const [
                              TextSpan(text: 'Hum'),
                              TextSpan(text: 'Track', style: TextStyle(color: LT.lime)),
                            ],
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 28),
                        SocialButtonBusy(
                          busy: busy == 'google',
                          disabled: busy != null && busy != 'google',
                          child: GoogleSignInButton(
                            key: const ValueKey('gate-google'),
                            label: l.googleSignInCta,
                            onPressed: () => _social('google'),
                          ),
                        ),
                        SocialButtonBusy(
                          busy: busy == 'apple',
                          disabled: busy != null && busy != 'apple',
                          child: AppleSignInButton(
                            key: const ValueKey('gate-apple'),
                            label: l.appleSignInCta,
                            onPressed: () => _social('apple'),
                          ),
                        ),
                        if (_emailOpen) ...[
                          const SizedBox(height: 6),
                          EmailLoginForm(busy: busy == 'email', onSubmit: _email),
                        ],
                        const SizedBox(height: 8),
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _Link(
                              key: const ValueKey('gate-terms'),
                              label: l.termsTitle,
                              onTap: () => LegalDocScreen.open(context, LegalDoc.terms),
                            ),
                            Text('·', style: LTType.inter(size: 12, color: LT.t3)),
                            _Link(
                              key: const ValueKey('gate-privacy'),
                              label: l.privacyTitle,
                              onTap: () => LegalDocScreen.open(context, LegalDoc.privacy),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Row(
                children: [
                  if (!_emailOpen)
                    _Link(
                      key: const ValueKey('gate-email'),
                      label: l.acctSignInWithEmail,
                      onTap: busy != null ? null : () => setState(() => _emailOpen = true),
                    ),
                  const Spacer(),
                  _Link(
                    key: const ValueKey('gate-contact'),
                    label: l.ltSettingsContact,
                    onTap: () => openSupportMail(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A quiet text link: reachable with Tab, pressed with Enter or Space.
class _Link extends StatelessWidget {
  const _Link({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: LT.t2,
        disabledForegroundColor: LT.t3,
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: LTType.inter(size: 12, weight: FontWeight.w700),
      ),
      child: Text(label),
    );
  }
}
