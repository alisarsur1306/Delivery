import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _t = globalTranslationService;

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_password.text.length < 6) {
      setState(() => _error = _t.tr('auth.errorInvalidCredentials'));
      return;
    }
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      await DeliverySupabase.auth.signInWithPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
      final profile = await getCurrentProfile();
      if (profile?.role != 'admin') {
        await DeliverySupabase.auth.signOut();
        if (mounted) {
          setState(() {
            _error = AuthStrings.adminOnly;
            _loading = false;
          });
        }
        return;
      }
      if (mounted) context.go('/');
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _error = authErrorMessage(e.message);
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('admin auth sign in error: $e');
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
    return Scaffold(
      appBar: AppBar(title: Text(_t.tr('auth.signIn'))),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsetsDirectional.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextInputField(
                controller: _email,
                label: AuthStrings.email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              TextInputField(
                controller: _password,
                label: AuthStrings.password,
                obscureText: _obscurePassword,
                suffixIcon: Semantics(
                  label: _t.tr('auth.password'),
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
                label: AuthStrings.signInButton,
                isLoading: _loading,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
