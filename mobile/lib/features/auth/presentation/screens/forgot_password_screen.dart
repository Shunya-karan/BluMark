import 'package:blumark/core/widgets/phone_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/student_theme.dart';
import '../../../../core/widgets/auth_header.dart';
import '../../../../core/widgets/background_orbs.dart';
import '../providers/auth_provider.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  bool _isSending = false;
  String? _infoMessage;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          (Theme.of(context).extension<StudentPalette>()?.background ??
          AppColors.background),
      extendBodyBehindAppBar: true,
      appBar: AuthHeader(
        onBack: _isSending ? null : () => context.go('/login'),
        showLogo: false,
        isLoading: _isSending,
      ),
      body: Stack(
        children: [
          if (Theme.of(context).extension<StudentPalette>() == null)
            const BackgroundOrbs()
          else
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: Theme.of(context).extension<StudentPalette>()!.canvas,
                ),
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
                            Theme.of(
                                      context,
                                    ).extension<StudentPalette>()?.dark ==
                                    true
                                ? 'assets/images/logo.png'
                                : 'assets/images/logo2.png',
                            height: 60,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.high,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Reset your password',
                          style: TextStyle(
                            color:
                                (Theme.of(
                                  context,
                                ).extension<StudentPalette>()?.textPrimary ??
                                AppColors.textPrimary),
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Enter your email address and we will send reset instructions if an account exists.',
                          style: TextStyle(
                            color:
                                (Theme.of(
                                  context,
                                ).extension<StudentPalette>()?.textSecondary ??
                                AppColors.textSecondary),
                            fontSize: 15,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 26),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.done,
                          enabled: !_isSending,
                          onFieldSubmitted: (_) => _handleSendReset(_isSending),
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
                        if (_infoMessage != null) ...[
                          const SizedBox(height: 16),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color:
                                  (Theme.of(
                                    context,
                                  ).extension<StudentPalette>()?.lightBlue ??
                                  AppColors.lightBlue),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color:
                                    (Theme.of(context)
                                                .extension<StudentPalette>()
                                                ?.button ??
                                            AppColors.primary)
                                        .withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  color:
                                      (Theme.of(
                                        context,
                                      ).extension<StudentPalette>()?.button ??
                                      AppColors.primary),
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _infoMessage!,
                                    style: TextStyle(
                                      color:
                                          (Theme.of(context)
                                              .extension<StudentPalette>()
                                              ?.textPrimary ??
                                          AppColors.textPrimary),
                                      fontSize: 14,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 26),
                        ElevatedButton(
                          onPressed: _isSending
                              ? null
                              : () => _handleSendReset(_isSending),
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                (Theme.of(
                                  context,
                                ).extension<StudentPalette>()?.button ??
                                AppColors.primary),
                            disabledBackgroundColor:
                                (Theme.of(
                                          context,
                                        ).extension<StudentPalette>()?.button ??
                                        AppColors.primary)
                                    .withValues(alpha: 0.6),
                            minimumSize: const Size(double.infinity, 54),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: _isSending
                              ? const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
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
                                      'Sending Reset Link...',
                                      style: TextStyle(
                                        color: AppColors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                )
                              : const Text(
                                  'Send Reset Link',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                        const SizedBox(height: 16),
                        Center(
                          child: TextButton(
                            onPressed: _isSending
                                ? null
                                : () => context.go('/login'),
                            child: Text(
                              'Return to sign in',
                              style: TextStyle(
                                color:
                                    (Theme.of(context)
                                        .extension<StudentPalette>()
                                        ?.textSecondary ??
                                    AppColors.textSecondary),
                                fontWeight: FontWeight.w600,
                              ),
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

  Future<void> _handleSendReset(bool currentlySending) async {
    if (currentlySending || _isSending) return;

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSending = true;
      _infoMessage = null;
    });

    try {
      final error = await ref
          .read(authProvider.notifier)
          .forgotPassword(_emailController.text.trim());

      if (!mounted) return;

      setState(() {
        _isSending = false;
        _infoMessage =
            error ??
            'If an account exists for that email, password reset instructions have been sent.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _infoMessage = e.toString().replaceFirst('ApiException: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }
}
