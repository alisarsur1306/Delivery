import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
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

  Future<void> _submit() async {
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
            } catch (_) {
              /* ignore */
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
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'נשלח אליך אימייל לאימות. לחץ על הקישור באימייל כדי להשלים ההרשמה.',
                ),
              ),
            );
          }
        }
      }
    } on AuthException catch (e) {
      if (mounted)
        setState(() {
          _error = authErrorMessage(e.message);
          _loading = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _error = AuthStrings.somethingWentWrong;
          _loading = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isLogin ? AuthStrings.signIn : AuthStrings.createAccount),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('auth_email'),
                controller: _email,
                decoration: const InputDecoration(labelText: AuthStrings.email),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 16),
              TextField(
                key: const Key('auth_password'),
                controller: _password,
                decoration: InputDecoration(
                  labelText: AuthStrings.password,
                  suffixIcon: Semantics(
                    label: 'הצג או הסתר סיסמה',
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
                obscureText: _obscurePassword,
              ),
              if (!_isLogin) ...[
                const SizedBox(height: 16),
                TextField(
                  controller: _name,
                  decoration: const InputDecoration(
                    labelText: AuthStrings.fullNameOptional,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _referralCode,
                  decoration: const InputDecoration(
                    labelText: AuthStrings.referralCodeOptional,
                  ),
                ),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              FilledButton(
                key: const Key('auth_submit'),
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        _isLogin
                            ? AuthStrings.signInButton
                            : AuthStrings.signUpButton,
                      ),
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
    );
  }
}
