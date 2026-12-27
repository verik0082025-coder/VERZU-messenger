import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'connection_check_page.dart';

const _bg = Color(0xFF09090D);
const _panel = Color(0xFF14141C);
const _violet = Color(0xFF9B75FF);
const _muted = Color(0xFF9693A5);

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _isRegister = false;
  bool _busy = false;
  bool _obscure = true;
  String? _error;
  String? _notice;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || password.length < 6 ||
        (_isRegister && _name.text.trim().isEmpty)) {
      setState(() => _error = 'Заполни поля. Пароль — минимум 6 символов.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });

    try {
      final auth = Supabase.instance.client.auth;
      if (_isRegister) {
        final response = await auth.signUp(
          email: email,
          password: password,
          data: {'display_name': _name.text.trim()},
        );
        if (response.session == null && mounted) {
          setState(() => _notice =
              'Аккаунт создан. Проверь почту и подтверди адрес, затем войди.');
        }
      } else {
        await auth.signInWithPassword(email: email, password: password);
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Не удалось выполнить запрос. Проверь подключение.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 76,
                      height: 76,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _violet.withValues(alpha: .16),
                        borderRadius: BorderRadius.circular(25),
                        border: Border.all(color: _violet.withValues(alpha: .3)),
                      ),
                      child: const Text('V', style: TextStyle(
                        color: _violet, fontSize: 46, fontWeight: FontWeight.w900,
                      )),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text('VERZU', textAlign: TextAlign.center, style: TextStyle(
                    fontSize: 30, letterSpacing: 5, fontWeight: FontWeight.w900,
                  )),
                  const SizedBox(height: 7),
                  const Text('ТВОЯ СВЯЗЬ. ТВОИ ПРАВИЛА.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _muted, fontSize: 10, letterSpacing: 2),
                  ),
                  const SizedBox(height: 38),
                  Text(_isRegister ? 'Создать аккаунт' : 'С возвращением',
                    style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 7),
                  Text(_isRegister
                      ? 'Зарегистрируйся, чтобы начать общаться.'
                      : 'Войди в свой аккаунт VERZU.',
                    style: const TextStyle(color: _muted, fontSize: 13)),
                  const SizedBox(height: 24),
                  if (_isRegister) ...[
                    _field(_name, 'Как тебя называть', Icons.person_outline),
                    const SizedBox(height: 13),
                  ],
                  _field(_email, 'Электронная почта', Icons.email_outlined,
                    keyboard: TextInputType.emailAddress),
                  const SizedBox(height: 13),
                  TextField(
                    controller: _password,
                    obscureText: _obscure,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.lock_outline),
                      hintText: 'Пароль',
                      filled: true,
                      fillColor: _panel,
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(_error!, style: const TextStyle(color: Color(0xFFFF7777))),
                  ],
                  if (_notice != null) ...[
                    const SizedBox(height: 14),
                    Text(_notice!, style: const TextStyle(color: Color(0xFF6DDBA6))),
                  ],
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: _violet,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    ),
                    child: _busy
                        ? const SizedBox(width: 20, height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(_isRegister ? 'Создать аккаунт' : 'Войти',
                            style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _busy ? null : () => setState(() {
                      _isRegister = !_isRegister;
                      _error = null;
                      _notice = null;
                    }),
                    child: Text(_isRegister
                        ? 'Уже есть аккаунт? Войти'
                        : 'Нет аккаунта? Зарегистрироваться',
                      style: const TextStyle(color: _violet)),
                  ),
                  TextButton.icon(
                    onPressed: _busy
                        ? null
                        : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const ConnectionCheckPage(),
                              ),
                            ),
                    icon: const Icon(Icons.network_check_rounded, size: 18),
                    label: const Text('Проверить подключение без VPN'),
                    style: TextButton.styleFrom(foregroundColor: _violet),
                  ),
                  const SizedBox(height: 24),
                  const Text('VERZU MESSENGER • BETA',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _muted, fontSize: 9, letterSpacing: 1.5)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController controller, String hint, IconData icon,
      {TextInputType? keyboard}) {
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      decoration: InputDecoration(
        prefixIcon: Icon(icon),
        hintText: hint,
        filled: true,
        fillColor: _panel,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
