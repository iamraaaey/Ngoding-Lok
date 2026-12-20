import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/curriculum/curriculum.dart';
import '../../core/curriculum/curriculum_module.dart';
import '../../core/curriculum/language_track.dart';
import '../../core/cybersecurity/cyber_room.dart';
import '../../core/ads/adsense_rewarded.dart';
import '../../core/ads/rewarded_ad_service.dart';
import '../../core/session/api_service.dart';
import '../../core/session/app_route.dart';
import '../../core/session/email_auth_service.dart';
import '../../core/session/google_auth_service.dart';
import '../../core/session/module_activity.dart';
import '../../core/session/user_session.dart';
import '../../core/session/session_persistence.dart';
import '../../core/social/certificate_link.dart';
import '../../core/social/referral_link.dart';
import '../../data/repositories/user_repository.dart';
import 'auth_screen.dart';
import 'code_golf_screen.dart';
import 'certificates_screen.dart';
import 'dashboard_screen.dart';
import 'forgot_password_screen.dart';
import 'friends_screen.dart';
import 'home_dashboard_screen.dart';
import 'landing_screen.dart';
import 'league_map_screen.dart';
import 'level_screen.dart';
import 'profile_screen.dart';
import 'performance_report_screen.dart';
import 'settings_screen.dart';
import 'signup_screen.dart';
import 'splash_screen.dart';

/// Single state-machine owner for the whole app, mirroring the prototype's
/// `App` component: one `_route` enum + shared `_user`/`_activeModule`/
/// ad-flow state that every screen reads/mutates through. There's no
/// meaningful back-stack here (the ad screen "returns" to wherever
/// `onComplete` decides, not to nav history), so a `Navigator` would just
/// fight this shape rather than fit it.
class RootOrchestrator extends StatefulWidget {
  /// App-wide theme + sound preferences, owned by [NgeCodeJuhApp] so the theme
  /// switch can rebuild the whole [MaterialApp]. Threaded down to the Settings
  /// screen, which flips them via the callbacks.
  final bool darkMode;
  final bool soundEnabled;
  final ValueChanged<bool> onSetDarkMode;
  final ValueChanged<bool> onSetSound;

  /// Stand-ins for Firebase in tests.
  final FirebaseAuth? auth;
  final UserRepository? repository;

  const RootOrchestrator({
    super.key,
    required this.darkMode,
    required this.soundEnabled,
    required this.onSetDarkMode,
    required this.onSetSound,
    this.auth,
    this.repository,
  });

  @override
  State<RootOrchestrator> createState() => _RootOrchestratorState();
}

class _RootOrchestratorState extends State<RootOrchestrator> {
  bool _splashDone = false;
  AppRoute _route = AppRoute.landing;
  String? _publicCertificateId;

  /// The signed-in learner and the UID of their account. Both or neither.
  UserSession? _user;
  String? _uid;
  CurriculumModule? _activeModule;
  LanguageTrack _leagueMapTrack = LanguageTrack.python;

  late final RewardedAdService _rewardedAdService;
  late final UserRepository _userRepository;
  StreamSubscription<UserSession?>? _userSyncSubscription;

  /// What friends and the leaderboard currently see of this learner.
  Map<String, Object?>? _publishedProfile;
  bool _pendingReferralRedeeming = false;

  @override
  void initState() {
    super.initState();
    _publicCertificateId = CertificateLink.certificateIdFromLaunchUrl();
    if (_publicCertificateId != null) _route = AppRoute.publicCertificate;
    _userRepository = widget.repository ?? UserRepository();
    _rewardedAdService = RewardedAdService()..initialize();
    _loadPersistedSession();
  }

  @override
  void dispose() {
    _userSyncSubscription?.cancel();
    _rewardedAdService.dispose();
    super.dispose();
  }

  Future<void> _loadPersistedSession() async {
    if (_publicCertificateId != null) return;
    final currentUser = _firebaseUser;

    // A local cache is not an account. Old demo sessions must never reopen the
    // learning hub without a live Firebase identity.
    if (currentUser == null) {
      await SessionPersistence.clearSession();
      return;
    }

    await _openAccount(
      currentUser,
      email: currentUser.email ?? currentUser.uid,
      name: currentUser.displayName,
      photoUrl: currentUser.photoURL,
    );
  }

