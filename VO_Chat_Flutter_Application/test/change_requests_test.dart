import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vo_chat/core/config/app_config.dart';
import 'package:vo_chat/core/network/api_client.dart';
import 'package:vo_chat/core/services/supabase_auth_service.dart';
import 'package:vo_chat/core/widgets/phone_input_field.dart';
import 'package:vo_chat/features/authentication/data/auth_local_data_source.dart';
import 'package:vo_chat/features/authentication/data/auth_remote_data_source.dart';
import 'package:vo_chat/features/authentication/domain/models/auth_user.dart';
import 'package:vo_chat/features/identity/data/users_repository.dart';

void main() {
  group('CR-003: PhoneInputField & E.164 Formatting Tests', () {
    testWidgets('defaults to country dial code and returns strict E.164 phone', (tester) async {
      final controller = TextEditingController(text: '9876543210');
      final fieldKey = GlobalKey<PhoneInputFieldState>();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PhoneInputField(
              key: fieldKey,
              controller: controller,
              onChanged: (phone) {
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final fullE164 = fieldKey.currentState!.getFullE164Phone();
      final dialCode = fieldKey.currentState!.selectedCountry.dialCode;
      expect(fullE164, '${dialCode}9876543210');
      expect(fullE164.startsWith('+'), isTrue);
    });

    testWidgets('preserves already prefixed E.164 phone numbers without duplicate dial codes', (tester) async {
      final controller = TextEditingController(text: '+12345678901');
      final fieldKey = GlobalKey<PhoneInputFieldState>();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PhoneInputField(
              key: fieldKey,
              controller: controller,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(fieldKey.currentState!.getFullE164Phone(), '+12345678901');
    });
  });

  group('CR-001: SupabaseAuthService Tests', () {
    test('sendPhoneOtp and verifyPhoneOtp operate reliably in mock mode', () async {
      final config = AppConfig(
        environment: Environment.dev,
        appName: 'VO Chat',
        apiBaseUrl: 'http://localhost:3000',
        socketBaseUrl: 'http://localhost:3000',
        supabaseUrl: '',
        supabasePublishableKey: '',
      );

      final service = SupabaseAuthService(config: config);
      await service.init();

      expect(service.isInitialized, isFalse);

      // Should not throw in local mode
      await service.sendPhoneOtp('+919876543210');

      final token = await service.verifyPhoneOtp(
        normalizedE164Phone: '+919876543210',
        otpCode: '123456',
      );

      expect(token, 'mock-supabase-token-verified');
    });
  });

  group('CR-006 & CR-007: UsersRepository Endpoint Tests', () {
    const testConfig = AppConfig(
      environment: Environment.dev,
      appName: 'VO Chat Test',
      apiBaseUrl: 'https://api.test.com/api/v1',
      socketBaseUrl: 'https://api.test.com',
    );

    test('blockUser and unblockUser dispatch correct endpoints and payloads', () async {
      final mockClient = MockClient((request) async {
        if (request.url.path == '/api/v1/users/block') {
          expect(request.method, 'POST');
          final body = jsonDecode(request.body);
          expect(body['blockedId'], 'user-bad-1');
          return http.Response(jsonEncode({'success': true, 'message': 'User blocked'}), 200, headers: {'content-type': 'application/json'});
        } else if (request.url.path == '/api/v1/users/unblock') {
          expect(request.method, 'POST');
          final body = jsonDecode(request.body);
          expect(body['blockedId'], 'user-bad-1');
          return http.Response(jsonEncode({'success': true, 'message': 'User unblocked'}), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('Not Found', 404);
      });

      final apiClient = ApiClient(config: testConfig, client: mockClient);
      final repo = UsersRepositoryImpl(apiClient);

      await expectLater(repo.blockUser('user-bad-1'), completes);
      await expectLater(repo.unblockUser('user-bad-1'), completes);
    });

    test('getBlockedUsers parses response list correctly', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/v1/users/blocked');
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {
                'id': 'user-blocked-1',
                'displayName': 'Spammer',
                'phoneNumber': '+919000000001',
              }
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = ApiClient(config: testConfig, client: mockClient);
      final repo = UsersRepositoryImpl(apiClient);

      final list = await repo.getBlockedUsers();
      expect(list.length, 1);
      expect(list.first['id'], 'user-blocked-1');
      expect(list.first['displayName'], 'Spammer');
    });

    test('changePassword dispatches verification request', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/users/change-password');
        final body = jsonDecode(request.body);
        expect(body['currentPassword'], 'OldPass123!');
        expect(body['newPassword'], 'NewSecurePass456!');
        return http.Response(jsonEncode({'success': true, 'message': 'Password updated'}), 200, headers: {'content-type': 'application/json'});
      });

      final apiClient = ApiClient(config: testConfig, client: mockClient);
      final repo = UsersRepositoryImpl(apiClient);

      await expectLater(
        repo.changePassword(
          currentPassword: 'OldPass123!',
          newPassword: 'NewSecurePass456!',
        ),
        completes,
      );
    });

    test('changePhone dispatches verified Supabase token and new E.164 phone', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/users/change-phone');
        final body = jsonDecode(request.body);
        expect(body['newPhoneNumber'], '+919876543210');
        expect(body['supabaseToken'], 'mock-supabase-token-verified');
        return http.Response(jsonEncode({'success': true, 'message': 'Phone number updated'}), 200, headers: {'content-type': 'application/json'});
      });

      final apiClient = ApiClient(config: testConfig, client: mockClient);
      final repo = UsersRepositoryImpl(apiClient);

      await expectLater(
        repo.changePhone(
          newPhoneNumber: '+919876543210',
          supabaseToken: 'mock-supabase-token-verified',
        ),
        completes,
      );
    });

    test('updateProfile uses PATCH /users/me matching backend route', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'PATCH');
        expect(request.url.path, '/api/v1/users/me');
        final body = jsonDecode(request.body);
        expect(body['displayName'], 'Updated Name');
        return http.Response(jsonEncode({'success': true, 'data': {'displayName': 'Updated Name'}}), 200, headers: {'content-type': 'application/json'});
      });

      final apiClient = ApiClient(config: testConfig, client: mockClient);
      final repo = UsersRepositoryImpl(apiClient);
      await expectLater(repo.updateProfile(displayName: 'Updated Name'), completes);
    });
  });

  group('Phase 7 Security Hardening: Mobile Auth & Storage', () {
    test('SupabaseAuthService fails closed in production when uninitialized', () async {
      const prodConfig = AppConfig(
        environment: Environment.prod,
        appName: 'VO Chat',
        apiBaseUrl: 'https://api.example.com/api/v1',
        socketBaseUrl: 'https://api.example.com',
      );
      final service = SupabaseAuthService(config: prodConfig);
      await service.init();

      await expectLater(service.sendPhoneOtp('+919876543210'), throwsStateError);
      await expectLater(
        service.verifyPhoneOtp(normalizedE164Phone: '+919876543210', otpCode: '123456'),
        throwsStateError,
      );
    });

    test('SecureAuthLocalDataSource persists tokens, user, and random device ID', () async {
      final local = SecureAuthLocalDataSource();
      const tokens = AuthTokens(accessToken: 'acc-1', refreshToken: 'ref-1', expiresIn: 900);
      const user = AuthUser(id: 'u-1', phoneNumber: '+919876543210', displayName: 'Alice');

      await local.saveTokens(tokens);
      await local.saveUser(user);
      final devId1 = await local.getDeviceIdentifier();
      final devId2 = await local.getDeviceIdentifier();

      expect((await local.getTokens())?.accessToken, 'acc-1');
      expect((await local.getUser())?.id, 'u-1');
      expect(devId1, isNotEmpty);
      expect(devId1, devId2);

      await local.clearAuthData();
      expect(await local.getTokens(), isNull);
      expect(await local.getUser(), isNull);
    });

    test('AuthRemoteDataSourceImpl calls checkPhoneExists and server-side otp/verify', () async {
      const apiTestConfig = AppConfig(
        environment: Environment.dev,
        appName: 'VO Chat Test',
        apiBaseUrl: 'https://api.test.com/api/v1',
        socketBaseUrl: 'https://api.test.com',
      );
      final mockClient = MockClient((request) async {
        if (request.url.path == '/api/v1/auth/check-phone') {
          final body = jsonDecode(request.body);
          expect(body['phoneNumber'], '+919876543210');
          return http.Response(
            jsonEncode({'success': true, 'data': {'exists': true}}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path == '/api/v1/auth/otp/verify') {
          final body = jsonDecode(request.body);
          expect(body['phoneNumber'], '+919876543210');
          expect(body['otpCode'], '654321');
          return http.Response(
            jsonEncode({'success': true, 'data': {'verifiedToken': 'server-proof-jwt'}}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final apiClient = ApiClient(config: apiTestConfig, client: mockClient);
      final remote = AuthRemoteDataSourceImpl(apiClient);

      expect(await remote.checkPhoneExists('+919876543210'), isTrue);
      expect(
        await remote.verifyOtp(phoneNumber: '+919876543210', otpCode: '654321'),
        'server-proof-jwt',
      );
    });
  });
}
