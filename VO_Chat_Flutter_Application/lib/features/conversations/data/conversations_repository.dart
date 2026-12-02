import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../domain/models/conversation_model.dart';

abstract class ConversationsRepository {
  Future<List<Conversation>> getConversations();
  Future<Conversation> createOrGetConversation(String partnerUserId);
  Future<Conversation> getConversation(String conversationId);
  Future<bool> toggleScv(String conversationId, bool enabled);
  Future<List<ConversationPartner>> searchUsers(String query);
}

class ConversationsRepositoryImpl implements ConversationsRepository {
  final ApiClient apiClient;

  ConversationsRepositoryImpl(this.apiClient);

  @override
  Future<List<Conversation>> getConversations() async {
    final response = await apiClient.get(ApiEndpoints.conversations);
    final list = response['data'] as List<dynamic>;
    return list.map((item) => Conversation.fromJson(item as Map<String, dynamic>)).toList();
  }

  @override
  Future<Conversation> createOrGetConversation(String partnerUserId) async {
    final response = await apiClient.post(
      ApiEndpoints.conversations,
      body: {'partnerUserId': partnerUserId},
    );
    final data = response['data'] as Map<String, dynamic>;
    return Conversation.fromJson(data);
  }

  @override
  Future<Conversation> getConversation(String conversationId) async {
    final response = await apiClient.get('${ApiEndpoints.conversations}/$conversationId');
    final data = response['data'] as Map<String, dynamic>;
    return Conversation.fromJson(data);
  }

  @override
  Future<bool> toggleScv(String conversationId, bool enabled) async {
    final response = await apiClient.patch(
      '${ApiEndpoints.conversations}/$conversationId/scv',
      body: {'enabled': enabled},
    );
    return response['scvEnabled'] as bool? ?? enabled;
  }

  @override
  Future<List<ConversationPartner>> searchUsers(String query) async {
    final response = await apiClient.get(
      '${ApiEndpoints.users}/search',
      queryParams: {'phone': query, 'query': query},
    );
    final list = response['data'] as List<dynamic>;
    return list.map((item) => ConversationPartner.fromJson(item as Map<String, dynamic>)).toList();
  }
}
