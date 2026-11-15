import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vo_chat/core/config/app_config.dart';
import 'package:vo_chat/core/errors/exceptions.dart';
import 'package:vo_chat/core/network/api_client.dart';

void main() {
  const testConfig = AppConfig(
    environment: Environment.dev,
    appName: 'TestApp',
    apiBaseUrl: 'https://api.test.com/api/v1',
    socketBaseUrl: 'https://api.test.com',
  );

  group('ApiClient Tests', () {
    test('get successful JSON response returns parsed map', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.path, '/api/v1/health');
        return http.Response('{"status": "ok", "service": "VO Chat"}', 200, headers: {
          'content-type': 'application/json',
        });
      });

      final apiClient = ApiClient(config: testConfig, client: mockClient);
      final response = await apiClient.get('/health');

      expect(response, isA<Map<String, dynamic>>());
      expect(response['status'], 'ok');
    });

    test('get 401 response throws UnauthorizedException', () async {
      final mockClient = MockClient((request) async {
        return http.Response('{"error": {"message": "Invalid credentials"}}', 401);
      });

      final apiClient = ApiClient(config: testConfig, client: mockClient);

      expect(
        () => apiClient.get('/protected'),
        throwsA(isA<UnauthorizedException>()),
      );
    });

    test('post sends JSON body and headers correctly', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.headers['content-type'], contains('application/json'));
        expect(request.body, contains('test_payload'));
        return http.Response('{"success": true}', 200);
      });

      final apiClient = ApiClient(config: testConfig, client: mockClient);
      final response = await apiClient.post('/submit', body: {'message': 'test_payload'});

      expect(response['success'], isTrue);
    });
  });
}
