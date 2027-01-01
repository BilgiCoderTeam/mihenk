import 'dart:convert';
import 'mihenk_client.dart';

/// RN `app/src/db.ts` şemasıyla (`conversations`, `messages`, `kv`) birebir uyumlu
/// yerel sohbet ve anahtar-değer deposu; çevrimiçi olduğunda `MihenkClient` ile eşitlenir.
class LocalConversationStore {
  final List<ConversationSummary> _conversations = [];
  final Map<String, List<ChatMessageItem>> _messages = {};
  final Map<String, String> _kv = {};
  final void Function(String jsonSnapshot)? onPersist;

  LocalConversationStore({this.onPersist});

  List<ConversationSummary> listConversations() {
    final copy = List<ConversationSummary>.from(_conversations);
    copy.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return copy;
  }

  List<ChatMessageItem> listMessages(String conversationId) {
    return List.unmodifiable(_messages[conversationId] ?? const []);
  }

  String? getKv(String key) => _kv[key];

  void setKv(String key, String value) {
    _kv[key] = value;
    _emitPersist();
  }

  void upsertConversation(ConversationSummary conv) {
    final idx = _conversations.indexWhere((c) => c.id == conv.id);
    if (idx >= 0) {
      _conversations[idx] = conv;
    } else {
      _conversations.add(conv);
    }
    _emitPersist();
  }

  void appendMessage(ChatMessageItem msg) {
    final list = _messages.putIfAbsent(msg.conversationId, () => []);
    list.add(msg);
    final idx = _conversations.indexWhere((c) => c.id == msg.conversationId);
    if (idx >= 0) {
      final prev = _conversations[idx];
      _conversations[idx] = ConversationSummary(
        id: prev.id,
        title: prev.title,
        model: prev.model,
        updatedAt: msg.createdAt > 0 ? msg.createdAt : DateTime.now().millisecondsSinceEpoch,
      );
    }
    _emitPersist();
  }

  Future<void> syncFromServer(MihenkClient client) async {
    try {
      final remote = await client.fetchConversations();
      for (final c in remote) {
        upsertConversation(c);
      }
    } catch (_) {}
  }

  Future<void> loadMessagesFromServer(MihenkClient client, String convId) async {
    try {
      final remote = await client.fetchMessages(convId);
      if (remote.isNotEmpty) {
        _messages[convId] = List<ChatMessageItem>.from(remote);
        _emitPersist();
      }
    } catch (_) {}
  }

  String exportJson() {
    return jsonEncode({
      'conversations': _conversations
          .map((c) => {'id': c.id, 'title': c.title, 'model': c.model, 'updatedAt': c.updatedAt})
          .toList(),
      'messages': _messages.map((k, v) => MapEntry(
            k,
            v
                .map((m) => {
                      'id': m.id,
                      'conversationId': m.conversationId,
                      'role': m.role,
                      'content': m.content,
                      'meta': m.meta,
                      'createdAt': m.createdAt,
                    })
                .toList(),
          )),
      'kv': _kv,
    });
  }

  void importJson(String raw) {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    _conversations.clear();
    _messages.clear();
    _kv.clear();

    final convs = map['conversations'] as List<dynamic>? ?? const [];
    for (final item in convs.whereType<Map<String, dynamic>>()) {
      _conversations.add(ConversationSummary(
        id: item['id']?.toString() ?? '',
        title: item['title']?.toString() ?? '',
        model: item['model']?.toString() ?? 'magibu-melez',
        updatedAt: (item['updatedAt'] as num?)?.toInt() ?? 0,
      ));
    }

    final msgs = map['messages'] as Map<String, dynamic>? ?? const {};
    msgs.forEach((convId, rawList) {
      if (rawList is List) {
        _messages[convId] = rawList.whereType<Map<String, dynamic>>().map((m) {
          return ChatMessageItem(
            id: (m['id'] as num?)?.toInt(),
            conversationId: convId,
            role: m['role']?.toString() ?? 'assistant',
            content: m['content']?.toString() ?? '',
            meta: (m['meta'] as Map<String, dynamic>?) ?? const {},
            createdAt: (m['createdAt'] as num?)?.toInt() ?? 0,
          );
        }).toList();
      }
    });

    final kv = map['kv'] as Map<String, dynamic>? ?? const {};
    kv.forEach((k, v) => _kv[k] = v.toString());
  }

  void _emitPersist() {
    onPersist?.call(exportJson());
  }
}
