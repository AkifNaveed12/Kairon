import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/routing/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_elevation.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/auth_repository.dart';
import '../../domain/auth_models.dart';

/// Email sign-in and sign-up (DESIGN.md §15 Wave 2). One screen, two modes.
class EmailAuthScreen extends ConsumerStatefulWidget {
  const EmailAuthScreen({super.key, this.signUp = false});

  final bool signUp;

  @override
  ConsumerState<EmailAuthScreen> createState() => _EmailAuthScreenState();
}

class _EmailAuthScreenState extends ConsumerState<EmailAuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late bool _signUp = widget.signUp;
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = ref.read(authControllerProvider.notifier);
    try {
      if (_signUp) {
        await auth.signUpWithEmail(_name.text, _email.text, _password.text);
        if (mounted) context.push(AppRoutes.onboardingDomains);
      } else {
        await auth.signInWithEmail(_email.text, _password.text);
        if (mounted) context.go(AppRoutes.today);
      }
    } on AuthFailure catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Couldn’t reach Kairon. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    final emailError = AuthValidators.email(_email.text);
    if (emailError != null) {
      setState(() => _error = 'Enter your email above, then tap “Forgot password?” again.');
      return;
    }
    await ref.read(authControllerProvider.notifier).sendPasswordReset(_email.text);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('If an account exists for ${_email.text.trim()}, a reset link is on its way.')),
    );
  }

  void _toggleMode() => setState(() {
    _signUp = !_signUp;
    _error = null;
    _form.currentState?.reset();
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, AppSpacing.xl),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.auth),
                    icon: const Icon(Symbols.arrow_back, size: 24),
                    tooltip: 'Back',
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  _signUp ? 'Create your account' : 'Sign in with email',
                  style: AppTypography.headlineLgMobile.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _signUp
                      ? 'Your plan, goals and progress stay private to your account.'
                      : 'Welcome back. Pick up where your plan left off.',
                  style: AppTypography.bodyLg.copyWith(color: AppColors.textSecondary, height: 1.45),
                ),
                const SizedBox(height: AppSpacing.xl),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppRadii.lg,
                    boxShadow: AppElevation.level2,
                  ),
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_signUp) ...[
                          _Field(
                            label: 'Name',
                            controller: _name,
                            hint: 'What should Kairon call you?',
                            validator: AuthValidators.name,
                            autofill: const [AutofillHints.name],
                            capitalization: TextCapitalization.words,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                        _Field(
                          label: 'Email',
                          controller: _email,
                          hint: 'you@example.com',
                          validator: AuthValidators.email,
                          autofill: const [AutofillHints.email],
                          keyboard: TextInputType.emailAddress,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _Field(
                          label: 'Password',
                          controller: _password,
                          hint: _signUp ? 'At least ${AuthValidators.minPasswordLength} characters' : 'Your password',
                          validator: (v) => AuthValidators.password(v, isSignUp: _signUp),
                          autofill: [_signUp ? AutofillHints.newPassword : AutofillHints.password],
                          obscure: _obscure,
                          action: TextInputAction.done,
                          onSubmitted: (_) => _submit(),
                          suffix: IconButton(
                            onPressed: () => setState(() => _obscure = !_obscure),
                            tooltip: _obscure ? 'Show password' : 'Hide password',
                            icon: Icon(_obscure ? Symbols.visibility : Symbols.visibility_off, size: 20),
                          ),
                        ),
                        if (!_signUp)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _busy ? null : _resetPassword,
                              style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                              child: const Text('Forgot password?'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (_error != null) ...[const SizedBox(height: AppSpacing.md), _ErrorBanner(message: _error!)],
                const SizedBox(height: AppSpacing.xl),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.onAccent),
                        )
                      : Text(_signUp ? 'Create account' : 'Sign in'),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      _signUp ? 'Already have an account?' : 'New to Kairon?',
                      style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                    ),
                    TextButton(
                      onPressed: _busy ? null : _toggleMode,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.accent,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      child: Text(
                        _signUp ? 'Sign in' : 'Create an account',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.controller,
    required this.hint,
    required this.validator,
    required this.autofill,
    this.keyboard,
    this.obscure = false,
    this.suffix,
    this.action = TextInputAction.next,
    this.onSubmitted,
    this.capitalization = TextCapitalization.none,
  });

  final String label;
  final TextEditingController controller;
  final String hint;
  final FormFieldValidator<String> validator;
  final Iterable<String> autofill;
  final TextInputType? keyboard;
  final bool obscure;
  final Widget? suffix;
  final TextInputAction action;
  final ValueChanged<String>? onSubmitted;
  final TextCapitalization capitalization;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: AppTypography.labelLg),
        const SizedBox(height: AppSpacing.sm),
        TextFormField(
          controller: controller,
          validator: validator,
          autofillHints: autofill,
          keyboardType: keyboard,
          obscureText: obscure,
          autocorrect: false,
          enableSuggestions: !obscure,
          textInputAction: action,
          textCapitalization: capitalization,
          onFieldSubmitted: onSubmitted,
          style: AppTypography.bodyLg,
          decoration: InputDecoration(hintText: hint, suffixIcon: suffix),
        ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        decoration: BoxDecoration(color: AppColors.errorSubtle, borderRadius: AppRadii.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Symbols.error, size: 18, color: AppColors.error),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(message, style: AppTypography.bodyMd.copyWith(color: AppColors.textPrimary)),
            ),
          ],
        ),
      ),
    );
  }
}