  /// Opens the learning hub for a signed-in account, with its stored progress
  /// and whatever this device has not saved yet.
  Future<void> _openAccount(
    User account, {
    required String email,
    String? name,
    String? photoUrl,
  }) async {
    final uid = account.uid;
    final cached = await SessionPersistence.loadSession(accountId: uid);
    var user = (cached ?? UserSession(email: email)).copyWith(
      email: email,
      name: name,
      photoUrl: photoUrl,
    );
    try {
      user = await _userRepository.syncUserSession(uid, user);
    } catch (error) {
      // Keep the authenticated UI usable during a transient Firestore outage;
      // the real Firebase identity still remains the gate.
      debugPrint('Firestore sync failed during sign-in: $error');
      user = user.withActivity();
    }
    if (!mounted) return;

    _uid = uid;
    _publishedProfile = null;
    _setUser(user);
    setState(() {
      _route = AppRoute.home;
      _splashDone = true;
    });
    _startUserSync(uid);
    _save(
      'Referral link',
      () => _userRepository.reconcileReferralFriendLink(uid),
    );
    unawaited(_maybeRedeemPendingReferral(uid));
  }

  /// Completes an invite-link referral (`?ref=CODE` on the hosted web app)
  /// once the invitee is signed in and their Firestore profile exists.
  /// Best-effort: failures surface as a snack and never block navigation.
  Future<void> _maybeRedeemPendingReferral(String uid) async {
    if (_pendingReferralRedeeming) return;
    if (_user!.referralRewardClaimed) {
      ReferralLink.consumePendingCode();
      return;
    }
    // Keep the launch code until a successful transaction. A temporary
    // connection error should leave it available in the Friends screen for a
    // safe retry instead of silently losing the referral.
    final code = ReferralLink.pendingCode;
    if (code == null || code == _userRepository.referralCodeForUid(uid)) {
      if (code != null) ReferralLink.consumePendingCode();
      return;
    }
    _pendingReferralRedeeming = true;
    try {
      final updated = await _userRepository.redeemReferralCode(uid, code);
      ReferralLink.consumePendingCode();
      _showAccount(uid, updated);
      _showMessage(
        'Referral applied — you and your friend each earned +50 XP.',
      );
    } on ReferralException catch (error) {
      _showMessage(error.message);
    } catch (error) {
      debugPrint('Referral auto-redeem failed: $error');
    } finally {
      _pendingReferralRedeeming = false;
    }
  }

  User? get _firebaseUser {
    try {
      return (widget.auth ?? FirebaseAuth.instance).currentUser;
    } catch (_) {
      return null;
    }
  }

  void _startUserSync(String uid) {
    _userSyncSubscription?.cancel();
    _userSyncSubscription = _userRepository.streamUserFromFirestore(uid).listen(
      (account) {
        if (account == null) return;
        _showAccount(uid, account);
        unawaited(_publishProfile(uid, account));
      },
      onError: (Object error) =>
          debugPrint('Firestore user stream failed: $error'),
    );
  }

  /// Keeps the public profile in step with [account], as Firestore has it.
  Future<void> _publishProfile(String uid, UserSession account) async {
    final fields = UserRepository.publicFieldsOf(account);
    if (mapEquals(fields, _publishedProfile)) return;
    _publishedProfile = fields;
    try {
      await _userRepository.publishProfile(uid, account);
    } catch (error) {
      debugPrint('Public profile was not updated: $error');
      // Let the next change try again.
      if (identical(_publishedProfile, fields)) _publishedProfile = null;
    }
  }

  /// Shows [account] as Firestore has it, plus what this device has not saved
  /// yet. Ignores answers that arrive after the learner has signed out.
  void _showAccount(String uid, UserSession account) {
    if (!mounted || _uid != uid) return;
    _setUser(account.withUnsyncedProgress(_user!));
  }

  void _setUser(UserSession user) {
    setState(() => _user = user);
    unawaited(SessionPersistence.saveSession(user, accountId: _uid));
  }

