import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:local_auth/local_auth.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/blocs/auth/auth_bloc.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../shared/widgets/loading_overlay.dart';
import '../shared/widgets/screen_header_section.dart';
import '../shared/widgets/app_text_field.dart';
import 'widgets/auth_hover_button.dart';
import 'package:go_router/go_router.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _authService = AuthService();
  final _localAuth = LocalAuthentication();

  bool _obscure = true;
  bool _biometricSupported = false;
  bool _biometricEnabled = false;
  bool _checkingBiometric = false;
  bool _hoverCreate = false;
  bool _showPasswordForm = true;
  bool _biometricInitDone = false;
  String _biometricUsername = '';
  List<BiometricType> _availableBiometrics = const [];

  @override
  void initState() {
    super.initState();
    _initBiometrics();
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _initBiometrics() async {
    final supported = await _localAuth.isDeviceSupported();
    final canCheck = await _localAuth.canCheckBiometrics;
    List<BiometricType> available = const [];
    if (canCheck) {
      try {
        available = await _localAuth.getAvailableBiometrics();
      } catch (_) {
        available = const [];
      }
    }
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool('biometric_enabled') ?? false;
    final savedUsername = prefs.getString('biometric_username') ?? '';
    if (!mounted) return;
    final authReady = supported && enabled && savedUsername.isNotEmpty;
    setState(() {
      _biometricSupported = supported;
      _biometricEnabled = enabled;
      _biometricUsername = savedUsername;
      _availableBiometrics = available;
      _showPasswordForm = !authReady;
      _biometricInitDone = true;
    });
  }

  String _authMethodLabel() {
    if (_availableBiometrics.contains(BiometricType.face)) return 'face unlock';
    if (_availableBiometrics.contains(BiometricType.fingerprint)) return 'fingerprint';
    if (_availableBiometrics.contains(BiometricType.strong) ||
        _availableBiometrics.contains(BiometricType.weak)) {
      return 'device biometrics';
    }
    return 'screen lock (PIN, pattern, or password)';
  }

  IconData _authMethodIcon() {
    if (_availableBiometrics.contains(BiometricType.face)) return Icons.face_retouching_natural;
    if (_availableBiometrics.contains(BiometricType.fingerprint)) return Icons.fingerprint;
    if (_availableBiometrics.contains(BiometricType.strong) ||
        _availableBiometrics.contains(BiometricType.weak)) {
      return Icons.verified_user_outlined;
    }
    return Icons.lock_outline;
  }

  Future<void> _setBiometricEnabled(String username) async {
    if (username.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('biometric_enabled', true);
    await prefs.setString('biometric_username', username);
    if (!mounted) return;
    setState(() {
      _biometricEnabled = true;
      _biometricUsername = username;
    });
  }

  Future<void> _tryBiometricLogin() async {
    if (!_biometricSupported || _checkingBiometric) return;

    final prefs = await SharedPreferences.getInstance();
    final biometricEnabled = prefs.getBool('biometric_enabled') ?? false;
    final savedUsername = prefs.getString('biometric_username') ?? '';

    if (!biometricEnabled || savedUsername.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sign in once to enable biometrics.'), backgroundColor: AppColors.warning),
        );
      }
      return;
    }

    setState(() => _checkingBiometric = true);
    try {
      try {
        await _localAuth.stopAuthentication();
      } catch (_) {}

      final ok = await _localAuth.authenticate(
        localizedReason: 'Use your device security to sign in',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
          useErrorDialogs: true,
          sensitiveTransaction: true,
        ),
      );
      if (ok && mounted) {
        try {
          final user = await _authService.biometricSignIn(savedUsername);
          if (user != null && mounted) {
            context.read<AuthBloc>().add(AuthCheckRequested());
          } else if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Biometric login failed. Try again.'), backgroundColor: AppColors.error),
            );
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.error),
            );
          }
        }
      }
    } on PlatformException catch (e) {
      if (mounted) {
        setState(() => _showPasswordForm = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Device security check failed: ${e.message ?? e.code}. Use username and password.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _checkingBiometric = false);
    }
  }

  void _login() {
    if (!_formKey.currentState!.validate()) return;
    context.read<AuthBloc>().add(
          AuthLoginRequested(
            _usernameCtrl.text.trim(),
            _passwordCtrl.text,
          ),
        );
  }

  // ── Biometric card (default when registered) ──────────────────────────────
  Widget _buildBiometricCard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          'Welcome back',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold, color: AppColors.black),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.person_outline, size: 16, color: AppColors.grey600),
            const SizedBox(width: 4),
            Text(
              _biometricUsername,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: AppColors.grey600, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 32),
        GestureDetector(
          onTap: _checkingBiometric ? null : _tryBiometricLogin,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              color: _checkingBiometric
                  ? AppColors.primaryLight.withAlpha(60)
                  : AppColors.primary.withAlpha(25),
              shape: BoxShape.circle,
              border: Border.all(
                color: _checkingBiometric ? AppColors.primaryLight : AppColors.primary,
                width: 2.5,
              ),
            ),
            child: Icon(
              _authMethodIcon(),
              size: 54,
              color: _checkingBiometric ? AppColors.primaryLight : AppColors.primary,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          _checkingBiometric
              ? 'Authenticating…'
            : 'Tap to authenticate with ${_authMethodLabel()}',
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: AppColors.grey600),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        AuthHoverButton(
          label: _checkingBiometric ? 'Authenticating…' : 'Authenticate',
          onPressed: _checkingBiometric ? null : _tryBiometricLogin,
          baseColor: AppColors.primary,
          hoverColor: AppColors.secondary,
          textColor: AppColors.white,
          icon: _authMethodIcon(),
          isLoading: _checkingBiometric,
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () => setState(() => _showPasswordForm = true),
          style: TextButton.styleFrom(foregroundColor: AppColors.grey600),
          child: const Text('Use username & password instead'),
        ),
      ],
    );
  }

  // ── Password form ──────────────────────────────────────────────────────────
  Widget _buildPasswordForm(bool isLoading) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Sign In',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold, color: AppColors.black),
        ),
        Text(
          'Enter your username and password',
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: AppColors.grey600),
        ),
        const SizedBox(height: 24),
        AppTextField(
          controller: _usernameCtrl,
          label: 'Username',
          hint: 'Enter username',
          prefixIcon: Icons.person_outline,
          validator: (v) => v == null || v.trim().isEmpty ? 'Username is required' : null,
          textCapitalization: TextCapitalization.none,
        ),
        const SizedBox(height: 12),
        AppTextField(
          controller: _passwordCtrl,
          label: 'Password',
          hint: 'Enter password',
          prefixIcon: Icons.lock_outline,
          obscureText: _obscure,
          validator: (v) => v == null || v.isEmpty ? 'Password is required' : null,
          suffixIcon: IconButton(
            icon: Icon(
              _obscure ? Icons.visibility : Icons.visibility_off,
              color: AppColors.grey600,
            ),
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
        ),
        const SizedBox(height: 18),
        AuthHoverButton(
          label: isLoading ? 'Signing In…' : 'Sign In',
          onPressed: isLoading ? null : _login,
          baseColor: AppColors.primary,
          hoverColor: AppColors.secondary,
          textColor: AppColors.white,
          icon: Icons.login,
        ),
        if (_biometricSupported && _biometricEnabled) ...[
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: () => setState(() => _showPasswordForm = false),
            icon: const Icon(Icons.fingerprint, size: 18),
            label: const Text('Use biometrics instead'),
            style: TextButton.styleFrom(foregroundColor: AppColors.primary),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Have no account? ', style: TextStyle(color: AppColors.grey700)),
            MouseRegion(
              onEnter: (_) => setState(() => _hoverCreate = true),
              onExit: (_) => setState(() => _hoverCreate = false),
              child: GestureDetector(
                onTap: () => context.go('/signup'),
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 150),
                  style: TextStyle(
                    color: _hoverCreate ? AppColors.secondary : AppColors.primary,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.underline,
                  ),
                  child: const Text('Create one'),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthBloc, AuthState>(
      listener: (context, state) async {
        if (state is AuthError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.message), backgroundColor: AppColors.error),
          );
        }
        if (state is AuthAuthenticated) {
          await _setBiometricEnabled(_usernameCtrl.text.trim());
          if (context.mounted) context.go('/dashboard');
        }
      },
      builder: (context, state) {
        final isLoading = state is AuthLoading;
        return LoadingOverlay(
          isLoading: isLoading,
          child: Scaffold(
            backgroundColor: AppColors.white,
            body: SafeArea(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    SizedBox(
                      height: (MediaQuery.of(context).size.height * 0.25) + 46,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: ScreenHeaderSection(
                          isAuthenticated: false,
                          height: double.infinity,
                          logoSize: 150,
                          margin: EdgeInsets.zero,
                          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Login card
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 24),
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: AppColors.secondarySurface),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(20),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: !_biometricInitDone
                            ? const SizedBox(
                                height: 160,
                                child: Center(child: CircularProgressIndicator()),
                              )
                            : (_showPasswordForm
                                ? _buildPasswordForm(isLoading)
                                : _buildBiometricCard()),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'v${AppConstants.appVersion}',
                      style: TextStyle(color: AppColors.grey500, fontSize: 12),
                    ),
                    const SizedBox(height: 16),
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