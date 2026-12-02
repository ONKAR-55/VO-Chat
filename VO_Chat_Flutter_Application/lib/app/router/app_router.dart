import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'route_names.dart';
import '../../features/authentication/presentation/screens/auth_landing_screen.dart';
import '../../features/authentication/presentation/screens/login_screen.dart';
import '../../features/authentication/presentation/screens/otp_verification_screen.dart';
import '../../features/authentication/presentation/screens/register_screen.dart';
import '../../features/contacts/presentation/screens/contact_about_screen.dart';
import '../../features/contacts/presentation/screens/contacts_screen.dart';
import '../../features/conversations/presentation/screens/conversations_screen.dart';
import '../../features/devices/presentation/screens/devices_screen.dart';
import '../../features/messaging/presentation/screens/chat_screen.dart';
import '../../features/settings/presentation/screens/account_settings_screen.dart';
import '../../features/settings/presentation/screens/notification_settings_screen.dart';
import '../../features/settings/presentation/screens/privacy_settings_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/settings/presentation/screens/storage_settings_screen.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: RouteNames.authLanding,
  routes: [
    GoRoute(
      path: RouteNames.authLanding,
      builder: (context, state) => const AuthLandingScreen(),
    ),
    GoRoute(
      path: RouteNames.login,
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: RouteNames.register,
      builder: (context, state) => const RegisterScreen(),
    ),
    GoRoute(
      path: RouteNames.otp,
      builder: (context, state) {
        final args = state.extra as OtpVerificationScreenArgs;
        return OtpVerificationScreen(args: args);
      },
    ),
    GoRoute(
      path: RouteNames.conversations,
      builder: (context, state) => const ConversationsScreen(),
    ),
    GoRoute(
      path: RouteNames.contacts,
      builder: (context, state) => const ContactsScreen(),
    ),
    GoRoute(
      path: RouteNames.contactAbout,
      builder: (context, state) {
        final args = state.extra as ContactAboutArgs;
        return ContactAboutScreen(args: args);
      },
    ),
    GoRoute(
      path: '/chat/:id',
      builder: (context, state) {
        final conversationId = state.pathParameters['id'] ?? '';
        return ChatScreen(conversationId: conversationId);
      },
    ),
    GoRoute(
      path: RouteNames.devices,
      builder: (context, state) => const DevicesScreen(),
    ),
    GoRoute(
      path: RouteNames.settings,
      builder: (context, state) => const SettingsScreen(),
    ),
    GoRoute(
      path: RouteNames.settingsAccount,
      builder: (context, state) => const AccountSettingsScreen(),
    ),
    GoRoute(
      path: RouteNames.settingsPrivacy,
      builder: (context, state) => const PrivacySettingsScreen(),
    ),
    GoRoute(
      path: RouteNames.settingsNotifications,
      builder: (context, state) => const NotificationSettingsScreen(),
    ),
    GoRoute(
      path: RouteNames.settingsStorage,
      builder: (context, state) => const StorageSettingsScreen(),
    ),
  ],
  errorBuilder: (context, state) => Scaffold(
    body: Center(
      child: Text('Page not found: ${state.uri}'),
    ),
  ),
);