  /// Saves in the background. The change is on screen already, and if saving
  /// fails, the next sign-in tries again.
  void _save(String what, Future<void> Function() write) async {
    try {
      await write();
    } catch (error) {
      debugPrint('$what was not saved: $error');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _login(String email, {String? name, String? photoUrl}) async {
    final currentUser = _firebaseUser;
    if (currentUser == null) {
      if (!mounted) return;
      setState(() => _route = AppRoute.auth);
      _showMessage('Create or sign in to your account first.');
      return;
    }
    await _openAccount(
      currentUser,
      email: email,
      name: name,
      photoUrl: photoUrl,
    );
  }

  /// The next puzzle to resume: the first uncleared lesson in the public
  /// track order, then in that track's explicit lesson order.
  CurriculumModule? get _nextModule {
    for (final track in LanguageTrack.values) {
      for (final module in Curriculum.modulesForTrack(track)) {
        if (!_user!.completedModuleIds.contains(module.id)) return module;
      }
    }
    return null;
  }

  void _logout() {
    _userSyncSubscription?.cancel();
    _userSyncSubscription = null;
    GoogleAuthService.signOut(); // fire-and-forget; no-op for email sessions
    unawaited(SessionPersistence.clearSession(accountId: _uid));
    setState(() {
      _user = null;
      _uid = null;
      _route = AppRoute.auth;
    });
  }

  void _launchModule(CurriculumModule module) {
    setState(() {
      _activeModule = module;
      _route = AppRoute.game;
    });
  }

  /// Returns from a game (win or quit) to the Home hub, so the player lands
  /// back on an up-to-date view of their XP, streak, league, and next puzzle.
  void _returnToHub() {
    setState(() {
      _activeModule = null;
      _route = AppRoute.home;
    });
  }

  /// Spends XP on a Streak Freeze, and returns what to tell the learner.
  Future<String> _purchaseStreakFreeze() async {
    const cost = UserRepository.streakFreezeCost;
    final uid = _uid!;
    try {
      final updated = await _userRepository.purchaseStreakFreeze(uid);
      if (updated == null) {
        return 'Not enough XP for a Streak Freeze ($cost needed).';
      }
      _showAccount(uid, updated);
      return 'Streak Freeze purchased! ($cost XP spent)';
    } catch (error) {
      debugPrint('Streak Freeze purchase failed: $error');
      return 'Could not buy a Streak Freeze right now. Try again.';
    }
  }

  /// Unlocks a hint with a rewarded ad: AdMob on Android and iOS, the AdSense
  /// H5 Games placement on the web. Closing the ad early unlocks nothing. When
  /// there is no ad to show, as on desktop or behind an ad blocker, the hint
  /// is free, because nobody should stay stuck over a missing ad.
  Future<void> _unlockHint({
    required VoidCallback onGranted,
    required VoidCallback onCancelled,
  }) async {
    void unlockFree(String reason) {
      debugPrint('Hint unlocked without an ad: $reason');
      onGranted();
    }

    void onDismissed() {
      onCancelled();
      _showMessage('Watch the full ad to unlock the hint.');
    }

    if (const bool.fromEnvironment('DEBUG_HINT_FLOW')) {
      unlockFree('DEBUG_HINT_FLOW is set.');
    } else if (RewardedAdService.isSupported) {
      await _rewardedAdService.showRewardedAd(
        onLoading: () => _showMessage('Preparing your rewarded hint...'),
        onRewarded: onGranted,
        onDismissed: onDismissed,
        onUnavailable: unlockFree,
      );
    } else if (await AdSenseRewarded.waitUntilAvailable()) {
      AdSenseRewarded.showRewardedAd(
        onRewarded: onGranted,
        onDismissed: onDismissed,
        onUnavailable: unlockFree,
      );
    } else {
      unlockFree('There is no ad network on this device.');
    }
  }

  /// Saves a solved level and opens what comes after it. Cybersecurity rooms
  /// return to their League Map tab; the other tracks keep auto-progression.
  Future<void> _handleModuleWin(LevelResult result) async {
    final module = result.module;
    final uid = _uid!;
    final score = (await ApiService.syncLevelComplete(
      baseXp: module.xpReward,
      linesUsed: result.linesUsed,
      executionMs: result.executionMs,
      moduleId: module.id,
    )).finalScore;

    try {
      final updated = await _userRepository.recordModuleCompletion(
        uid: uid,
        module: module,
        score: score,
        linesUsed: result.linesUsed,
        executionMs: result.executionMs,
        activity: result.activity,
      );
      _showAccount(uid, updated);
      _save('Activity', () => _userRepository.recordActivity(uid));
      _save(
        'Code Golf entry',
        () => _userRepository.submitCodeGolfEntry(
          uid: uid,
          user: updated,
          module: module,
          source: result.sourceCode ?? '',
          score: score,
          executionMs: result.executionMs,
        ),
      );
    } catch (error) {
      debugPrint('Module completion sync failed: $error');
      if (!mounted || _uid != uid) return;
      _setUser(
        _user!
            .withCompletion(
              module,
              score: score,
              linesUsed: result.linesUsed,
              executionMs: result.executionMs,
              activity: result.activity,
            )
            .withActivity(),
      );
    }

    // The learner may have left while this was saving.
    if (!mounted || _route != AppRoute.game || _activeModule != module) return;
    setState(() {
      if (module.track == LanguageTrack.cybersecurity) {
        _activeModule = null;
        _leagueMapTrack = LanguageTrack.cybersecurity;
        _route = AppRoute.leagueMap;
      } else {
        final trackModules = Curriculum.modulesForTrack(module.track);
        final index = trackModules.indexOf(module);
        final nextModule = (index >= 0 && index < trackModules.length - 1)
            ? trackModules[index + 1]
            : null;
        if (nextModule != null) {
          _activeModule = nextModule;
          _route = AppRoute.game;
        } else {
          _activeModule = null;
          _route = AppRoute.home;
        }
      }
    });
  }

  void _saveActivity(String moduleId, ModuleActivity activity) {
    final uid = _uid!;
    _setUser(_user!.withModuleActivity(moduleId, activity));
    _save(
      'Level activity',
      () => _userRepository.saveModuleActivity(uid, moduleId, activity),
    );
  }

  void _saveRoomProgress(String moduleId, CyberRoomProgress progress) {
    final uid = _uid!;
    _setUser(_user!.withCyberRoomProgress(moduleId, progress));
    _save(
      'Room progress',
      () => _userRepository.saveCyberRoomProgress(uid, moduleId, progress),
    );
  }

  void _awardBadge(String badge) {
    if (_user!.badges.contains(badge)) return;
    final uid = _uid!;
    _setUser(_user!.withBadge(badge));
    _save('Badge', () => _userRepository.awardBadge(uid, badge));
  }

  @override
  Widget build(BuildContext context) {
    // Show animated splash once on first launch.
    if (!_splashDone) {
      return SplashScreen(onComplete: () => setState(() => _splashDone = true));
    }

    // Wrap every route in a smooth fade+scale transition.
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 420),
      transitionBuilder: (child, animation) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.965, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
      // Every level gets a screen of its own, also right after another one.
      child: KeyedSubtree(
        key: ValueKey((_route, _activeModule?.id)),
        child: _buildRoute(_route),
      ),
    );
  }

