import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/ui.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _register = false;
  bool _busy = false;
  bool _obscure = true;
  String? _error;
  String? _busyEmail;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_register) {
        await context.repo.signUp(_email.text, _password.text, _name.text);
        if (mounted && context.repo.db.auth.currentSession == null) {
          setState(() => _register = false);
          showSuccess(context, 'Аккаунт создан. Подтвердите email и войдите. Роль назначит руководитель.');
        }
      } else {
        await context.repo.signIn(_email.text, _password.text);
      }
    } catch (e) {
      if (mounted) setState(() => _error = AppError.from(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _debugLogin(DebugAccount a) async {
    setState(() {
      _busyEmail = a.email;
      _error = null;
    });
    try {
      await context.repo.signIn(a.email, AppConfig.debugPassword);
    } catch (e) {
      if (mounted) setState(() => _error = AppError.from(e).message);
    } finally {
      if (mounted) setState(() => _busyEmail = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.desktop;
    final form = _buildForm(t);
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(-0.8, -0.9),
            radius: 1.4,
            colors: [AppColors.violet.withValues(alpha: 0.28), Theme.of(context).scaffoldBackgroundColor],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: wide && AppConfig.debugLoginEnabled
                  ? ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1000),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: form),
                        const SizedBox(width: AppSpacing.xl),
                        Expanded(child: _DebugPanel(onPick: _debugLogin, busyEmail: _busyEmail)),
                      ]),
                    )
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Column(children: [
                        form,
                        if (AppConfig.debugLoginEnabled) ...[
                          const SizedBox(height: AppSpacing.xl),
                          _DebugPanel(onPick: _debugLogin, busyEmail: _busyEmail),
                        ],
                      ]),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(TextTheme t) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(16)),
              child: const Icon(Icons.graphic_eq_rounded, color: Colors.white, size: 30),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(AppConfig.appName, style: t.headlineSmall),
                Text('Складской учёт музыкального магазина', style: t.bodySmall),
              ]),
            ),
          ]),
          const SizedBox(height: AppSpacing.xl),
          Text(_register ? 'Регистрация сотрудника' : 'Вход в систему', style: t.titleLarge),
          const SizedBox(height: AppSpacing.lg),
          if (_register) ...[
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Имя и фамилия', prefixIcon: Icon(Icons.badge_outlined)),
              validator: (v) => (v ?? '').trim().length < 3 ? 'Укажите имя' : null,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.alternate_email)),
            validator: (v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch((v ?? '').trim()) ? null : 'Некорректный email',
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: _password,
            obscureText: _obscure,
            autofillHints: const [AutofillHints.password],
            onFieldSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Пароль',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            validator: (v) => (v ?? '').length < 6 ? 'Минимум 6 символов' : null,
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: _error == null
                ? const SizedBox(height: AppSpacing.lg)
                : Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: Row(children: [
                      const Icon(Icons.error_outline, color: AppColors.danger, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_error!, style: const TextStyle(color: AppColors.danger))),
                    ]),
                  ),
          ),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_register ? 'Зарегистрироваться' : 'Войти'),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            onPressed: _busy ? null : () => setState(() {
              _register = !_register;
              _error = null;
            }),
            child: Text(_register ? 'Уже есть аккаунт? Войти' : 'Новый сотрудник? Зарегистрироваться'),
          ),
          if (_register)
            Text('После регистрации вы получите роль «Сотрудник». Доступ к складам выдаёт руководитель.',
                style: t.bodySmall, textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}

/// Debug-режим: быстрый вход под любым тестовым аккаунтом
class _DebugPanel extends StatelessWidget {
  const _DebugPanel({required this.onPick, required this.busyEmail});
  final void Function(DebugAccount) onPick;
  final String? busyEmail;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.bug_report_rounded, color: AppColors.warning),
          const SizedBox(width: 8),
          Expanded(child: Text('Debug-режим: вход в один клик', style: t.titleMedium)),
          const StatusChip('12 аккаунтов', color: AppColors.warning),
        ]),
        const SizedBox(height: 4),
        Text('Тестовые пользователи всех 4 ролей с разными правами и складами.', style: t.bodySmall),
        const SizedBox(height: AppSpacing.md),
        for (final role in UserRole.values) ...[
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Text(role.title.toUpperCase(),
                style: t.labelSmall?.copyWith(letterSpacing: 1.2, color: Theme.of(context).colorScheme.primary)),
          ),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final a in debugAccounts.where((a) => a.role == role.name))
              ActionChip(
                avatar: busyEmail == a.email
                    ? const SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(_roleIcon(role), size: 16),
                label: Text('${a.name} · ${a.note}'),
                onPressed: busyEmail == null ? () => onPick(a) : null,
              ),
          ]),
        ],
      ]),
    );
  }

  IconData _roleIcon(UserRole r) => switch (r) {
        UserRole.manager => Icons.workspace_premium_rounded,
        UserRole.storekeeper => Icons.inventory_rounded,
        UserRole.buyer => Icons.shopping_cart_rounded,
        UserRole.employee => Icons.person_rounded,
      };
}

