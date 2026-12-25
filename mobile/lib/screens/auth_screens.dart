import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app.dart';
import '../state/app_providers.dart';
import '../state/auth_providers.dart';

String? requiredEmail(String? value) =>
    value != null && value.contains('@') ? null : 'Enter a valid email';
String? requiredPassword(String? value) =>
    value != null && value.length >= 8 ? null : 'Use at least 8 characters';

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final configured = ref.watch(supabaseConfiguredProvider);
    final isBangla = context.isBangla;
    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton(
            onPressed: () {
              ref.read(localeProvider.notifier).state =
                  isBangla ? const Locale('en') : const Locale('bn');
            },
            child: Text(isBangla ? 'English' : 'বাংলা'),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.restaurant_menu,
                          size: 56, color: Color(0xFF15803D)),
                      const SizedBox(height: 16),
                      Text(
                        context.text(
                            'Welcome to FoodLens AI', 'FoodLens AI-তে স্বাগতম'),
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        context.text(
                          'Scan Bangladeshi & international meals with confidence.',
                          'আপনার প্রতিদিনের খাবারের পুষ্টিমান জানুন আত্মবিশ্বাসের সাথে।',
                        ),
                        textAlign: TextAlign.center,
                      ),
                      if (!configured) ...[
                        const SizedBox(height: 16),
                        const Card(
                          color: Color(0xFFFEF3C7),
                          child: Padding(
                            padding: EdgeInsets.all(12),
                            child: Text(
                              'Pass --dart-define=SUPABASE_URL=... and SUPABASE_ANON_KEY=... to enable authentication.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 28),
                      FilledButton(
                        onPressed: () => context.go('/register'),
                        child: Text(context.text(
                            'Create account', 'অ্যাকাউন্ট তৈরি করুন')),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: () => context.go('/login'),
                        child: Text(context.text('Log in', 'লগ ইন করুন')),
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: configured
                            ? () =>
                                ref.read(authServiceProvider).signInWithGoogle()
                            : null,
                        icon: const Icon(Icons.login),
                        label: Text(context.text(
                            'Continue with Google', 'Google দিয়ে চালিয়ে যান')),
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
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});
  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController(),
      email = TextEditingController(),
      password = TextEditingController();
  bool loading = false;
  String? error;

  Future<void> submit() async {
    if (!formKey.currentState!.validate()) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final response = await ref
          .read(authServiceProvider)
          .register(email.text.trim(), password.text, name.text.trim());
      if (!mounted) return;
      context.go(response.session == null ? '/verify-email' : '/onboarding');
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthForm(
        title:
            context.text('Create your account', 'আপনার অ্যাকাউন্ট তৈরি করুন'),
        formKey: formKey,
        fields: [
          TextFormField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Full name'),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Enter your name' : null),
          TextFormField(
              controller: email,
              decoration: const InputDecoration(labelText: 'Email'),
              keyboardType: TextInputType.emailAddress,
              validator: requiredEmail),
          TextFormField(
              controller: password,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true,
              validator: requiredPassword),
        ],
        error: error,
        loading: loading,
        actionLabel: context.text('Register', 'নিবন্ধন'),
        onSubmit: submit,
        footer: TextButton(
            onPressed: () => context.go('/login'),
            child: Text(context.text(
                'Already have an account?', 'ইতিমধ্যে অ্যাকাউন্ট আছে?'))),
      );
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final formKey = GlobalKey<FormState>();
  final email = TextEditingController(), password = TextEditingController();
  bool loading = false;
  String? error;

  Future<void> submit() async {
    if (!formKey.currentState!.validate()) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      await ref
          .read(authServiceProvider)
          .login(email.text.trim(), password.text);
      if (mounted) context.go('/home');
    } catch (e) {
      setState(
          () => error = 'Unable to sign in. Check your email and password.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthForm(
        title: context.text('Log in', 'লগ ইন করুন'),
        formKey: formKey,
        fields: [
          TextFormField(
              controller: email,
              decoration: const InputDecoration(labelText: 'Email'),
              validator: requiredEmail),
          TextFormField(
              controller: password,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true,
              validator: requiredPassword),
        ],
        error: error,
        loading: loading,
        actionLabel: context.text('Log in', 'লগ ইন'),
        onSubmit: submit,
        footer: Column(children: [
          TextButton(
              onPressed: () => context.go('/forgot-password'),
              child: Text(
                  context.text('Forgot password?', 'পাসওয়ার্ড ভুলে গেছেন?'))),
          TextButton(
              onPressed: () => context.go('/register'),
              child:
                  Text(context.text('Create account', 'অ্যাকাউন্ট তৈরি করুন'))),
        ]),
      );
}

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordState();
}

class _ForgotPasswordState extends ConsumerState<ForgotPasswordScreen> {
  final email = TextEditingController();
  bool loading = false;
  String? message;
  Future<void> submit() async {
    final validation = requiredEmail(email.text);
    if (validation != null) {
      setState(() => message = validation);
      return;
    }
    setState(() => loading = true);
    try {
      await ref.read(authServiceProvider).sendPasswordReset(email.text.trim());
      setState(
          () => message = 'If the account exists, a reset link has been sent.');
    } catch (e) {
      setState(() => message = 'Unable to send reset email.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(context.text('Reset password', 'পাসওয়ার্ড রিসেট'))),
        body: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              TextField(
                  controller: email,
                  decoration: const InputDecoration(labelText: 'Email')),
              const SizedBox(height: 16),
              if (message != null) Text(message!),
              FilledButton(
                  onPressed: loading ? null : submit,
                  child: Text(
                      context.text('Send reset link', 'রিসেট লিংক পাঠান'))),
            ])),
      );
}

class EmailVerificationScreen extends ConsumerWidget {
  const EmailVerificationScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(
            title: Text(context.text('Verify your email', 'ইমেইল যাচাই করুন'))),
        body: Center(
            child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(context.text('Check your inbox, then return to log in.',
                      'ইনবক্স দেখুন, তারপর লগ ইন করতে ফিরুন।')),
                  FilledButton(
                      onPressed: () => context.go('/login'),
                      child: Text(context.text(
                          'Continue to login', 'লগ ইন চালিয়ে যান'))),
                ]))),
      );
}

class AuthForm extends StatelessWidget {
  const AuthForm(
      {required this.title,
      required this.formKey,
      required this.fields,
      required this.error,
      required this.loading,
      required this.actionLabel,
      required this.onSubmit,
      required this.footer,
      super.key});
  final String title, actionLabel;
  final GlobalKey<FormState> formKey;
  final List<Widget> fields;
  final String? error;
  final bool loading;
  final VoidCallback onSubmit;
  final Widget footer;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Form(
            key: formKey,
            child: ListView(padding: const EdgeInsets.all(24), children: [
              ...fields.map((field) => Padding(
                  padding: const EdgeInsets.only(bottom: 16), child: field)),
              if (error != null)
                Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error))),
              FilledButton(
                  onPressed: loading ? null : onSubmit,
                  child: loading
                      ? const CircularProgressIndicator()
                      : Text(actionLabel)),
              footer,
            ])),
      );
}
