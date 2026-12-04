import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/planner_vm.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.vm});

  final PlannerViewModel vm;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _rePassCtrl = TextEditingController();
  bool _signUp = false;
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _rePassCtrl.dispose();
    super.dispose();
  }

  String _errText(Object e) {
    if (e is FirebaseAuthException) {
      return switch (e.code) {
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' =>
          'ইমেইল বা পাসওয়ার্ড ঠিক নয়।',
        'invalid-email' => 'ইমেইল ঠিকানাটি সঠিক নয়।',
        'email-already-in-use' => 'এই ইমেইল দিয়ে আগে থেকেই অ্যাকাউন্ট আছে।',
        'weak-password' => 'পাসওয়ার্ড কমপক্ষে ৬ অক্ষরের হতে হবে।',
        'network-request-failed' => 'ইন্টারনেট সংযোগ নেই।',
        _ => 'লগইন করা যায়নি (${e.code})। আবার চেষ্টা করুন।',
      };
    }
    return 'লগইন করা যায়নি। আবার চেষ্টা করুন।';
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = _errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.asset(
                                'assets/logo.png',
                                width: 44,
                                height: 44,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Amol Planner',
                                  style: TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'দৈনিক · মাসিক · ক্যালেন্ডার',
                                  style: TextStyle(fontSize: 12.5),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        if (_signUp) ...[
                          TextFormField(
                            controller: _nameCtrl,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'নাম',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'আপনার নাম লিখুন'
                                : null,
                          ),
                          const SizedBox(height: 12),
                        ],
                        TextFormField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'ইমেইল',
                            prefixIcon: Icon(Icons.email_outlined),
                          ),
                          validator: (v) => (v == null || !v.contains('@'))
                              ? 'সঠিক ইমেইল দিন'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _passCtrl,
                          obscureText: _obscure,
                          textInputAction: _signUp
                              ? TextInputAction.next
                              : TextInputAction.done,
                          decoration: InputDecoration(
                            labelText: 'পাসওয়ার্ড',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                          validator: (v) => (v == null || v.length < 6)
                              ? 'কমপক্ষে ৬ অক্ষরের পাসওয়ার্ড দিন'
                              : null,
                          onFieldSubmitted: (_) {
                            if (!_signUp &&
                                _formKey.currentState!.validate() &&
                                !_busy) {
                              _run(
                                () => widget.vm.signInEmail(
                                  _emailCtrl.text,
                                  _passCtrl.text,
                                ),
                              );
                            }
                          },
                        ),
                        if (_signUp) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _rePassCtrl,
                            obscureText: _obscure,
                            textInputAction: TextInputAction.done,
                            decoration: const InputDecoration(
                              labelText: 'পাসওয়ার্ড পুনরায় লিখুন',
                              prefixIcon: Icon(Icons.lock_reset_outlined),
                            ),
                            validator: (v) => v != _passCtrl.text
                                ? 'পাসওয়ার্ড মিলছে না'
                                : null,
                            onFieldSubmitted: (_) {
                              if (_formKey.currentState!.validate() && !_busy) {
                                _run(
                                  () => widget.vm.signUpEmail(
                                    _nameCtrl.text,
                                    _emailCtrl.text,
                                    _passCtrl.text,
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            _error!,
                            style: TextStyle(color: cs.error, fontSize: 13.5),
                          ),
                        ],
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _busy
                              ? null
                              : () {
                                  if (!_formKey.currentState!.validate()) {
                                    return;
                                  }
                                  _run(
                                    () => _signUp
                                        ? widget.vm.signUpEmail(
                                            _nameCtrl.text,
                                            _emailCtrl.text,
                                            _passCtrl.text,
                                          )
                                        : widget.vm.signInEmail(
                                            _emailCtrl.text,
                                            _passCtrl.text,
                                          ),
                                  );
                                },
                          child: _busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Text(
                                  _signUp ? 'অ্যাকাউন্ট খুলুন' : 'লগইন করুন',
                                ),
                        ),
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() {
                                    _signUp = !_signUp;
                                    _error = null;
                                  }),
                          child: Text(
                            _signUp
                                ? 'আগে থেকেই অ্যাকাউন্ট আছে? লগইন'
                                : 'নতুন? অ্যাকাউন্ট খুলুন',
                          ),
                        ),
                        TextButton(
                          onPressed:
                              _busy ? null : () => _run(widget.vm.signInGuest),
                          child: const Text('অতিথি হিসেবে চালিয়ে যান'),
                        ),
                      ],
                    ),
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
