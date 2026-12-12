import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:ui' show ImageFilter;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import 'package:pesaflow/core/boot/boot_controller.dart';
import 'package:pesaflow/core/boot/lock_gate.dart';
import 'package:pesaflow/core/router/app_router.dart';
import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/l10n/app_localizations.dart';
import 'package:pesaflow/core/theme/motion_constants.dart';
import 'package:pesaflow/core/utils/pesaflow_icons.dart';
import 'package:pesaflow/data/repositories/budget_repository.dart';
import 'package:pesaflow/data/repositories/settings_repository.dart';
import 'package:pesaflow/data/database/database_providers.dart';
import 'package:pesaflow/domain/sms/pending_review_notifier.dart';
import 'package:pesaflow/domain/sms/sms_processor.dart';
import 'package:pesaflow/presentation/common/widgets/modern_dialog.dart';
import 'package:pesaflow/presentation/common/widgets/sms_review_dialog.dart';
import 'package:pesaflow/presentation/common/widgets/command_palette.dart';
import 'package:pesaflow/presentation/state/palette_provider.dart';
import 'package:pesaflow/presentation/state/state_providers.dart';
import 'package:pesaflow/data/repositories/recurring_transaction_repository.dart';
import 'package:pesaflow/services/budget_alert_service.dart';
import 'package:pesaflow/services/savings_reminder_service.dart';
import 'package:pesaflow/services/sms_background_service.dart';
import 'package:pesaflow/services/notification_service.dart';
import 'package:pesaflow/services/lock_screen_service.dart';
import 'package:pesaflow/services/loan_reminder_service.dart';
import 'package:pesaflow/services/background_scheduler_service.dart';
import 'package:pesaflow/services/daily_summary_service.dart';
import 'package:pesaflow/data/seed/default_data.dart';
import 'package:pesaflow/presentation/splash/splash_gate.dart';

import 'package:pesaflow/core/utils/spacing.dart';
import 'package:pesaflow/core/utils/context_extensions.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: PesaFlowApp()));
}

class PesaFlowApp extends ConsumerStatefulWidget {
  const PesaFlowApp({super.key});

  @override
  ConsumerState<PesaFlowApp> createState() => _PesaFlowAppState();
}

