import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vo_chat/core/config/app_config.dart';
import 'package:vo_chat/core/network/api_client.dart';
import 'package:vo_chat/features/conversations/data/conversations_repository.dart';

void main() {
  const testConfig = AppConfig(
    environment: Environment.dev,
    appName: 'TestApp',
    apiBaseUrl: 'https://api.test.com/api/v1',
    socketBaseUrl: 'https://api.test.com',
  );

  group('ConversationsRepository Tests', () {
    test('getConversations parses conversation list correctly', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.path, '/api/v1/conversations');
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {
                'id': 'conv-1',
                'type': 'direct',
                'createdAt': DateTime.now().toIso8601String(),
                'updatedAt': DateTime.now().toIso8601String(),
                'partner': {
                  'id': 'user-2',
                  'phoneNumber': '+1234567890',
                  'displayName': 'Bob',
                },
                'scvEnabled': false,
                'lastMessage': {
                  'id': 'msg-1',
                  'conversationId': 'conv-1',
                  'senderId': 'user-2',
                  'sequenceNumber': 1,
                  'payload': 'Hello',
                  'deliveryStatus': 'sent',
                  'serverTimestamp': DateTime.now().toIso8601String(),
                },
              }
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final repo = ConversationsRepositoryImpl(ApiClient(config: testConfig, client: mockClient));
      final list = await repo.getConversations();

      expect(list.length, 1);
      expect(list.first.id, 'conv-1');
      expect(list.first.partner.nameOrPhone, 'Bob');
      expect(list.first.lastMessage?.payload, 'Hello');
      expect(list.first.scvEnabled, false);
    });

    test('createOrGetConversation initiates or retrieves 1:1 conversation', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/conversations');
        final body = jsonDecode(request.body);
        expect(body['partnerUserId'], 'user-3');

        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'id': 'conv-2',
              'type': 'direct',
              'createdAt': DateTime.now().toIso8601String(),
              'updatedAt': DateTime.now().toIso8601String(),
              'partner': {
                'id': 'user-3',
                'phoneNumber': '+9876543210',
                'displayName': 'Charlie',
              },
              'scvEnabled': true,
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final repo = ConversationsRepositoryImpl(ApiClient(config: testConfig, client: mockClient));
      final conv = await repo.createOrGetConversation('user-3');

      expect(conv.id, 'conv-2');
      expect(conv.partner.id, 'user-3');
      expect(conv.scvEnabled, true);
    });

    test('toggleScv updates SCV state for conversation', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'PATCH');
        expect(request.url.path, '/api/v1/conversations/conv-1/scv');
        final body = jsonDecode(request.body);
        expect(body['enabled'], true);

        return http.Response(
          jsonEncode({'success': true, 'scvEnabled': true}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final repo = ConversationsRepositoryImpl(ApiClient(config: testConfig, client: mockClient));
      final result = await repo.toggleScv('conv-1', true);

      expect(result, true);
    });

    test('searchUsers queries users endpoint', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/v1/users/search');
        expect(request.url.queryParameters['query'], 'alice');

        return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {
                'id': 'user-1',
                'phoneNumber': '+1122334455',
                'displayName': 'Alice Smith',
              }
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final repo = ConversationsRepositoryImpl(ApiClient(config: testConfig, client: mockClient));
      final results = await repo.searchUsers('alice');

      expect(results.length, 1);
      expect(results.first.id, 'user-1');
      expect(results.first.nameOrPhone, 'Alice Smith');
    });
  });
}
