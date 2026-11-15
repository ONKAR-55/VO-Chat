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

  testWidgets('VoChatApp renders landing screen with title and buttons', (WidgetTester tester) async {
    await tester.pumpWidget(const VoChatApp());
    await tester.pumpAndSettle();

    // Verify app brand and welcome content
    expect(find.text('VO Chat'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
    expect(find.text('Settings & Privacy Info'), findsOneWidget);

    // Tap Get Started to navigate to conversations screen
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    expect(find.text('Conversations'), findsOneWidget);
    expect(find.text('No conversations yet'), findsOneWidget);
  });
}
