import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../features/import_questions/import_screen.dart';
import '../features/prompts/prompt_screen.dart';
import '../features/question_banks/bank_study_screen.dart';
import '../features/ai_generation/ai_generation_screen.dart';
import '../features/ai_generation/generation_progress_screen.dart';
import '../features/materials/material_banks_screen.dart';
import '../features/materials/materials_screen.dart';
import '../features/study_tools/flashcards_screen.dart';
import '../features/workspace/workspace_screen.dart';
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
          const MaterialsScreen(),
    ),
    GoRoute(
      path: '/material/:materialId',
      builder: (BuildContext context, GoRouterState state) {
        final int materialId =
            int.tryParse(state.pathParameters['materialId'] ?? '') ?? 0;
        final Object? extra = state.extra;
        final String title = extra is String ? extra : '';
        return WorkspaceScreen(
          materialId: materialId,
          initialTitle: title,
        );
      },
    ),
    GoRoute(
      path: '/flashcards-collection/:bankId',
      builder: (BuildContext context, GoRouterState state) {
        final int bankId =
            int.tryParse(state.pathParameters['bankId'] ?? '') ?? 0;
        final Object? extra = state.extra;
        final String title = extra is String ? extra : '';
        return FlashcardsScreen(bankId: bankId, bankTitle: title);
      },
    ),
    GoRoute(
      path: '/ai-generate',
      builder: (BuildContext context, GoRouterState state) =>
          const AiGenerationScreen(),
    ),
    GoRoute(
      path: '/ai-progress/:operationId',
      builder: (BuildContext context, GoRouterState state) =>
          GenerationProgressScreen(
        operationId: state.pathParameters['operationId'] ?? '',
      ),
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
