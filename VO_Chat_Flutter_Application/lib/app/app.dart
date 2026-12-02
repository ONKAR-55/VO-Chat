import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';
import '../core/di/service_locator.dart';
import '../core/services/notification_service.dart';
import '../features/authentication/presentation/providers/auth_provider.dart';
import '../features/conversations/presentation/providers/conversations_provider.dart';

class VoChatApp extends StatefulWidget {
  const VoChatApp({super.key});

  @override
  State<VoChatApp> createState() => _VoChatAppState();
}

class _VoChatAppState extends State<VoChatApp> {
  @override
  void initState() {
    super.initState();
    if (sl.isRegistered<NotificationService>()) {
      sl<NotificationService>().onNavigateToConversation = (conversationId) {
        appRouter.push('/chat/$conversationId');
      };
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(
          value: sl<AuthProvider>(),
        ),
        ChangeNotifierProvider<ConversationsProvider>.value(
          value: sl<ConversationsProvider>(),
        ),
      ],
      child: MaterialApp.router(
        title: 'VO Chat',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.system,
        routerConfig: appRouter,
      ),
    );
  }
}
