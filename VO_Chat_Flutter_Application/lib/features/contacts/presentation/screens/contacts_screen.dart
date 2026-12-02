import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/widgets/phone_input_field.dart';
import '../../../../core/widgets/vo_button.dart';
import '../../../../core/widgets/vo_scaffold.dart';
import '../../../conversations/data/conversations_repository.dart';
import '../../../conversations/domain/models/conversation_model.dart';
import '../../../conversations/presentation/providers/conversations_provider.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  final _searchPhoneController = TextEditingController();
  final _phoneFieldKey = GlobalKey<PhoneInputFieldState>();

  bool _isSearching = false;
  String? _searchError;
  ConversationPartner? _foundUser;

  @override
  void dispose() {
    _searchPhoneController.dispose();
    super.dispose();
  }

  void _showNewContactDialog() {
    _searchPhoneController.clear();
    setState(() {
      _searchError = null;
      _foundUser = null;
      _isSearching = false;
    });

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (bottomSheetContext, setModalState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(bottomSheetContext).viewInsets.bottom + 20,
                  left: 20,
                  right: 20,
                  top: 20,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Add New Contact',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Search for a VO Chat user by their exact registered phone number.',
                      style: TextStyle(color: AppColors.lightTextSecondary, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    PhoneInputField(
                      key: _phoneFieldKey,
                      controller: _searchPhoneController,
                      labelText: 'Contact Phone Number',
                    ),
                    const SizedBox(height: 16),
                    if (_isSearching)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(12.0),
                          child: CircularProgressIndicator(),
                        ),
                      ),
                    if (_searchError != null)
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: AppColors.alertRed.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.alertRed.withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          _searchError!,
                          style: const TextStyle(color: AppColors.alertRed, fontSize: 13),
                        ),
                      ),
                    if (_foundUser != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: AppColors.secureGreen.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.secureGreen.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: AppColors.primary,
                              child: Text(
                                _foundUser!.nameOrPhone[0].toUpperCase(),
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _foundUser!.nameOrPhone,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                  Text(
                                    _foundUser!.phoneNumber,
                                    style: const TextStyle(color: AppColors.lightTextSecondary, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => _startChatWithUser(_foundUser!, ctx),
                              child: const Text('Chat'),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (_foundUser == null && !_isSearching)
                      VoButton(
                        label: 'Lookup Contact',
                        onPressed: () async {
                          final fullPhone = _phoneFieldKey.currentState?.getFullE164Phone() ??
                              _searchPhoneController.text.trim();
                          if (fullPhone.isEmpty) return;

                          setModalState(() {
                            _isSearching = true;
                            _searchError = null;
                            _foundUser = null;
                          });

                          try {
                            final repo = sl<ConversationsRepository>();
                            final results = await repo.searchUsers(fullPhone);

                            setModalState(() {
                              _isSearching = false;
                              if (results.isEmpty) {
                                _searchError = 'No user found with phone $fullPhone. Ensure the number is registered.';
                              } else {
                                _foundUser = results.first;
                              }
                            });
                          } catch (e) {
                            setModalState(() {
                              _isSearching = false;
                              _searchError = 'Search failed: $e';
                            });
                          }
                        },
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _startChatWithUser(ConversationPartner partner, [BuildContext? sheetCtx]) async {
    if (sheetCtx != null) {
      Navigator.pop(sheetCtx);
    }
    final convProvider = context.read<ConversationsProvider>();
    final conv = await convProvider.startConversation(partner.id);
    if (conv != null && mounted) {
      context.push('/chat/${conv.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final convProvider = context.watch<ConversationsProvider>();

    // Deduplicate contacts from existing conversation list
    final knownContacts = <String, ConversationPartner>{};
    for (final conv in convProvider.conversations) {
      knownContacts[conv.partner.id] = conv.partner;
    }
    final contactList = knownContacts.values.toList();

    return VoScaffold(
      appBar: AppBar(
        title: const Text('Select Contact'),
      ),
      body: ListView(
        children: [
          // Action Tile: New Contact
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppColors.primary,
              child: Icon(Icons.person_add_alt_1_outlined, color: Colors.white, size: 20),
            ),
            title: const Text(
              'New Contact',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            subtitle: const Text('Add by exact phone number'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showNewContactDialog,
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Text(
              'CONTACTS ON VO CHAT (${contactList.length})',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
                color: AppColors.lightTextSecondary,
              ),
            ),
          ),
          if (contactList.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32.0),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.contacts_outlined, size: 48, color: AppColors.lightTextSecondary.withValues(alpha: 0.5)),
                    const SizedBox(height: 12),
                    Text(
                      'No saved contacts yet',
                      style: theme.textTheme.titleMedium?.copyWith(color: AppColors.lightTextSecondary),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Tap "New Contact" above to search by phone number.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.lightTextSecondary, fontSize: 13),
                    ),
                  ],
                ),
              ),
            )
          else
            ...contactList.map((contact) {
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.primary,
                  child: Text(
                    contact.nameOrPhone[0].toUpperCase(),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
                title: Text(
                  contact.nameOrPhone,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  contact.phoneNumber,
                  style: const TextStyle(color: AppColors.lightTextSecondary, fontSize: 13),
                ),
                trailing: const Icon(Icons.chat_bubble_outline, size: 20, color: AppColors.primary),
                onTap: () => _startChatWithUser(contact),
              );
            }),
        ],
      ),
    );
  }
}
