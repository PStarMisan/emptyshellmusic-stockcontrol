import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/background.dart';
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
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= AppBreakpoints.desktop;
    final side = Column(children: [
      _buildForm(t),
      if (AppConfig.debugLoginEnabled) ...[
        const SizedBox(height: AppSpacing.lg),
        _DebugPanel(onPick: _debugLogin, busyEmail: _busyEmail),
      ],
    ]);
    return Scaffold(
      body: Stack(fit: StackFit.expand, children: [
        // Фон: склад с коробками и инструментами, медленный «кинематографичный» наезд камеры
        const _KenBurns(asset: 'assets/images/warehouse_scene.jpg'),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: wide
                  ? [const Color(0x660B0A12), const Color(0x330B0A12), const Color(0xE60B0A12)]
                  : [const Color(0xB30B0A12), const Color(0xCC0B0A12), const Color(0xCC0B0A12)],
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x557C3AED), Color(0x00000000), Color(0x990B0A12)],
              stops: [0, 0.45, 1],
            ),
          ),
        ),
        SafeArea(
          child: wide
              ? Row(children: [
                  const Expanded(child: _Hero()),
                  SizedBox(
                    width: 500,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xl, AppSpacing.xl, AppSpacing.xl),
                      child: side,
                    ),
                  ),
                ])
              : Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: side),
                  ),
                ),
        ),
      ]),
    );
  }

  Widget _buildForm(TextTheme t) {
    return GlassPanel(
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

/// Debug-режим: быстрый вход под любым тестовым аккаунтом
class _DebugPanel extends StatelessWidget {
  const _DebugPanel({required this.onPick, required this.busyEmail});
  final void Function(DebugAccount) onPick;
  final String? busyEmail;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return GlassPanel(
      padding: const EdgeInsets.all(AppSpacing.lg),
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
                    ? const EqualizerLoader(size: 16, bars: 4)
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



/// Медленный наезд и панорама по фоновой картинке
class _KenBurns extends StatefulWidget {
  const _KenBurns({required this.asset});
  final String asset;
  @override
  State<_KenBurns> createState() => _KenBurnsState();
}

class _KenBurnsState extends State<_KenBurns> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 26))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final v = Curves.easeInOut.transform(_c.value);
          return Transform.scale(
            scale: 1.04 + 0.08 * v,
            alignment: Alignment(-0.4 + 0.8 * v, 0.2),
            child: child,
          );
        },
        child: Image.asset(widget.asset, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox()),
      );
}

/// Левая часть экрана входа на широких экранах: название, слоган и «фишки» склада
class _Hero extends StatelessWidget {
  const _Hero();
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    const white = Colors.white;
    return Padding(
      padding: const EdgeInsets.fromLTRB(56, 48, 24, 48),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.graphic_eq_rounded, color: white, size: 28),
          ),
          const SizedBox(width: 12),
          Text(AppConfig.appName, style: t.titleLarge?.copyWith(color: white, fontWeight: FontWeight.w800)),
          const SizedBox(width: 10),
          const EqualizerLoader(size: 22, color: AppColors.violetLight),
        ]),
        const Spacer(),
        FadeIn(
          index: 0,
          child: Text('Склад, где каждый\nинструмент на своём месте',
              style: t.displaySmall?.copyWith(color: white, fontWeight: FontWeight.w800, height: 1.1, letterSpacing: -1)),
        ),
        const SizedBox(height: 16),
        FadeIn(
          index: 2,
          child: Text(
            'Приёмка, выдача, инвентаризация и закупки музыкального магазина в одной облачной базе. '
            'Изменения на Android мгновенно видны в Web и Windows.',
            style: t.titleMedium?.copyWith(color: white.withValues(alpha: 0.8), fontWeight: FontWeight.w400, height: 1.4),
          ),
        ),
        const SizedBox(height: 24),
        FadeIn(
          index: 4,
          child: Wrap(spacing: 10, runSpacing: 10, children: const [
            _Feature(Icons.bolt_rounded, 'Realtime-остатки'),
            _Feature(Icons.warehouse_rounded, '3 склада на карте'),
            _Feature(Icons.qr_code_scanner_rounded, 'Сканер штрихкодов'),
            _Feature(Icons.local_shipping_rounded, 'Поставки в пути'),
            _Feature(Icons.verified_user_rounded, 'Права по ролям (RLS)'),
          ]),
        ),
        const SizedBox(height: 32),
      ]),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: AppColors.violetLight),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        ]),
      );
}
