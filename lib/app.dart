import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/app_scope.dart';
import 'core/app_state.dart';
import 'core/config.dart';
import 'core/theme.dart';
import 'features/auth/login_page.dart';
import 'features/shell/app_shell.dart';
import 'widgets/states.dart';

class EmptyShellApp extends StatelessWidget {
  const EmptyShellApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp(
          title: '${AppConfig.appName} — ${AppConfig.appSubtitle}',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: state.themeMode,
          locale: const Locale('ru'),
          supportedLocales: const [Locale('ru'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const AuthGate(),
        ),
      ),
    );
  }
}

/// Маршрутизация по состоянию сессии
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final Widget child = switch (app.status) {
      SessionStatus.loading => const _Splash(),
      SessionStatus.signedOut => const LoginPage(),
      SessionStatus.signedIn => AppShell(key: ValueKey(app.profile?.id)),
      SessionStatus.blocked => Scaffold(
          body: EmptyState(
            illustration: Illustration.box,
            title: 'Доступ отключён',
            message: 'Ваш аккаунт деактивирован или ещё не настроен. Обратитесь к руководителю.',
            action: OutlinedButton(onPressed: app.signOut, child: const Text('Выйти')),
          ),
        ),
      SessionStatus.error => Scaffold(
          body: EmptyState(
            illustration: Illustration.cable,
            title: 'Не удалось загрузить профиль',
            message: app.sessionError,
            action: Wrap(spacing: 12, children: [
              FilledButton.icon(onPressed: app.retrySession, icon: const Icon(Icons.refresh), label: const Text('Повторить')),
              OutlinedButton(onPressed: app.signOut, child: const Text('Выйти')),
            ]),
          ),
        ),
    };
    return AnimatedSwitcher(duration: const Duration(milliseconds: 350), child: child);
  }
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const MusicIllustration(kind: Illustration.vinyl, size: 120),
            const SizedBox(height: 16),
            Text(AppConfig.appName, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('Загружаем склад…', style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
      );
}

/// Показывается, если не заданы SUPABASE_URL / SUPABASE_ANON_KEY
class MisconfiguredApp extends StatelessWidget {
  const MisconfiguredApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        home: const Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Supabase не настроен.\nЗапустите с --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...\n'
                'или укажите значения в lib/core/config.dart (см. README).',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
}
