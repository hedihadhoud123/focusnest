import 'package:flutter/material.dart';
import '../state/app_state.dart';
import 'main_shell.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _nick = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String _country = 'Tunisia';
  final _countries = ['Tunisia', 'Algeria', 'Morocco', 'France', 'Other'];
  bool _loading = false;
  String? _error;

  String? _req(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final err = await AppState.I.register(_first.text, _last.text, _nick.text,
        _email.text, _password.text, _country);
    if (!mounted) return;
    if (err == null) {
      Navigator.pushAndRemoveUntil(context,
          MaterialPageRoute(builder: (_) => const MainShell()), (_) => false);
    } else {
      setState(() {
        _loading = false;
        _error = err;
      });
    }
  }

  Widget _field(TextEditingController c, String label,
      {bool obscure = false,
      String? Function(String?)? validator,
      TextInputType? type}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: c,
        obscureText: obscure,
        keyboardType: type,
        decoration:
            InputDecoration(labelText: label, border: const OutlineInputBorder()),
        validator: validator ?? _req,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create account')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(children: [
            _field(_first, 'First name'),
            _field(_last, 'Last name'),
            _field(_nick, 'Nickname (min 3 characters)',
                validator: (v) =>
                    (v == null || v.trim().length < 3) ? 'Min 3 characters' : null),
            _field(_email, 'Email',
                type: TextInputType.emailAddress,
                validator: (v) =>
                    (v == null || !v.contains('@')) ? 'Invalid email' : null),
            _field(_password, 'Password (min 8 characters)',
                obscure: true,
                validator: (v) =>
                    (v == null || v.length < 8) ? 'Min 8 characters' : null),
            DropdownButtonFormField<String>(
              value: _country,
              decoration: const InputDecoration(
                  labelText: 'Country', border: OutlineInputBorder()),
              items: _countries
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) => setState(() => _country = v!),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Sign up'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
