import 'package:blumark/core/widgets/phone_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/config/app_role.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/student_theme.dart';
import '../../../../core/widgets/auth_header.dart';
import '../../../../core/widgets/background_orbs.dart';
import '../providers/auth_provider.dart';
import '../../../student/device/screens/student_device_setup_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.role});

  final String? role;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _localErrorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String get _effectiveRole =>
      (widget.role ?? ref.read(appRoleProvider).apiRole).toUpperCase();

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final appRole = ref.watch(appRoleProvider);
    final effectiveRole = (widget.role ?? appRole.apiRole).toUpperCase();
    final isRoleTeacher = effectiveRole == 'TEACHER';
    final studentPalette = isRoleTeacher ? null : StudentPalette.of(context);
    final accentColor = isRoleTeacher ? AppColors.teal : studentPalette!.button;

    final isBusy = _isSubmitting || authState.status == AuthStatus.loading;

    final errorMessage = _localErrorMessage ?? authState.message;

    return Scaffold(
      backgroundColor: studentPalette?.background ?? AppColors.background,
      extendBodyBehindAppBar: true,
      appBar: AuthHeader(showLogo: false, isLoading: isBusy),
      body: Stack(
        children: [
          if (studentPalette == null)
            const BackgroundOrbs()
          else
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: studentPalette.canvas),
              ),
            ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: SingleChildScrollView(
                  padding: pageInsets(context),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Image.asset(
                            studentPalette?.dark == true
                                ? 'assets/images/logo.png'
                                : 'assets/images/logo2.png',
                            height: 60,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.high,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Welcome back',
                          style: TextStyle(
                            color:
                                studentPalette?.textPrimary ??
                                AppColors.textPrimary,
                            fontSize: isCompactPhone(context) ? 24 : 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Sign in to continue to your ${isRoleTeacher ? 'BluMark Teacher' : 'BluMark Student'} account.',
                          style: TextStyle(
                            color:
                                studentPalette?.textSecondary ??
                                AppColors.textSecondary,
                            fontSize: 15,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 18),
                        _RolePill(
                          role: effectiveRole,
                          accentColor: accentColor,
                        ),
                        const SizedBox(height: 26),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          enabled: !isBusy,
                          decoration: const InputDecoration(
                            labelText: 'Email address',
                            hintText: 'name@institution.edu',
                            prefixIcon: Icon(Icons.mail_outline_rounded),
                          ),
                          validator: (value) {
                            final trimmed = value?.trim() ?? '';
                            if (trimmed.isEmpty) {
                              return 'Enter your email address';
                            }
                            if (!RegExp(
                              r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                            ).hasMatch(trimmed)) {
                              return 'Enter a valid email address';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.done,
                          enabled: !isBusy,
                          onFieldSubmitted: (_) => _handleLogin(isBusy),
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            suffixIcon: IconButton(
                              tooltip: _obscurePassword
                                  ? 'Show password'
                                  : 'Hide password',
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Enter your password';
                            }
                            return null;
                          },
                        ),
                        if (errorMessage != null)
                          _ErrorMessageBox(message: errorMessage),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: isBusy
                                ? null
                                : () => context.go('/forgot'),
                            child: const Text(
                              'Forgot password?',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: isBusy ? null : () => _handleLogin(isBusy),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: accentColor,
                            disabledBackgroundColor: accentColor.withValues(
                              alpha: 0.6,
                            ),
                            minimumSize: const Size(double.infinity, 54),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: isBusy
                              ? Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        color: AppColors.white,
                                        strokeWidth: 2.5,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    const Text(
                                      'Sign In',
                                      style: TextStyle(
                                        color: AppColors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                )
                              : const Text(
                                  'Sign In',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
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
        ],
      ),
    );
  }

  Future<void> _handleLogin(bool currentlyBusy) async {
    if (currentlyBusy || _isSubmitting) return;

    setState(() {
      _localErrorMessage = null;
    });

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
    });

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final role = _effectiveRole;
    final auth = ref.read(authProvider.notifier);
    try {
      final success = await auth.login(email, password, role);
      if (!mounted || success) return;

      final authState = ref.read(authProvider);
      final deviceSetup = authState.deviceSetup;
      if (role == 'STUDENT' && deviceSetup != null) {
        final repository = ref.read(authRepositoryProvider);
        final retrySignIn = await Navigator.of(context).push<bool>(
          MaterialPageRoute<bool>(
            builder: (_) => StudentDeviceSetupScreen(
              mismatch: deviceSetup,
              requestReplacement: deviceSetup == 'replacement'
                  ? (reason) => repository.requestDeviceReplacement(
                      email,
                      password,
                      reason,
                    )
                  : null,
            ),
          ),
        );
        if (!mounted) return;
        if (retrySignIn != true) {
          auth.clearMessage();
          return;
        }

        final signedIn = await auth.login(email, password, role);
        if (!mounted || signedIn) return;
      }
      setState(() => _localErrorMessage = ref.read(authProvider).message);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _localErrorMessage = e.toString().replaceFirst('ApiException: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }
}

class _RolePill extends StatelessWidget {
  const _RolePill({required this.role, required this.accentColor});

  final String role;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final roleName = role == 'TEACHER' ? 'Teacher' : 'Student';
    final icon = role == 'TEACHER'
        ? Icons.cast_for_education_rounded
        : Icons.school_rounded;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: accentColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: accentColor),
          const SizedBox(width: 8),
          Text(
            '$roleName account',
            style: TextStyle(
              color: accentColor,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorMessageBox extends StatelessWidget {
  const _ErrorMessageBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.error,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.error,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
