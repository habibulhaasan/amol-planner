import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'data/repositories/planner_repository.dart';
import 'data/services/auth_service.dart';
import 'data/services/firestore_service.dart';
import 'data/services/notification_service.dart';
import 'ui/core/app_theme.dart';
import 'ui/core/planner_vm.dart';
import 'ui/features/auth/login_screen.dart';
import 'ui/features/shell/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  final firestoreService = FirestoreService();
  firestoreService.enableOfflinePersistence();
  final notificationService = NotificationService();
  try {
    await notificationService.init();
  } catch (e, st) {
    // Never let a notification-plugin failure take the whole app down.
    debugPrint('Notification init failed: $e\n$st');
  }

  final repo = PlannerRepository(
    firestore: firestoreService,
    notifications: notificationService,
  );
  final vm = PlannerViewModel(
    authService: AuthService(),
    repository: repo,
    notifications: notificationService,
  );

  runApp(AmolPlannerApp(vm: vm));
}

class AmolPlannerApp extends StatelessWidget {
  const AmolPlannerApp({super.key, required this.vm});

  final PlannerViewModel vm;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final seed = vm.cfg.theme;
        return MaterialApp(
          title: 'Amol Planner',
          debugShowCheckedModeBanner: false,
          themeMode: vm.themeMode,
          theme: AppTheme.build(seed, Brightness.light),
          darkTheme: AppTheme.build(seed, Brightness.dark),
          home: vm.authLoading
              ? const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                )
              : vm.user == null
                  ? LoginScreen(vm: vm)
                  : !vm.ready
                      ? const Scaffold(
                          body: Center(child: CircularProgressIndicator()),
                        )
                      : AppShell(vm: vm),
        );
      },
    );
  }
}
