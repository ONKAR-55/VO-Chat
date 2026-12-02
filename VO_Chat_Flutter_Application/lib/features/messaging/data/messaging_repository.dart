import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../domain/models/chat_message.dart';

abstract class MessagingRepository {
  Future<List<ChatMessage>> getMessages(
    String conversationId, {
    int limit = 50,
    int? beforeSequence,
    required String currentUserId,
  });

  Future<List<ChatMessage>> syncMessages(
    String conversationId, {
    required int sinceSequence,
    required String currentUserId,
    int limit = 100,
  });

  Future<ChatMessage> sendMessageRest({
    required String id,
    required String conversationId,
    required String payload,
    String envelopeType = 'text',
    required String currentUserId,
  });
}

class MessagingRepositoryImpl implements MessagingRepository {
  final ApiClient apiClient;

  MessagingRepositoryImpl(this.apiClient);

  @override
  Future<List<ChatMessage>> getMessages(
    String conversationId, {
    int limit = 50,
    int? beforeSequence,
    required String currentUserId,
  }) async {
    final queryParams = <String, String>{
      'limit': limit.toString(),
      if (beforeSequence != null) 'beforeSequence': beforeSequence.toString(),
    };

    final response = await apiClient.get(
      '${ApiEndpoints.messages}/$conversationId',
      queryParams: queryParams,
    );

    final list = response['data'] as List<dynamic>;
    return list
        .map((item) => ChatMessage.fromJson(item as Map<String, dynamic>, currentUserId: currentUserId))
        .toList();
  }

  @override
  Future<List<ChatMessage>> syncMessages(
    String conversationId, {
    required int sinceSequence,
    required String currentUserId,
    int limit = 100,
  }) async {
    final queryParams = <String, String>{
      'sinceSequence': sinceSequence.toString(),
      'limit': limit.toString(),
    };

    final response = await apiClient.get(
      '${ApiEndpoints.messages}/$conversationId/sync',
      queryParams: queryParams,
    );

    final list = response['data'] as List<dynamic>;
    return list
        .map((item) => ChatMessage.fromJson(item as Map<String, dynamic>, currentUserId: currentUserId))
        .toList();
  }

  @override
  Future<ChatMessage> sendMessageRest({
    required String id,
    required String conversationId,
    required String payload,
    String envelopeType = 'text',
    required String currentUserId,
  }) async {
    final response = await apiClient.post(
      ApiEndpoints.messages,
      body: {
        'id': id,
        'conversationId': conversationId,
        'payload': payload,
        'envelopeType': envelopeType,
        'clientTimestamp': DateTime.now().toIso8601String(),
      },
    );

    final data = response['data'] as Map<String, dynamic>;
    return ChatMessage.fromJson(data, currentUserId: currentUserId);
  }
}