  Widget _buildRoute(AppRoute route) {
    final publicRoute =
        route == AppRoute.landing ||
        route == AppRoute.auth ||
        route == AppRoute.signup ||
        route == AppRoute.forgotPassword ||
        route == AppRoute.publicCertificate;
    if (_user == null && !publicRoute) {
      return AuthScreen(
        onLogin: _login,
        onBack: () => setState(() => _route = AppRoute.landing),
        onCreateAccount: () => setState(() => _route = AppRoute.signup),
        onForgotPassword: () =>
            setState(() => _route = AppRoute.forgotPassword),
      );
    }
    switch (route) {
      case AppRoute.landing:
        return LandingScreen(
          onGetStarted: () => setState(() => _route = AppRoute.auth),
          onSignUp: () => setState(() => _route = AppRoute.signup),
        );

      case AppRoute.auth:
        return AuthScreen(
          onLogin: _login,
          onBack: () => setState(() => _route = AppRoute.landing),
          onCreateAccount: () => setState(() => _route = AppRoute.signup),
          onForgotPassword: () =>
              setState(() => _route = AppRoute.forgotPassword),
        );

      case AppRoute.signup:
        return SignUpScreen(
          onRegister: _login,
          onBackToLogin: () => setState(() => _route = AppRoute.auth),
        );

      case AppRoute.forgotPassword:
        return ForgotPasswordScreen(
          onBackToLogin: () => setState(() => _route = AppRoute.auth),
          onSendResetLink: EmailAuthService.sendPasswordResetLink,
        );

      case AppRoute.home:
        return HomeDashboardScreen(
          user: _user!,
          nextModule: _nextModule,
          onResume: _launchModule,
          onOpenMap: () => setState(() {
            _leagueMapTrack = LanguageTrack.python;
            _route = AppRoute.leagueMap;
          }),
          onOpenCodeGolf: () => setState(() => _route = AppRoute.codeGolf),
          onOpenLeaderboard: () => setState(() => _route = AppRoute.dashboard),
          onOpenProfile: () => setState(() => _route = AppRoute.profile),
          onOpenFriends: () => setState(() => _route = AppRoute.friends),
          onOpenCertificates: () =>
              setState(() => _route = AppRoute.certificates),
          onOpenReport: () =>
              setState(() => _route = AppRoute.performanceReport),
          onOpenSettings: () => setState(() => _route = AppRoute.settings),
          onLogout: _logout,
        );

      case AppRoute.codeGolf:
        return CodeGolfScreen(
          user: _user!,
          uid: _uid,
          repository: _userRepository,
          onBack: () => setState(() => _route = AppRoute.home),
        );

      case AppRoute.profile:
        return ProfileScreen(
          user: _user!,
          uid: _uid,
          repository: _userRepository,
          onPurchaseStreakFreeze: _purchaseStreakFreeze,
          onOpenFriends: () => setState(() => _route = AppRoute.friends),
          onOpenCertificates: () =>
              setState(() => _route = AppRoute.certificates),
          onBack: () => setState(() => _route = AppRoute.home),
        );

      case AppRoute.friends:
        return FriendsScreen(
          user: _user!,
          uid: _uid,
          repository: _userRepository,
          onUserUpdated: (account) => _showAccount(_uid!, account),
          onBack: () => setState(() => _route = AppRoute.home),
        );

      case AppRoute.certificates:
        return CertificatesScreen(
          user: _user!,
          uid: _uid,
          repository: _userRepository,
          onBack: () => setState(() => _route = AppRoute.home),
        );

      case AppRoute.publicCertificate:
        return PublicCertificateScreen(
          certificateId: _publicCertificateId!,
          repository: _userRepository,
          onBack: () => setState(() => _route = AppRoute.landing),
        );

      case AppRoute.settings:
        return SettingsScreen(
          user: _user!,
          darkMode: widget.darkMode,
          soundEnabled: widget.soundEnabled,
          onSetDarkMode: widget.onSetDarkMode,
          onSetSound: widget.onSetSound,
          onLogout: _logout,
          onBack: () => setState(() => _route = AppRoute.home),
        );

      case AppRoute.leagueMap:
        return LeagueMapScreen(
          user: _user!,
          onLaunch: _launchModule,
          onBack: () => setState(() => _route = AppRoute.home),
          initialTrack: _leagueMapTrack,
        );

      case AppRoute.dashboard:
        return DashboardScreen(
          user: _user!,
          uid: _uid,
          repository: _userRepository,
          onLogout: _logout,
          onLaunchModule: _launchModule,
          onBack: () => setState(() => _route = AppRoute.home),
        );

      case AppRoute.performanceReport:
        return PerformanceReportScreen(
          user: _user!,
          uid: _uid,
          repository: _userRepository,
          onBack: () => setState(() => _route = AppRoute.home),
        );

      case AppRoute.game:
        final module = _activeModule!;
        return LevelScreen(
          module: module,
          user: _user!,
          unlockHint: _unlockHint,
          onWin: _handleModuleWin,
          onActivity: (activity) => _saveActivity(module.id, activity),
          onRoomProgress: (progress) => _saveRoomProgress(module.id, progress),
          onBadgeAwarded: _awardBadge,
          onBack: _returnToHub,
        );
    }
  }
}
