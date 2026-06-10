import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:go_router/go_router.dart';
import 'core/blocs/auth/auth_bloc.dart';
import 'core/blocs/theme/theme_cubit.dart';
import 'core/services/auth_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/sync_service.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'setup/initialize_admin.dart';

/// Top-level function required by Firebase Messaging for background/terminated messages.
/// Runs in a separate Dart isolate — cannot use singletons or UI.
/// The notification banner is automatically shown by Android from the FCM payload.
/// In-app records are created when the user taps and opens the app via [onMessageOpenedApp].
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  debugPrint(
    '[FCM-BG] received: ${message.messageId} '
    'type=${message.data["type"]} key=${message.data["event_key"]}',
  );
}

void _logStartupError(String stage, Object error, [StackTrace? stackTrace]) {
  debugPrint('[startup:$stage] $error');
  if (stackTrace != null) {
    debugPrint(stackTrace.toString());
  }
}

Future<void> _bootstrapAppServices() async {
  try {
    await InitializeAdmin.setupDefaultAdmin();
  } catch (error, stackTrace) {
    _logStartupError('initialize-admin', error, stackTrace);
  }

  final syncService = SyncService();
  try {
    await syncService.syncAll();
  } catch (error, stackTrace) {
    _logStartupError('initial-sync', error, stackTrace);
  }

  try {
    syncService.startListening();
  } catch (error, stackTrace) {
    _logStartupError('sync-listener', error, stackTrace);
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    _logStartupError('flutter', details.exception, details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stackTrace) {
    _logStartupError('platform', error, stackTrace);
    return true;
  };

  try {
    await Firebase.initializeApp();
    // Must be registered before any Firebase Messaging calls.
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  } catch (error, stackTrace) {
    _logStartupError('firebase-init', error, stackTrace);
  }

  runApp(const EliezerApp());
  unawaited(_bootstrapAppServices());
}

class EliezerApp extends StatefulWidget {
  const EliezerApp({super.key});

  @override
  State<EliezerApp> createState() => _EliezerAppState();
}

class _EliezerAppState extends State<EliezerApp> {
  late final AuthBloc _authBloc;
  late final ThemeCubit _themeCubit;
  late final GoRouter _router;
  // Guard: prevents sync from retriggering after the post-sync AuthCheckRequested
  bool _syncingAfterAuth = false;

  @override
  void initState() {
    super.initState();
    _authBloc = AuthBloc(AuthService())..add(AuthCheckRequested());
    _themeCubit = ThemeCubit();
    _router = AppRouter.router(_authBloc);
  }

  @override
  void dispose() {
    _themeCubit.close();
    _authBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _authBloc),
        BlocProvider.value(value: _themeCubit),
      ],
      child: BlocBuilder<ThemeCubit, bool>(
        builder: (context, isDark) {
          return BlocListener<AuthBloc, AuthState>(
            listener: (context, state) async {
              if (state is AuthAuthenticated) {
                if (_syncingAfterAuth) {
                  // This is the post-sync refresh auth — skip sync to prevent loop
                  _syncingAfterAuth = false;
                  return;
                }
                _syncingAfterAuth = true;
                try {
                  await NotificationService().initialize(state.user);
                  await SyncService().syncAll();
                  // Re-read user from local DB — sync may have updated their role
                  if (context.mounted) {
                    context.read<AuthBloc>().add(AuthCheckRequested());
                  }
                } catch (error, stackTrace) {
                  _logStartupError('post-auth-sync', error, stackTrace);
                  _syncingAfterAuth = false;
                }
              } else if (state is AuthUnauthenticated) {
                // Unsubscribe from all FCM topics so this device stops receiving
                // notifications for the signed-out user.
                try {
                  await NotificationService().dispose();
                } catch (error, stackTrace) {
                  _logStartupError('notification-dispose', error, stackTrace);
                }
              }
            },
            child: MaterialApp.router(
              title: 'Eliezer Maize Millers',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
              routerConfig: _router,
            ),
          );
        },
      ),
    );
  }
}