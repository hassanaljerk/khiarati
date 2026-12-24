import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'core/theme/app_theme.dart';
import 'data/database/app_database.dart';
import 'data/repositories/ai_settings_repository.dart';
import 'data/repositories/settings_repository.dart';
import 'domain/entities/ai_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final AppDatabase database = await AppDatabase.open();
    final settings = await const SettingsRepository().load();
    final AiSettingsRepository aiSettings = AiSettingsRepository();
    final String? savedKey = await aiSettings.readApiKey(AiProviderKind.gemini);
    final bool keySetupDone = await aiSettings.isKeySetupDone();
    if (savedKey != null && !keySetupDone) {
      await aiSettings.markKeySetupDone();
    }
    // Setup is required whenever no saved key is available. Removing the key
    // later from Settings brings this screen back.
    final bool needsKeySetup = savedKey == null;
    runApp(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          bootstrapSettingsProvider.overrideWithValue(settings),
          bootstrapNeedsKeySetupProvider.overrideWithValue(needsKeySetup),
        ],
        child: const KhiaratiApp(),
      ),
    );
  } catch (error) {
    runApp(_BootstrapFailureApp(error: error));
  }
}

/// Shown only if the local database or preferences cannot be opened. The app
/// cannot run without its store of record, so this fails honestly and visibly
/// rather than showing an empty library.
class _BootstrapFailureApp extends StatelessWidget {
  const _BootstrapFailureApp({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(Icons.error_outline, size: 48),
                const SizedBox(height: 16),
                const Text(
                  'Khiarati could not open its local database.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  '$error',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
