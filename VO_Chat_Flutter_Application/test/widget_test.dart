import 'package:flutter_test/flutter_test.dart';
import 'package:vo_chat/app/app.dart';
import 'package:vo_chat/core/config/app_config.dart';
import 'package:vo_chat/core/di/service_locator.dart';

void main() {
  setUp(() async {
    await sl.reset();
    await setupServiceLocator(
      config: const AppConfig(
        environment: Environment.dev,
        appName: 'VO Chat Test',
        apiBaseUrl: 'http://localhost:3000/api/v1',
        socketBaseUrl: 'http://localhost:3000',
        enableDebugLogging: false,
      ),
    );
  });

  tearDown(() async {
    await sl.reset();
  });

  testWidgets('VoChatApp renders landing screen and navigates to sign in', (WidgetTester tester) async {
    await tester.pumpWidget(const VoChatApp());
    await tester.pumpAndSettle();

    // Verify app brand and welcome content
    expect(find.text('VO Chat'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Settings & Privacy Info'), findsOneWidget);

    // Tap Sign In button to navigate to Login screen
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    // Verify Login Screen widgets
    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Phone Number'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
  });
}
