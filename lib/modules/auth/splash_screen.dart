import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../core/blocs/auth/auth_bloc.dart';
import '../../core/theme/app_colors.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  // ── Welcome ────────────────────────────────────────────────────────────────
  late AnimationController _welcomeCtrl;
  late Animation<Offset> _welcomeSlide;
  late Animation<double> _welcomeScale;

  // ── "To" ───────────────────────────────────────────────────────────────────
  late AnimationController _toCtrl;
  late Animation<Offset> _toSlide;
  late Animation<double> _toScale;

  // ── Logo ───────────────────────────────────────────────────────────────────
  late AnimationController _logoCtrl;
  late Animation<double> _logoScale;

  // ── Company title ──────────────────────────────────────────────────────────
  late AnimationController _titleCtrl;
  late Animation<Offset> _titleSlide;
  late Animation<double> _titleFade;

  // ── Loading dots ───────────────────────────────────────────────────────────
  late AnimationController _dotsCtrl;
  late Animation<double> _dotsFade;

  bool _navigationScheduled = false;
  bool _sequenceCompleted = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ));
    _buildControllers();
    _runSequence();
  }

  void _buildControllers() {
    // Welcome — slides in from top with spring bounce
    _welcomeCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900));
    _welcomeSlide = Tween<Offset>(
            begin: const Offset(0.0, -2.4), end: Offset.zero)
        .animate(
            CurvedAnimation(parent: _welcomeCtrl, curve: Curves.elasticOut));
    _welcomeScale = Tween<double>(begin: 0.4, end: 1.0).animate(
        CurvedAnimation(parent: _welcomeCtrl, curve: Curves.elasticOut));

    // "To" — slides in from below with spring bounce
    _toCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800));
    _toSlide =
        Tween<Offset>(begin: const Offset(0.0, 2.4), end: Offset.zero).animate(
            CurvedAnimation(parent: _toCtrl, curve: Curves.elasticOut));
    _toScale = Tween<double>(begin: 0.3, end: 1.0).animate(
        CurvedAnimation(parent: _toCtrl, curve: Curves.elasticOut));

    // Logo — pops in from centre with elastic bounce
    _logoCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1000));
    _logoScale = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: _logoCtrl, curve: Curves.elasticOut));

    // Company title — slides up and fades in
    _titleCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700));
    _titleSlide =
        Tween<Offset>(begin: const Offset(0.0, 0.7), end: Offset.zero).animate(
            CurvedAnimation(
                parent: _titleCtrl, curve: Curves.easeOutCubic));
    _titleFade = Tween<double>(begin: 0.0, end: 1.0)
        .animate(CurvedAnimation(parent: _titleCtrl, curve: Curves.easeIn));

    // Loading dots fade in with title
    _dotsCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _dotsFade = Tween<double>(begin: 0.0, end: 1.0)
        .animate(CurvedAnimation(parent: _dotsCtrl, curve: Curves.easeIn));
  }

  Future<void> _runSequence() async {
    // Step 1 – "Welcome" bounces down from top
    await Future.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    await _welcomeCtrl.forward();

    // Step 2 – "To" bounces up from bottom
    await Future.delayed(const Duration(milliseconds: 50));
    if (!mounted) return;
    await _toCtrl.forward();

    // Step 3 – Logo pops in from centre
    await Future.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;
    await _logoCtrl.forward();

    // Step 4 – Company name slides up & fades in
    await Future.delayed(const Duration(milliseconds: 150));
    if (!mounted) return;
    _titleCtrl.forward();
    _dotsCtrl.forward();

    // Step 5 – Navigate after a short pause so the user can read the screen
    await Future.delayed(const Duration(milliseconds: 1200));
    _sequenceCompleted = true;
    _navigateIfReady();
  }

  void _navigateIfReady() {
    if (!mounted || _navigationScheduled) return;

    if (!_sequenceCompleted) return;

    _navigationScheduled = true;
    final authState = context.read<AuthBloc>().state;

    if (authState is AuthInitial || authState is AuthLoading) {
      _navigationScheduled = false;
      return;
    }

    if (authState is AuthAuthenticated) {
      context.go('/dashboard');
    } else {
      context.go('/login');
    }
  }

  @override
  void dispose() {
    _welcomeCtrl.dispose();
    _toCtrl.dispose();
    _logoCtrl.dispose();
    _titleCtrl.dispose();
    _dotsCtrl.dispose();
    super.dispose();
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        _navigateIfReady();
      },
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: Stack(
          children: [
            // ── Gradient background ─────────────────────────────────────────
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.white,
                    AppColors.primarySurface,
                    AppColors.secondarySurface,
                  ],
                ),
              ),
            ),

            // ── Decorative glow circles ─────────────────────────────────────
            Positioned(
              top: -80,
              right: -60,
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withAlpha(28),
                ),
              ),
            ),
            Positioned(
              bottom: -110,
              left: -70,
              child: Container(
                width: 320,
                height: 320,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.secondary.withAlpha(24),
                ),
              ),
            ),

            // ── Main content ────────────────────────────────────────────────
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // ── "Welcome" ────────────────────────────────────────────
                  SlideTransition(
                    position: _welcomeSlide,
                    child: ScaleTransition(
                      scale: _welcomeScale,
                      child: Text(
                        'Welcome',
                        style: Theme.of(context)
                            .textTheme
                            .displaySmall
                            ?.copyWith(
                              color: AppColors.black,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 2.0,
                              shadows: [
                                Shadow(
                                  color: AppColors.primary.withAlpha(90),
                                  blurRadius: 14,
                                ),
                              ],
                            ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  // ── "To" ─────────────────────────────────────────────────
                  SlideTransition(
                    position: _toSlide,
                    child: ScaleTransition(
                      scale: _toScale,
                      child: Text(
                        'To',
                        style: Theme.of(context)
                            .textTheme
                            .headlineLarge
                            ?.copyWith(
                              color: AppColors.secondaryDark,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 6.0,
                              shadows: [
                                Shadow(
                                  color: AppColors.secondary.withAlpha(90),
                                  blurRadius: 12,
                                ),
                              ],
                            ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 36),

                  // ── Logo in glowing circle ────────────────────────────────
                  ScaleTransition(
                    scale: _logoScale,
                    child: Container(
                      width: 156,
                      height: 156,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(42),
                        color: AppColors.white,
                        border: Border.all(
                            color: AppColors.primary, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withAlpha(90),
                            blurRadius: 26,
                            spreadRadius: 2,
                          ),
                          BoxShadow(
                            color: AppColors.secondary.withAlpha(45),
                            blurRadius: 38,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(38),
                        child: Image.asset(
                          'assets/icons/logo.png',
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.grain,
                            size: 72,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 36),

                  // ── "Eliezer Maize Millers" ───────────────────────────────
                  SlideTransition(
                    position: _titleSlide,
                    child: FadeTransition(
                      opacity: _titleFade,
                      child: Column(
                        children: [
                          Text(
                            'Eliezer Maize Millers',
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(
                                  color: AppColors.black,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.4,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Maya, Wakiso • Uganda',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: AppColors.grey700,
                                  letterSpacing: 0.8,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 72),

                  // ── Pulsing dots loading indicator ────────────────────────
                  FadeTransition(
                    opacity: _dotsFade,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        3,
                        (i) => _BounceDot(
                          color: AppColors.secondary,
                          delayMs: i * 180,
                        ),
                      ),
                    ),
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

// ── Pulsing bouncing dot ───────────────────────────────────────────────────

class _BounceDot extends StatefulWidget {
  final Color color;
  final int delayMs;
  const _BounceDot({required this.color, required this.delayMs});

  @override
  State<_BounceDot> createState() => _BounceDotState();
}

class _BounceDotState extends State<_BounceDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 550));
    _anim = Tween<double>(begin: 0.35, end: 1.0).animate(
        CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
    Future.delayed(Duration(milliseconds: widget.delayMs), () {
      if (mounted) _ctrl.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: AnimatedBuilder(
        animation: _anim,
        builder: (_, __) => Transform.translate(
          offset: Offset(0, -6 * (_anim.value - 0.35) / 0.65),
          child: Opacity(
            opacity: _anim.value,
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color,
                boxShadow: [
                  BoxShadow(
                    color: widget.color.withAlpha(120),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}