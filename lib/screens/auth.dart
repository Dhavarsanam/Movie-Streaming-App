import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/transitions.dart';
import '../data/accounts.dart';
import '../data/app_state.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';
import 'onboarding.dart';
import 'shell.dart';

/// Accounts live on this device: see [Accounts].
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  bool signUp = false, hidden = true, busy = false;
  String? error;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (busy || !form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    final accounts = AppScope.of(context).accounts;
    final account = signUp
        ? await accounts.signUp(name.text, email.text, password.text)
        : await accounts.signIn(email.text, password.text);
    if (!mounted) return;
    if (account == null) {
      setState(() {
        busy = false;
        error = signUp
            ? 'This email already has an account. Sign in instead.'
            : 'Wrong email or password.';
      });
      return;
    }
    await _enter(account);
  }

  Future<void> _enter(Account? account) async {
    setState(() => busy = true);
    await AppScope.of(context).enter(account);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(cinematicRoute(const Shell()));
  }

  InputDecoration _field(String label, IconData icon, [Widget? suffix]) => InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        suffixIcon: suffix,
        filled: true,
        fillColor: context.fade(.05),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Aurora(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Reveal(child: LogoMark(size: 72)),
                  const SizedBox(height: 20),
                  Reveal(
                    order: 1,
                    child: Text(
                      signUp ? 'Create your account' : 'Welcome back',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Reveal(
                    order: 2,
                    child: Glass(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                        key: form,
                        child: AutofillGroup(
                          child: Column(
                            children: [
                              AnimatedSize(
                                duration: const Duration(milliseconds: 300),
                                child: signUp
                                    ? Padding(
                                        padding: const EdgeInsets.only(bottom: 14),
                                        child: TextFormField(
                                          controller: name,
                                          textCapitalization: TextCapitalization.words,
                                          textInputAction: TextInputAction.next,
                                          decoration: _field('Name', Icons.person_outline),
                                          validator: (v) => (v ?? '').trim().isEmpty
                                              ? 'Enter your name'
                                              : null,
                                        ),
                                      )
                                    : const SizedBox(width: double.infinity),
                              ),
                              TextFormField(
                                controller: email,
                                decoration: _field('Email', Icons.mail_outline),
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.email],
                                validator: (v) =>
                                    RegExp(r'^\S+@\S+\.\S+$').hasMatch((v ?? '').trim())
                                        ? null
                                        : 'Enter a valid email',
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: password,
                                obscureText: hidden,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.password],
                                onFieldSubmitted: (_) => _submit(),
                                decoration: _field(
                                  'Password',
                                  Icons.lock_outline,
                                  IconButton(
                                    tooltip: hidden ? 'Show password' : 'Hide password',
                                    onPressed: () => setState(() => hidden = !hidden),
                                    icon: Icon(hidden
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined),
                                  ),
                                ),
                                validator: (v) =>
                                    (v ?? '').length < 6 ? 'Minimum 6 characters' : null,
                              ),
                              if (error != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 14),
                                  child: Text(
                                    error!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        color: Theme.of(context).colorScheme.error),
                                  ),
                                ),
                              const SizedBox(height: 20),
                              SizedBox(
                                width: double.infinity,
                                child: GradientButton(
                                  label: busy
                                      ? 'Please wait…'
                                      : signUp
                                          ? 'Sign Up'
                                          : 'Sign In',
                                  onTap: _submit,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => setState(() {
                              signUp = !signUp;
                              error = null;
                            }),
                    child: Text(
                        signUp ? 'Already a member? Sign in' : 'New here? Create account'),
                  ),
                  TextButton(
                    onPressed: busy ? null : () => _enter(null),
                    child: Text('Continue as guest', style: TextStyle(color: context.muted)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your account is kept on this device only.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: context.muted),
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
