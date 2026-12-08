import 'package:blumark/core/widgets/phone_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/config/app_role.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/student_theme.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/auth_header.dart';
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

  bool _remember = false;
  final _credentialStorage = SecureStorageService();

  @override
  void initState() {
    super.initState();
    _loadCredentials();
  }

  Future<void> _loadCredentials() async {
    final saved = await _credentialStorage.rememberedEmail(_effectiveRole);
    if (!mounted || saved == null || _emailController.text.isNotEmpty) return;
    setState(() {
      _remember = true;
      _emailController.text = saved;
    });
  }

  Future<void> _saveRemembered(String role, String email) async {
    if (_remember) {
      await _credentialStorage.rememberEmail(role, email);
    } else {
      await _credentialStorage.forgetEmail(role);
    }
  }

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
    final teacherPalette = isRoleTeacher ? TeacherPalette.of(context) : null;

    final bgColor =
        studentPalette?.background ??
        teacherPalette?.background ??
        AppColors.background;
    final textPrimary =
        studentPalette?.textPrimary ??
        teacherPalette?.textPrimary ??
        AppColors.textPrimary;
    final textSecondary =
        studentPalette?.textSecondary ??
        teacherPalette?.textSecondary ??
        AppColors.textSecondary;
    final accentColor =
        studentPalette?.button ??
        teacherPalette?.primaryAction ??
        AppColors.teal;

    final isBusy = _isSubmitting || authState.status == AuthStatus.loading;
    final errorMessage = _localErrorMessage ?? authState.message;

    return Scaffold(
      backgroundColor: bgColor,
      extendBodyBehindAppBar: true,
      appBar: AuthHeader(showLogo: false, isLoading: isBusy),
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient:
                    studentPalette?.canvas ?? teacherPalette!.canvasGradient,
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    isCompactPhone(context) ? 16 : 24,
                    isCompactPhone(context) ? 12 : 20,
                    isCompactPhone(context) ? 16 : 24,
                    MediaQuery.viewInsetsOf(context).bottom + 24,
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (isRoleTeacher) ...[
                          _TeacherLoginBanner(palette: teacherPalette!),
                          const SizedBox(height: 24),
                        ] else ...[
                          Center(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.asset(
                                'assets/images/logo.png',
                                height: 60,
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.high,
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],
                        Text(
                          isRoleTeacher ? 'Faculty Sign In' : 'Welcome back',
                          style: TextStyle(
                            color: textPrimary,
                            fontSize: isCompactPhone(context) ? 24 : 26,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isRoleTeacher
                              ? 'Sign in with your institution-issued faculty credentials to manage classes and live Bluetooth attendance.'
                              : 'Sign in to continue to your BluMark Student account.',
                          style: TextStyle(
                            color: textSecondary,
                            fontSize: 14,
                            height: 1.45,
                          ),
                        ),
                        if (!isRoleTeacher) ...[
                          const SizedBox(height: 18),
                          _RolePill(
                            role: effectiveRole,
                            accentColor: accentColor,
                          ),
                        ],
                        const SizedBox(height: 22),
                        Container(
                          padding: isRoleTeacher
                              ? const EdgeInsets.all(18)
                              : EdgeInsets.zero,
                          decoration: isRoleTeacher
                              ? BoxDecoration(
                                  color: teacherPalette!.surface,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: teacherPalette.border,
                                  ),
                                  boxShadow: teacherPalette.cardShadow,
                                )
                              : null,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextFormField(
                                controller: _emailController,
                                autofillHints: const [AutofillHints.username],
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
                                autofillHints: const [AutofillHints.password],
                                obscureText: _obscurePassword,
                                textInputAction: TextInputAction.done,
                                enabled: !isBusy,
                                onFieldSubmitted: (_) => _handleLogin(isBusy),
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  prefixIcon: const Icon(
                                    Icons.lock_outline_rounded,
                                  ),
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
                              CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                value: _remember,
                                onChanged: isBusy
                                    ? null
                                    : (value) => setState(
                                        () => _remember = value ?? false,
                                      ),
                                title: const Text('Remember email'),
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                              ),
                              if (errorMessage != null)
                                _ErrorMessageBox(
                                  message: errorMessage,
                                  errorColor:
                                      studentPalette?.error ??
                                      teacherPalette?.error ??
                                      AppColors.error,
                                ),
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: isBusy
                                      ? null
                                      : () => context.go('/forgot'),
                                  child: const Text(
                                    'Forgot password?',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              ElevatedButton(
                                onPressed: isBusy
                                    ? null
                                    : () => _handleLogin(isBusy),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: accentColor,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor: accentColor
                                      .withValues(alpha: 0.6),
                                  minimumSize: const Size(double.infinity, 52),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: isBusy
                                    ? const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          SizedBox(
                                            height: 20,
                                            width: 20,
                                            child: CircularProgressIndicator(
                                              color: AppColors.white,
                                              strokeWidth: 2.5,
                                            ),
                                          ),
                                          SizedBox(width: 12),
                                          Text(
                                            'Signing in…',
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
                        if (isRoleTeacher) ...[
                          const SizedBox(height: 16),
                          Center(
                            child: Text(
                              'Accounts are provisioned by your institution administrator.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ],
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
      if (success) {
        await _saveRemembered(role, email);
        return;
      }
      if (!mounted) return;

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
        if (signedIn) {
          await _saveRemembered(role, email);
          return;
        }
        if (!mounted) return;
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

class _TeacherLoginBanner extends StatelessWidget {
  const _TeacherLoginBanner({required this.palette});
  final TeacherPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: palette.primaryGradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/images/logo.png',
                height: 40,
                width: 40,
                fit: BoxFit.contain,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'BluMark',
                  style: TextStyle(
                    fontFamily: teacherFontFamily,
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: const Text(
                    'Teacher Portal',
                    style: TextStyle(
                      fontFamily: teacherFontFamily,
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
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
  const _ErrorMessageBox({required this.message, required this.errorColor});

  final String message;
  final Color errorColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: errorColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: errorColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: errorColor, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: errorColor,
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
