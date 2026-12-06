import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/theme/tokens.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.register = false});
  final bool register;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  late bool _register = widget.register;
  DateTime? _dob;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 21, now.month, now.day),
      firstDate: DateTime(1920),
      lastDate: now,
      helpText: 'Date of birth',
    );
    if (picked != null) setState(() => _dob = picked);
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_register && _dob == null) {
      setState(() => _error = 'Add your date of birth.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = ref.read(authControllerProvider.notifier);
    try {
      if (_register) {
        await auth.register(
          email: _email.text.trim(),
          password: _password.text,
          displayName: _name.text.trim(),
          dateOfBirth: _dob!,
        );
      } else {
        await auth.login(email: _email.text.trim(), password: _password.text);
      }
      if (mounted) context.pop();
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(NSpace.xl),
            children: [
              Text(
                _register ? 'Create account' : 'Welcome back',
                style: t.headlineLarge,
              ),
              const SizedBox(height: NSpace.xl),
              if (_register) ...[
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(hintText: 'Name'),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Enter your name' : null,
                ),
                const SizedBox(height: NSpace.md),
              ],
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(hintText: 'Email'),
                validator: (v) =>
                    (v ?? '').contains('@') ? null : 'Enter a valid email',
              ),
              const SizedBox(height: NSpace.md),
              TextFormField(
                controller: _password,
                obscureText: true,
                autofillHints: [
                  _register
                      ? AutofillHints.newPassword
                      : AutofillHints.password,
                ],
                decoration: const InputDecoration(hintText: 'Password'),
                validator: (v) => !_register || (v ?? '').length >= 10
                    ? null
                    : 'Use at least 10 characters',
              ),
              if (_register) ...[
                const SizedBox(height: NSpace.md),
                OutlinedButton.icon(
                  onPressed: _pickDob,
                  icon: const Icon(Icons.cake_outlined),
                  label: Text(
                    _dob == null
                        ? 'Date of birth'
                        : DateFormat.yMMMd().format(_dob!),
                  ),
                ),
                const SizedBox(height: NSpace.sm),
                Text(
                  'You must be 18 or older. Venues may check ID at the door.',
                  style: t.bodySmall?.copyWith(color: NColors.textSecondary),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: NSpace.md),
                Text(
                  _error!,
                  style: t.bodyMedium?.copyWith(color: NColors.danger),
                ),
              ],
              const SizedBox(height: NSpace.xl),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : Text(_register ? 'Create account' : 'Sign in'),
              ),
              const SizedBox(height: NSpace.md),
              TextButton(
                onPressed: () => setState(() {
                  _register = !_register;
                  _error = null;
                }),
                child: Text(
                  _register
                      ? 'I already have an account'
                      : 'New here? Create an account',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
