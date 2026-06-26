import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/constants/app_theme.dart';
import 'core/services/connectivity_service.dart';
import 'core/services/sync_service.dart';
import 'features/users/presentation/providers/user_provider.dart' show authProvider;
import 'features/users/presentation/screens/login_screen.dart';
import 'app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── 1. Initialiser Firebase (optionnel – mode hors-ligne si échec) ────────
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('[Firebase] Initialisation échouée, mode local activé: $e');
  }

  // ── 2. Démarrer la surveillance de la connectivité ───────────────────────
  try {
    await ConnectivityService.instance.init();
  } catch (e) {
    debugPrint('[Connectivity] Init échouée: $e');
  }

  // ── 3. Démarrer le service de synchronisation ────────────────────────────
  SyncService.instance.start();

  runApp(const ProviderScope(child: PhytoMonitorApp()));
}

class PhytoMonitorApp extends StatelessWidget {
  const PhytoMonitorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PhytoMonitor',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('fr'), Locale('ar')],
      home: const AuthWrapper(),
    );
  }
}

class AuthWrapper extends ConsumerWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    if (auth.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return auth.isLoggedIn ? const AppShell() : const LoginScreen();
  }
}
