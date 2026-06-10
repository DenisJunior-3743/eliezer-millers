import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import '../../core/blocs/auth/auth_bloc.dart';
import '../../core/constants/app_constants.dart';
import '../../core/models/user_model.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../shared/widgets/loading_overlay.dart';
import '../shared/widgets/screen_header_section.dart';
import '../shared/widgets/app_text_field.dart';
import 'widgets/auth_hover_button.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _authService = AuthService();

  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _otherNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  String _gender = 'male';
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _submitting = false;
  bool _hoverLogin = false;

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _otherNameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

    final newUser = UserModel(
      id: const Uuid().v4(),
      firstName: _firstNameCtrl.text.trim(),
      lastName: _lastNameCtrl.text.trim(),
      otherName: _otherNameCtrl.text.trim().isEmpty ? null : _otherNameCtrl.text.trim(),
      gender: _gender,
      address: _addressCtrl.text.trim().isEmpty ? null : _addressCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      role: AppConstants.roleOther,
      salary: 0,
      outletId: null,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    try {
      await _authService.createAccount(
        newUser,
        _usernameCtrl.text.trim(),
        _passwordCtrl.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Account created. Please sign in.'), backgroundColor: AppColors.success),
      );
      context.go('/login');
      context.read<AuthBloc>().add(AuthLogoutRequested());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LoadingOverlay(
      isLoading: _submitting,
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
                Container(
                  width: double.infinity,
                  margin: EdgeInsets.zero,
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Create Account',
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.bold, color: AppColors.black)),
                        Text('Enter your details to register',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.grey600)),
                        const SizedBox(height: 20),
                        AppTextField(
                          controller: _firstNameCtrl,
                          label: 'First Name',
                          hint: 'Enter first name',
                          prefixIcon: Icons.person_outline,
                          textCapitalization: TextCapitalization.words,
                          validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                        ),
                        const SizedBox(height: 12),
                        AppTextField(
                          controller: _lastNameCtrl,
                          label: 'Last Name',
                          hint: 'Enter last name',
                          prefixIcon: Icons.person_outline,
                          textCapitalization: TextCapitalization.words,
                          validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                        ),
                        const SizedBox(height: 12),
                        AppTextField(
                          controller: _otherNameCtrl,
                          label: 'Other Name (optional)',
                          hint: 'Enter other name',
                          prefixIcon: Icons.person_outline,
                          textCapitalization: TextCapitalization.words,
                        ),
                        const SizedBox(height: 12),
                        AppTextField(
                          controller: _phoneCtrl,
                          label: 'Phone Number',
                          hint: '07XXXXXXXX',
                          prefixIcon: Icons.phone,
                          keyboardType: TextInputType.phone,
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return 'Required';
                            if (!RegExp(AppConstants.ugPhonePattern).hasMatch(v)) return 'Enter valid UG phone';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        AppTextField(
                          controller: _addressCtrl,
                          label: 'Address (optional)',
                          hint: 'Enter address',
                          prefixIcon: Icons.location_on_outlined,
                          textCapitalization: TextCapitalization.words,
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            const Text('Gender:', style: TextStyle(fontWeight: FontWeight.w600)),
                            ChoiceChip(
                              label: const Text('Male'),
                              selected: _gender == 'male',
                              onSelected: (_) => setState(() => _gender = 'male'),
                            ),
                            ChoiceChip(
                              label: const Text('Female'),
                              selected: _gender == 'female',
                              onSelected: (_) => setState(() => _gender = 'female'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        AppTextField(
                          controller: _usernameCtrl,
                          label: 'Username',
                          hint: 'Choose a username',
                          prefixIcon: Icons.person,
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return 'Required';
                            if (v.trim().length < 3) return 'Min 3 characters';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        AppTextField(
                          controller: _passwordCtrl,
                          label: 'Password',
                          hint: 'Create password',
                          prefixIcon: Icons.lock_outline,
                          obscureText: _obscurePassword,
                          validator: (v) => v == null || v.length < 6 ? 'Min 6 characters' : null,
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword ? Icons.visibility : Icons.visibility_off,
                              color: AppColors.grey600,
                            ),
                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          ),
                        ),
                        const SizedBox(height: 12),
                        AppTextField(
                          controller: _confirmPasswordCtrl,
                          label: 'Confirm Password',
                          hint: 'Re-enter password',
                          prefixIcon: Icons.lock_outline,
                          obscureText: _obscureConfirmPassword,
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureConfirmPassword ? Icons.visibility : Icons.visibility_off,
                              color: AppColors.grey600,
                            ),
                            onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
                          ),
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Required';
                            if (v != _passwordCtrl.text) return 'Passwords do not match';
                            return null;
                          },
                        ),
                        const SizedBox(height: 18),
                        AuthHoverButton(
                          label: _submitting ? 'Creating...' : 'Create Account',
                          onPressed: _submitting ? null : _submit,
                          baseColor: AppColors.primary,
                          hoverColor: AppColors.secondary,
                          textColor: AppColors.white,
                          icon: Icons.person_add,
                          isLoading: _submitting,
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text('Already have an account? ', style: TextStyle(color: AppColors.grey600)),
                            MouseRegion(
                              onEnter: (_) => setState(() => _hoverLogin = true),
                              onExit: (_) => setState(() => _hoverLogin = false),
                              child: GestureDetector(
                                onTap: () => context.go('/login'),
                                child: AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 150),
                                  style: TextStyle(
                                    color: _hoverLogin ? AppColors.secondary : AppColors.primary,
                                    fontWeight: FontWeight.w700,
                                    decoration: TextDecoration.underline,
                                  ),
                                  child: const Text('Sign in'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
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
  }
}
