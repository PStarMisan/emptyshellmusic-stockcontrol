import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/fx.dart';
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
    final scheme = Theme.of(context).colorScheme;
    final wide = MediaQuery.sizeOf(context).width >= 980 && AppConfig.debugLoginEnabled;
    final form = _buildForm(t);
    final debug = AppConfig.debugLoginEnabled ? _DebugPanel(onPick: _debugLogin, busyEmail: _busyEmail) : null;
    return Scaffold(
      // Минималистичный экран входа в стиле Material 3: ровный фон, две карточки
      backgroundColor: scheme.surfaceContainerLowest,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: wide ? 940 : 440),
              child: wide
                  ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: FadeIn(index: 0, child: form)),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(child: FadeIn(index: 2, child: debug!)),
                    ])
                  : Column(children: [
                      FadeIn(index: 0, child: form),
                      if (debug != null) ...[
                        const SizedBox(height: AppSpacing.lg),
                        FadeIn(index: 2, child: debug),
                      ],
                    ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(TextTheme t) {
    return _SurfaceCard(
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
                ? const EqualizerLoader(size: 22, color: Colors.white)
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

/// Debug-режим: быстрый вход под любым тестовым аккаунтом (списком в стиле Material)
class _DebugPanel extends StatelessWidget {
  const _DebugPanel({required this.onPick, required this.busyEmail});
  final void Function(DebugAccount) onPick;
  final String? busyEmail;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return _SurfaceCard(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.bug_report_outlined, color: scheme.tertiary),
          const SizedBox(width: 10),
          Expanded(child: Text('Debug-режим', style: t.titleMedium)),
          Text('${debugAccounts.length} аккаунтов', style: t.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
        ]),
        const SizedBox(height: 4),
        Text('Вход в один клик под любым тестовым пользователем', style: t.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
        const SizedBox(height: AppSpacing.sm),
        for (final role in UserRole.values) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
            child: Text(role.title, style: t.labelLarge?.copyWith(color: scheme.primary)),
          ),
          for (final a in debugAccounts.where((a) => a.role == role.name))
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
              leading: CircleAvatar(
                radius: 16,
                backgroundColor: scheme.primaryContainer,
                child: Icon(_roleIcon(role), size: 16, color: scheme.onPrimaryContainer),
              ),
              title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(a.note),
              trailing: busyEmail == a.email
                  ? const EqualizerLoader(size: 18, bars: 4)
                  : Icon(Icons.login_rounded, size: 18, color: scheme.onSurfaceVariant),
              onTap: busyEmail == null ? () => onPick(a) : null,
            ),
        ],
      ]),
    );
  }

  IconData _roleIcon(UserRole r) => switch (r) {
        UserRole.manager => Icons.workspace_premium_outlined,
        UserRole.storekeeper => Icons.inventory_2_outlined,
        UserRole.buyer => Icons.shopping_cart_outlined,
        UserRole.employee => Icons.person_outline_rounded,
      };
}

/// Непрозрачная карточка Material 3 (без «стекла»)
class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({required this.child, this.padding = const EdgeInsets.all(AppSpacing.xl)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}