class _PesaFlowAppState extends ConsumerState<PesaFlowApp>
    with WidgetsBindingObserver {
  static const _notificationChannel = MethodChannel(
    'pesaflow/notification_listener',
  );
  bool _isAuthenticated = false;

  /// Owns the boot stage the branded splash renders. A watchdog guarantees it
  /// can never trap the user if boot stalls on a platform channel.
  final BootController _bootController = BootController();

  /// Flips only when the splash has finished its handoff. Lock and review
  /// overlays gate on this so neither can appear over the splash.
  bool _splashDismissed = false;

  /// Guards the first-run route so it fires at most once.
  bool _onboardingRouted = false;

  Timer? _bootWatchdog;

  /// Flips only after the whole boot sequence (seeding, SMS catch-up, all
  /// reminder checks and biometric unlock) has finished. The SMS review
  /// dialog is gated on this so it can never interrupt the splash, onboarding
  /// or the lock screen — pending items stay reachable via the dashboard's
  /// review badge in the meantime.
  bool _readyForReviewPrompt = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    _bootWatchdog = Timer(const Duration(seconds: 5), () {
      if (mounted && !_bootController.isReady) _bootController.stall();
    });

    // Register notification listener method channel handler
    _notificationChannel.setMethodCallHandler((call) async {
      if (call.method == 'onSmsNotification') {
        final raw = call.arguments as String?;
        if (raw != null) {
          try {
            final decoded = jsonDecode(raw);
            if (decoded is! Map<String, dynamic>) return;
            await _handleSmsNotification(
              sender: decoded['sender'] as String? ?? '',
              body: decoded['body'] as String? ?? '',
            );
          } catch (e) {
            developer.log(
              'Failed to decode SMS notification: $e',
              name: 'SmsNotification',
            );
          }
        }
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _bootController.setStage(BootStage.openingLedger);
      try {
        await ref.read(budgetRepositoryProvider).checkAndCloseExpiredPeriods();
      } catch (_) {
        // Silently handle — budgets may not exist yet
      }
      if (!mounted) return;

      // Seed default data so new users see a non-empty dashboard
      _bootController.setStage(BootStage.preparing);
      try {
        final db = ref.read(databaseProvider);
        await DefaultSeeder(db).seedIfNeeded();
      } catch (e) {
        developer.log('Default seeding failed: $e', name: 'AppLaunch');
      }
      if (!mounted) return;

      // Single first-run flow: the route-based OnboardingScreen handles
      // account selection, SMS permission, and demo seeding.
      _bootController.setStage(BootStage.finishing);
      var needsOnboarding = false;
      try {
        needsOnboarding = !await ref
            .read(settingsRepositoryProvider)
            .isOnboardingComplete();
      } catch (e) {
        developer.log('Onboarding check failed: $e', name: 'AppLaunch');
      }
      if (!mounted) return;

      // The entry route is decided — boot may hand off to the splash.
      _bootController.ready();
      if (needsOnboarding && !_onboardingRouted) {
        _onboardingRouted = true;
        appRouter.go('/onboarding');
        return;
      }

      // Request POST_NOTIFICATIONS permission (Android 13+)
      try {
        await _notificationChannel.invokeMethod('requestPostNotifications');
        developer.log(
          'POST_NOTIFICATIONS permission requested',
          name: 'AppLaunch',
        );
      } catch (e) {
        developer.log(
          'POST_NOTIFICATIONS request failed: $e',
          name: 'AppLaunch',
        );
      }

      // Initialize background SMS listeners and registration
      try {
        await ref.read(smsBackgroundServiceProvider).initialize();
        developer.log(
          'Background SMS service initialized successfully',
          name: 'AppLaunch',
        );
      } catch (e) {
        developer.log(
          'Failed to initialize SMS background service: $e',
          name: 'AppLaunch',
        );
      }

      // Process any SMS notifications captured while app was killed
      await _processPendingSms();

      // Check budget thresholds and send alerts if needed
      try {
        await ref.read(budgetAlertServiceProvider).checkAllBudgets();
      } catch (e) {
        developer.log('Budget alert check failed: $e', name: 'AppLaunch');
      }

      // Check savings reminder — alert if no saving activity in 7+ days
      try {
        await ref.read(savingsReminderServiceProvider).checkAndSendReminder();
      } catch (e) {
        developer.log('Savings reminder check failed: $e', name: 'AppLaunch');
      }

      // Check for upcoming recurring bill renewals
      try {
        final recRepo = ref.read(recurringTransactionRepositoryProvider);
        final notif = ref.read(notificationServiceProvider);
        final recs = await recRepo.getAll();
        await notif.checkSubscriptionRenewals(
          subs: recs
              .where((r) => r.status == 'active' && r.type == 'expense')
              .map(
                (r) => (
                  name: r.description ?? 'Recurring Bill',
                  amountCents: r.amount,
                  nextDueDate: r.nextDate,
                ),
              )
              .toList(),
        );
      } catch (e) {
        developer.log('Recurring renewal check failed: $e', name: 'AppLaunch');
      }

      // Check loan payment due dates and send reminders
      try {
        await ref.read(loanReminderServiceProvider).checkLoanDueDates();
      } catch (e) {
        developer.log('Loan due date check failed: $e', name: 'AppLaunch');
      }

      // Check yesterday's spending summary
      try {
        await ref.read(dailySummaryServiceProvider).checkDailySummary();
      } catch (e) {
        developer.log('Daily summary check failed: $e', name: 'AppLaunch');
      }

      // Schedule recurring background notifications (budgets, savings, daily)
      try {
        await ref.read(backgroundSchedulerProvider).scheduleAll();
      } catch (e) {
        developer.log('Background scheduler failed: $e', name: 'AppLaunch');
      }

      // Check if Notification Access is enabled; if not, prompt once
      await _checkNotificationAccess();

      // Boot is fully settled — only now may an SMS review dialog appear.
      if (mounted) setState(() => _readyForReviewPrompt = true);
    });
  }

  Future<void> _handleSmsNotification({
    required String sender,
    required String body,
  }) async {
    if (sender.isEmpty || body.isEmpty) return;
    try {
      final processor = ref.read(smsProcessorProvider);
      await processor.processSms(sender, body, DateTime.now());
    } catch (e) {
      developer.log(
        'Notification listener SMS processing failed: $e',
        name: 'SmsNotification',
      );
    }
  }

  Future<void> _processPendingSms() async {
    try {
      final result = await _notificationChannel.invokeMethod<List<dynamic>>(
        'getPendingSms',
      );
      if (result == null || result.isEmpty) return;
      developer.log(
        'Processing ${result.length} pending SMS from notification listener',
        name: 'SmsNotification',
      );
      for (final raw in result) {
        if (raw is! String) continue;
        try {
          final decoded = jsonDecode(raw);
          if (decoded is! Map<String, dynamic>) continue;
          await _handleSmsNotification(
            sender: decoded['sender'] as String? ?? '',
            body: decoded['body'] as String? ?? '',
          );
        } catch (e) {
          developer.log(
            'Failed to process pending SMS: $e',
            name: 'SmsNotification',
          );
        }
      }
      await _notificationChannel.invokeMethod('clearPendingSms');
      developer.log('Cleared pending SMS queue', name: 'SmsNotification');
    } catch (e) {
      developer.log(
        'Pending SMS retrieval failed: $e',
        name: 'SmsNotification',
      );
    }
  }

  Future<void> _checkNotificationAccess() async {
    if (!mounted) return;
    try {
      final dismissed = await ref
          .read(settingsRepositoryProvider)
          .getSetting('notification_access_prompt_dismissed');
      if (dismissed == 'true') return;

      final enabled = await _notificationChannel.invokeMethod<bool>(
        'isNotificationListenerEnabled',
      );
      if (enabled == true) return;

      developer.log(
        'Notification Access not enabled — prompting user',
        name: 'AppLaunch',
      );
      if (!mounted) return;
      await ModernDialog.showCustom(
        context: context,
        barrierDismissible: false,
        child: Builder(
          builder: (dialogCtx) => Material(
            color: Colors.transparent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  context.l10n.enable_notification_access,
                  style: Theme.of(dialogCtx).textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                Text(
                  context.l10n.notification_access_body,
                  style: Theme.of(dialogCtx).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogCtx).pop(),
                      child: Text(context.l10n.remind_later),
                    ),
                    TextButton(
                      onPressed: () async {
                        await ref
                            .read(settingsRepositoryProvider)
                            .setSetting(
                              'notification_access_prompt_dismissed',
                              'true',
                            );
                        if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                      },
                      child: Text(context.l10n.dont_show_again),
                    ),
                    FilledButton(
                      onPressed: () async {
                        await _notificationChannel.invokeMethod(
                          'openNotificationListenerSettings',
                        );
                        if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                      },
                      child: Text(context.l10n.open_settings),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      developer.log('Notification access check failed: $e', name: 'AppLaunch');
    }
  }

  /// Called once by [PesaSplash] when its handoff beat lands.
  ///
  /// The boot chain does not dismiss the splash; it only reports readiness.
  /// Biometrics run after the first post-handoff frame so the lock overlay
  /// never collides with the splash's fade-out.
  void _onSplashComplete() {
    if (!mounted || _splashDismissed) return;
    setState(() => _splashDismissed = true);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _triggerBiometricAuthIfNeeded(),
    );
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent) {
      final ctrl =
          HardwareKeyboard.instance.isControlPressed ||
          HardwareKeyboard.instance.isMetaPressed;
      final paletteOpen = ref.read(paletteVisibilityProvider);
      if (ctrl && event.logicalKey == LogicalKeyboardKey.keyK) {
        ref.read(paletteVisibilityProvider.notifier).toggle();
        return true;
      }
      if (paletteOpen && event.logicalKey == LogicalKeyboardKey.escape) {
        ref.read(paletteVisibilityProvider.notifier).hide();
        return true;
      }
    }
    return false;
  }

  @override
  void dispose() {
    _bootWatchdog?.cancel();
    _bootController.dispose();
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      setState(() {
        _isAuthenticated = false;
      });
    } else if (state == AppLifecycleState.resumed) {
      if (!_splashDismissed) return;
      _triggerBiometricAuthIfNeeded();
    }
  }

  Future<void> _triggerBiometricAuthIfNeeded() async {
    if (!_splashDismissed) return;
    final lockEnabled = ref.read(appLockEnabledProvider).value ?? false;
    if (lockEnabled && !_isAuthenticated) {
      await _authenticate();
    }
  }

  Future<void> _authenticate() async {
    final localAuth = LocalAuthentication();
    try {
      final isSupported = await localAuth.isDeviceSupported();
      final canCheckBiometrics = await localAuth.canCheckBiometrics;
      if (!isSupported && !canCheckBiometrics) {
        setState(() {
          _isAuthenticated = true;
        });
        return;
      }

      final authenticated = await localAuth.authenticate(
        localizedReason: 'Authenticate to unlock PesaFlow',
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );

      if (authenticated) {
        setState(() {
          _isAuthenticated = true;
        });
      }
    } catch (e) {
      developer.log(
        'Biometric authentication failed: $e',
        name: 'BiometricLock',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Themes are built once and cached on AppTheme. Nothing is derived from a
    // seed here — the hand-picked palette in AppTheme is the only source, so
    // the brand accent, the finance semantics and the surface ladder are
    // guaranteed to be the values the design system actually specifies.
    final lockEnabled = ref.watch(appLockEnabledProvider).value ?? false;
    final showLockOverlay = shouldShowLockOverlay(
      splashDismissed: _splashDismissed,
      lockEnabled: lockEnabled,
      authenticated: _isAuthenticated,
    );
    final mode = ref.watch(themeModeProvider);

    ref.listen(netWorthProvider, (prev, next) {
      final enabled = ref.read(lockScreenBalanceEnabledProvider).value ?? false;
      ref
          .read(lockScreenServiceProvider)
          .showBalanceNotification(next, isEnabled: enabled);
    });
    ref.listen(lockScreenBalanceEnabledProvider, (prev, next) {
      final balance = ref.read(netWorthProvider);
      ref
          .read(lockScreenServiceProvider)
          .showBalanceNotification(balance, isEnabled: next.value ?? false);
    });

    return MaterialApp.router(
      title: 'PesaFlow',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: mode,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: appRouter,
      scrollBehavior: const AppScrollBehavior(),
      builder: (context, child) {
        final isLight =
            mode == ThemeMode.light ||
            (mode == ThemeMode.system &&
                MediaQuery.platformBrightnessOf(context) == Brightness.light);
        final systemOverlay = isLight
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: systemOverlay.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarContrastEnforced: false,
            systemStatusBarContrastEnforced: false,
          ),
          child: Listener(
            onPointerDown: (_) {
              final currentFocus = FocusScope.of(context);
              if (!currentFocus.hasPrimaryFocus &&
                  currentFocus.focusedChild != null) {
                currentFocus.unfocus();
              }
            },
            behavior: HitTestBehavior.translucent,
            child: ScrollConfiguration(
              behavior: CupertinoScrollBehavior(),
              child: SplashGate(
                bootController: _bootController,
                dismissed: _splashDismissed,
                onComplete: _onSplashComplete,
                child: Stack(
                  children: [
                    child ?? const SizedBox.shrink(),
                    _PendingReviewOverlay(
                      enabled:
                          _splashDismissed &&
                          _readyForReviewPrompt &&
                          !showLockOverlay,
                    ),
                    if (showLockOverlay)
                      Positioned.fill(
                        child: Container(
                          color: Colors.black.withValues(alpha: 0.85),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                            child: Center(
                              child: SingleChildScrollView(
                                padding: EdgeInsets.symmetric(
                                  horizontal:
                                      MediaQuery.sizeOf(context).width < 400
                                      ? 16
                                      : 32,
                                  vertical: 32,
                                ),
                                child: Card(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(24),
                                    side: BorderSide(
                                      color: Colors.white.withValues(
                                        alpha: 0.12,
                                      ),
                                      width: 1,
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(kSpacing32),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Semantics(
                                          label: 'App locked',
                                          child: Container(
                                            padding: const EdgeInsets.all(
                                              kSpacing16,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF3C4550)
                                                  .withValues(alpha: 0.15),
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    AppTheme.squircleRadius(80),
                                                  ),
                                            ),
                                            child: const Icon(
                                              PesaFlowIcons.lock,
                                              color: Color(0xFF3C4550),
                                              size: 48,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: kSpacing24),
                                        Text(
                                          context.l10n.app_locked_title,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge!
                                              .copyWith(
                                                fontWeight: FontWeight.bold,
                                                color: Colors.white,
                                              ),
                                        ),
                                        const SizedBox(height: kSpacing8),
                                        Text(
                                          context.l10n.auth_required_message,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall!
                                              .copyWith(
                                                color: Colors.grey[400],
                                              ),
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: kSpacing32),
                                        FilledButton.icon(
                                          onPressed: _authenticate,
                                          icon: const Icon(
                                            PesaFlowIcons.biometric,
                                          ),
                                          label: Text(context.l10n.unlock_app),
                                          style: FilledButton.styleFrom(
                                            backgroundColor: const Color(
                                              0xFF3C4550,
                                            ),
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 24,
                                              vertical: 14,
                                            ),
                                            minimumSize: const Size(200, 48),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    AnimatedSwitcher(
                      duration: MotionTokens.durationDismiss,
                      reverseDuration: MotionTokens.durationExit,
                      switchInCurve: MotionTokens.curveEntrance,
                      switchOutCurve: MotionTokens.curveExit,
                      transitionBuilder: (child, animation) {
                        return FadeTransition(
                          opacity: animation,
                          child: ScaleTransition(
                            scale: Tween<double>(
                              begin: 0.96,
                              end: 1.0,
                            ).animate(animation),
                            child: child,
                          ),
                        );
                      },
                      child: ref.watch(paletteVisibilityProvider)
                          ? const CommandPalette(
                              key: ValueKey('command_palette'),
                            )
                          : const SizedBox.shrink(
                              key: ValueKey('empty_palette'),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Overlay widget that listens for pending SMS transactions needing category
/// assignment. It stays inert until [enabled] is true (boot finished, user
/// unlocked, onboarding bypassed), so a review prompt can never land on top of
/// the splash, the onboarding flow or the lock screen. Pending items remain
/// visible through the dashboard review badge in the meantime.
class _PendingReviewOverlay extends ConsumerStatefulWidget {
  final bool enabled;

  const _PendingReviewOverlay({required this.enabled});

  @override
  ConsumerState<_PendingReviewOverlay> createState() =>
      _PendingReviewOverlayState();
}

class _PendingReviewOverlayState extends ConsumerState<_PendingReviewOverlay> {
  Timer? _deferredShow;
  bool _dialogOpen = false;

  @override
  void initState() {
    super.initState();
    _scheduleShow(deferred: true);
  }

  @override
  void didUpdateWidget(covariant _PendingReviewOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && !oldWidget.enabled) {
      // Boot just settled: let the dashboard settle for one beat before the
      // review prompt so the user sees where they are first.
      _scheduleShow(deferred: true);
    } else if (!widget.enabled && oldWidget.enabled) {
      _deferredShow?.cancel();
    }
  }

  @override
  void dispose() {
    _deferredShow?.cancel();
    super.dispose();
  }

  void _scheduleShow({required bool deferred}) {
    _deferredShow?.cancel();
    if (!widget.enabled) return;
    void show() {
      if (!mounted || !widget.enabled) return;
      _showReviewIfNeeded();
    }

    if (deferred) {
      _deferredShow = Timer(
        MotionTokens.durationNormal + const Duration(milliseconds: 300),
        show,
      );
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => show());
    }
  }

  void _showReviewIfNeeded() {
    if (_dialogOpen || !widget.enabled || !mounted) return;
    final pendingItem = ref.read(pendingReviewProvider);
    if (pendingItem == null) return;
    _dialogOpen = true;
    ModernDialog.showCustom(
      context: context,
      barrierDismissible: true,
      child: SmsReviewDialog(item: pendingItem),
    ).whenComplete(() {
      _dialogOpen = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(pendingReviewProvider, (prev, next) {
      if (next != null && prev != next) {
        // A new SMS arrived while the app is live — prompt promptly, but only
        // if boot has settled. At boot the deferred check handles existing
        // items so they don't cut across the splash/onboarding.
        _scheduleShow(deferred: false);
      }
    });
    return const SizedBox.shrink();
  }
}

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    if (details.direction == AxisDirection.left ||
        details.direction == AxisDirection.right) {
      return child;
    }
    return super.buildScrollbar(context, child, details);
  }
}
