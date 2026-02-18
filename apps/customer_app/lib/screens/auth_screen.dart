import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _referralCode = TextEditingController();
  bool _isLogin = true;
  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    _referralCode.dispose();
    super.dispose();
  }

  static final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  Future<void> _forgotPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      showCustomSnackBar(
        context,
        message: AuthStrings.emailInvalid,
        variant: SnackBarVariant.error,
      );
      return;
    }
    try {
      await DeliverySupabase.auth.resetPasswordForEmail(email);
      if (mounted) {
        showCustomSnackBar(
          context,
          message: AuthStrings.resetPasswordSent,
          variant: SnackBarVariant.info,
          duration: const Duration(seconds: 5),
        );
      }
    } catch (e) {
      debugPrint('customer auth resetPasswordForEmail error: $e');
      if (mounted) {
        showCustomSnackBar(
          context,
          message: AuthStrings.resetPasswordError,
          variant: SnackBarVariant.error,
        );
      }
    }
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    if (!_emailRegex.hasMatch(email)) {
      showCustomSnackBar(
        context,
        message: AuthStrings.emailInvalid,
        variant: SnackBarVariant.error,
      );
      return;
    }
    if (_password.text.length < 6) {
      setState(() => _error = globalTranslationService.tr('auth.errorPasswordTooShort'));
      return;
    }
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      if (_isLogin) {
        await DeliverySupabase.auth.signInWithPassword(
          email: _email.text.trim(),
          password: _password.text,
        );
        if (mounted) context.go('/');
      } else {
        await DeliverySupabase.auth.signUp(
          email: _email.text.trim(),
          password: _password.text,
          data: _name.text.trim().isEmpty
              ? null
              : {'full_name': _name.text.trim()},
        );
        final session = DeliverySupabase.auth.currentSession;
        if (session != null) {
          final code = _referralCode.text.trim();
          if (code.isNotEmpty) {
            try {
              final refId = await DeliverySupabase.client.rpc(
                'get_referrer_id_by_code',
                params: {'code': code},
              );
              final referrerId = refId is String ? refId : refId?.toString();
              if (referrerId != null && referrerId.isNotEmpty) {
                await DeliverySupabase.client.from('referrals').insert({
                  'referrer_id': referrerId,
                  'referred_id': session.user.id,
                  'referral_code': code,
                  'status': 'signed_up',
                });
              }
            } catch (e) {
              debugPrint('customer auth referral upsert error: $e');
            }
          }
          if (mounted) {
            context.go('/');
          }
        } else {
          if (mounted) {
            setState(() {
              _loading = false;
              _error = null;
            });
          }
          if (mounted) {
            showCustomSnackBar(
              context,
              message: globalTranslationService.tr('auth.verificationEmailSent'),
              variant: SnackBarVariant.info,
              duration: const Duration(seconds: 5),
            );
          }
        }
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _error = authErrorMessage(e.message);
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('customer auth sign in/up error: $e');
      if (mounted) {
        setState(() {
          _error = AuthStrings.somethingWentWrong;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      identifier: 'auth_screen',
      label: _isLogin ? AuthStrings.signIn : AuthStrings.createAccount,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isLogin ? AuthStrings.signIn : AuthStrings.createAccount),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  identifier: 'auth_email_field',
                  label: AuthStrings.email,
                  child: TextInputField(
                    key: const Key('auth_email'),
                    controller: _email,
                    label: AuthStrings.email,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                  ),
                ),
                const SizedBox(height: 16),
                Semantics(
                  identifier: 'auth_password_field',
                  label: AuthStrings.password,
                  child: TextInputField(
                    key: const Key('auth_password'),
                    controller: _password,
                    label: AuthStrings.password,
                    obscureText: _obscurePassword,
                    suffixIcon: Semantics(
                  label: globalTranslationService.tr('auth.showHidePassword'),
                  child: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off
                          : Icons.visibility,
                    ),
                    onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                ),
              ),
              if (_isLogin)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: _forgotPassword,
                    child: Text(AuthStrings.forgotPassword),
                  ),
                ),
              if (!_isLogin) ...[
                const SizedBox(height: 16),
                TextInputField(
                  controller: _name,
                  label: AuthStrings.fullNameOptional,
                ),
                const SizedBox(height: 16),
                TextInputField(
                  controller: _referralCode,
                  label: AuthStrings.referralCodeOptional,
                ),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: 16),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              LoadingButton(
                key: const Key('auth_submit'),
                label: _isLogin
                    ? AuthStrings.signInButton
                    : AuthStrings.signUpButton,
                isLoading: _loading,
                onPressed: _submit,
              ),
              TextButton(
                onPressed: () => setState(() {
                  _isLogin = !_isLogin;
                  _error = null;
                }),
                child: Text(
                  _isLogin
                      ? AuthStrings.createAccountCta
                      : AuthStrings.alreadyHaveAccount,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}
