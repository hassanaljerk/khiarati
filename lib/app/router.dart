import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../features/import_questions/import_screen.dart';
import '../features/prompts/prompt_screen.dart';
import '../features/question_banks/bank_study_screen.dart';
import '../features/question_banks/banks_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/shell/shell_screen.dart';

/// Application routes. The shell (Home, Subjects, Progress, Settings) lives at
/// `/`; detail flows are pushed as named routes so the app can also be opened
/// directly at a deep link.
final GoRouter appRouter = GoRouter(
  initialLocation: '/',
  routes: <RouteBase>[
    GoRoute(
      path: '/',
      builder: (BuildContext context, GoRouterState state) =>
          const ShellScreen(),
    ),
    GoRoute(
      path: '/import',
      builder: (BuildContext context, GoRouterState state) =>
          const ImportScreen(),
    ),
    GoRoute(
      path: '/prompt',
      builder: (BuildContext context, GoRouterState state) =>
          const PromptScreen(),
    ),
    GoRoute(
      path: '/banks',
      builder: (BuildContext context, GoRouterState state) =>
          const BanksScreen(),
    ),
    GoRoute(
      path: '/settings',
      builder: (BuildContext context, GoRouterState state) =>
          const SettingsScreen(),
    ),
    GoRoute(
      path: '/bank/:bankId',
      builder: (BuildContext context, GoRouterState state) {
        final int bankId =
            int.tryParse(state.pathParameters['bankId'] ?? '') ?? 0;
        final Object? extra = state.extra;
        final String title = extra is String ? extra : '';
        return BankStudyScreen(bankId: bankId, bankTitle: title);
      },
    ),
  ],
);
