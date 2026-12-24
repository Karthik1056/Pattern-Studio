import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'store.dart';
import 'studio.dart' show GenerationConfig, configureGeneration;

Future<void>? _googleInitialization;

class SignInPage extends StatefulWidget {
  const SignInPage({super.key, required this.onSignedIn});

  final VoidCallback onSignedIn;

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  bool creating = false;
  bool busy = false;
  String? error;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit({required bool google}) async {
    if (busy || (!google && !form.currentState!.validate())) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final Map<String, String> payload;
      final String method;
      if (google) {
        final clientId = await platform.invokeMethod<String>('googleClientId');
        if (clientId == null || clientId.isEmpty) {
          throw const FormatException(
            'Google sign-in has not been configured.',
          );
        }
        await (_googleInitialization ??= GoogleSignIn.instance.initialize(
          serverClientId: clientId,
        ));
        final account = await GoogleSignIn.instance.authenticate();
        final idToken = account.authentication.idToken;
        if (idToken == null)
          throw const FormatException('Google did not return an ID token.');
        method = 'google';
        payload = {'idToken': idToken};
      } else {
        method = creating ? 'signup' : 'login';
        payload = {'email': email.text.trim(), 'password': password.text};
      }
      await platform.invokeMethod<void>('signIn', {
        'method': method,
        'payload': jsonEncode(payload),
      });
      if (mounted) widget.onSignedIn();
    } on GoogleSignInException catch (failure) {
      if (mounted && failure.code != GoogleSignInExceptionCode.canceled) {
        setState(
          () => error =
              'Google sign-in failed. Check your account and try again.',
        );
      }
    } on PlatformException catch (failure) {
      if (mounted)
        setState(() => error = failure.message ?? 'Could not sign in.');
    } on FormatException catch (failure) {
      if (mounted) setState(() => error = failure.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: form,
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Pattern Studio',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 16),
                    Text(creating ? 'Create an account' : 'Sign in'),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: email,
                      enabled: !busy,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(labelText: 'Email'),
                      validator: (value) =>
                          value == null || !value.contains('@')
                          ? 'Enter your email address.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: password,
                      enabled: !busy,
                      obscureText: true,
                      autofillHints: [
                        creating
                            ? AutofillHints.newPassword
                            : AutofillHints.password,
                      ],
                      decoration: const InputDecoration(labelText: 'Password'),
                      validator: (value) => (value?.length ?? 0) < 12
                          ? 'Use at least 12 characters.'
                          : null,
                      onFieldSubmitted: (_) => submit(google: false),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: busy ? null : () => submit(google: false),
                      child: Text(
                        busy
                            ? 'Please wait…'
                            : creating
                            ? 'Create account'
                            : 'Sign in',
                      ),
                    ),
                    OutlinedButton(
                      onPressed: busy ? null : () => submit(google: true),
                      child: const Text('Continue with Google'),
                    ),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => setState(() {
                              creating = !creating;
                              error = null;
                            }),
                      child: Text(
                        creating ? 'Sign in instead' : 'Create an account',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
