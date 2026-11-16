import 'package:flutter/foundation.dart';
import '../../data/conversations_repository.dart';
import '../../domain/models/conversation_model.dart';

class ConversationsProvider extends ChangeNotifier {
  final ConversationsRepository repository;

  List<Conversation> _conversations = [];
  bool _isLoading = false;
  String? _error;

  ConversationsProvider(this.repository);

  List<Conversation> get conversations => _conversations;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadConversations() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _conversations = await repository.getConversations();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Conversation?> startConversation(String partnerUserId) async {
    try {
      final conv = await repository.createOrGetConversation(partnerUserId);
      final index = _conversations.indexWhere((c) => c.id == conv.id);
      if (index >= 0) {
        _conversations[index] = conv;
      } else {
        _conversations.insert(0, conv);
      }
      notifyListeners();
      return conv;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return null;
    }
  }

  Future<void> toggleScv(String conversationId, bool currentVal) async {
    final newVal = !currentVal;
    try {
      await repository.toggleScv(conversationId, newVal);
      final index = _conversations.indexWhere((c) => c.id == conversationId);
      if (index >= 0) {
        _conversations[index] = _conversations[index].copyWith(scvEnabled: newVal);
        notifyListeners();
      }
    } catch (_) {}
  }
}
