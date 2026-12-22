import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../services/account_backend.dart';
import '../services/account_service.dart';
import '../services/visit_counter.dart';
import '../theme/app_theme.dart';

/// Sign in or create an account with an emailed code: no password.
/// The same steps do both; a new email address gets a new account.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  String? _sentTo;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on AccountError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendCode() async {
    final email = _email.text.trim();
    if (!_emailPattern.hasMatch(email)) {
      setState(() => _error = 'Please enter your email address.');
      return;
    }
    await _run(() async {
      await context.read<AccountService>().sendCode(email);
      if (!mounted) return;
      setState(() => _sentTo = email);
      _code.clear();
    });
  }

  Future<void> _verify() async {
    final code = _code.text.trim();
    if (!RegExp(r'^\d{6,10}$').hasMatch(code)) {
      setState(() => _error = 'Please enter the code from the email.');
      return;
    }
    await _run(() async {
      await context.read<AccountService>().verifyCode(_sentTo!, code);
      VisitCounter.count(VisitEvent.signIn);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(const SnackBar(
        content: Text('Signed in. Your baskets are now kept in your account.'),
        behavior: SnackBarBehavior.floating,
      ));
    });
  }

  @override
  Widget build(BuildContext context) {
    final sentTo = _sentTo;
    return Scaffold(
      appBar: AppBar(title: const Text('Sign in')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(28, 16, 28, 40),
          children: [
            if (sentTo == null) ...[
              const Text('Keep your figures', style: AppText.section),
              const SizedBox(height: 10),
              const Text(
                'Sign in to keep your baskets and your choices over time, '
                'and to see them on all your devices. No password: we email '
                'you a code. New here? The same code creates your account.',
                style: AppText.label,
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                autocorrect: false,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendCode(),
                decoration: const InputDecoration(
                  labelText: 'Email address',
                  border: OutlineInputBorder(),
                ),
              ),
            ] else ...[
              const Text('Check your email', style: AppText.section),
              const SizedBox(height: 10),
              Text(
                'We sent a code to $sentTo. Enter it here. It works for one '
                'hour. Nothing there? Look in your spam folder.',
                style: AppText.label,
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _code,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _verify(),
                style: AppText.section.copyWith(letterSpacing: 6),
                decoration: const InputDecoration(
                  labelText: 'Code',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!,
                  style: AppText.label.copyWith(color: AppColors.errorText)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52)),
              onPressed: _busy ? null : (sentTo == null ? _sendCode : _verify),
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(sentTo == null ? 'Send me a code' : 'Sign in'),
            ),
            if (sentTo != null) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy ? null : _sendCode,
                child: const Text('Send a new code'),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                          _sentTo = null;
                          _error = null;
                        }),
                child: const Text('Use another email address'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
