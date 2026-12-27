import 'package:supabase_flutter/supabase_flutter.dart';

class VerzuChat {
  const VerzuChat({
    required this.id,
    required this.name,
    required this.initial,
    required this.lastMessage,
    required this.time,
    required this.username,
  });

  final String id;
  final String name;
  final String initial;
  final String lastMessage;
  final String time;
  final String username;
}

class VerzuChatService {
  VerzuChatService() : _client = Supabase.instance.client;

  final SupabaseClient _client;
  final Map<String, String> _senderNames = {};

  String get currentUserId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw const AuthException('Требуется войти в VERZU.');
    return id;
  }

  Future<List<VerzuChat>> loadChats() async {
    final userId = currentUserId;

    // Fetch chats in batches instead of making 2-3 requests per chat.
    final memberships = await _client
        .from('conversation_members')
        .select('conversation_id')
        .eq('user_id', userId);

    final ids = memberships
        .map((row) => row['conversation_id'] as String)
        .toList();
    if (ids.isEmpty) return [];

    // These reads are independent. Run them together to avoid three network
    // round trips in series, which is especially slow on mobile connections.
    final results = await Future.wait([
      _client
          .from('conversations')
          .select('id, kind, title, last_message_at')
          .inFilter('id', ids)
          .order('last_message_at', ascending: false),
      _client
          .from('conversation_members')
          .select('conversation_id, user_id, profiles(display_name, username)')
          .inFilter('conversation_id', ids)
          .neq('user_id', userId),
      _client
          .from('messages')
          .select('conversation_id, body, created_at')
          .inFilter('conversation_id', ids)
          .order('created_at', ascending: false)
          .limit(500),
    ]);
    final conversations = results[0];
    final participantRows = results[1];
    final latestMessages = results[2];

    final participantByConversation = <String, Map<String, dynamic>>{};
    for (final row in participantRows) {
      participantByConversation.putIfAbsent(
        row['conversation_id'] as String,
        () => row,
      );
    }

    final latestByConversation = <String, Map<String, dynamic>>{};
    for (final row in latestMessages) {
      latestByConversation.putIfAbsent(
        row['conversation_id'] as String,
        () => row,
      );
    }

    final result = <VerzuChat>[];
    for (final conversation in conversations) {
      final id = conversation['id'] as String;
      var name = (conversation['title'] as String?) ?? 'Новый чат';
      var username = '';

      if (conversation['kind'] == 'direct') {
        final member = participantByConversation[id];
        final profile = member?['profiles'] as Map<String, dynamic>?;
        name = (profile?['display_name'] as String?) ?? name;
        username = (profile?['username'] as String?) ?? '';
      }

      final latest = latestByConversation[id];
      var preview = 'Начните общение';
      var time = '';
      if (latest != null) {
        preview = latest['body'] as String;
        final created =
            DateTime.parse(latest['created_at'] as String).toLocal();
        time =
            '${created.hour.toString().padLeft(2, '0')}:${created.minute.toString().padLeft(2, '0')}';
      }

      result.add(VerzuChat(
        id: id,
        name: name,
        initial: name.isEmpty ? 'V' : name.substring(0, 1).toUpperCase(),
        lastMessage: preview,
        time: time,
        username: username,
      ));
    }
    return result;
  }

  Future<String> createDirectChat(String username) async {
    final result = await _client.rpc(
      'create_direct_conversation',
      params: {'target_username': username.trim()},
    );
    return result as String;
  }

  Future<String> createGroup(String title, List<String> usernames) async {
    final result = await _client.rpc(
      'create_group_conversation',
      params: {
        'p_title': title.trim(),
        'p_usernames': usernames.map((name) => name.trim()).where((name) => name.isNotEmpty).toList(),
      },
    );
    return result as String;
  }

  Stream<List<Map<String, dynamic>>> messages(String conversationId) {
    return _client
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('conversation_id', conversationId)
        .order('created_at')
        .asyncMap((rows) async {
      final senderIds = rows
          .map((row) => row['sender_id'] as String)
          .toSet()
          .toList();
      if (senderIds.isEmpty) return rows;

      final missingSenderIds =
          senderIds.where((id) => !_senderNames.containsKey(id)).toList();
      if (missingSenderIds.isNotEmpty) {
        final profiles = await _client
            .from('profiles')
            .select('id, display_name, username')
            .inFilter('id', missingSenderIds);
        for (final profile in profiles) {
          final id = profile['id'] as String;
          final displayName = (profile['display_name'] as String?)?.trim();
          final username = (profile['username'] as String?)?.trim();
          _senderNames[id] = displayName?.isNotEmpty == true
              ? displayName!
              : (username?.isNotEmpty == true ? username! : 'VERZU user');
        }
        for (final id in missingSenderIds) {
          _senderNames.putIfAbsent(id, () => 'VERZU user');
        }
      }

      return rows.map((row) => <String, dynamic>{
        ...row,
        'sender_name': _senderNames[row['sender_id']] ?? 'VERZU user',
      }).toList();
    });
  }

  Future<void> sendMessage(String conversationId, String body) async {
    final text = body.trim();
    if (text.isEmpty) return;
    await _client.from('messages').insert({
      'conversation_id': conversationId,
      'sender_id': currentUserId,
      'body': text,
    });
  }

  Future<List<Map<String, dynamic>>> loadPublicGroups() async {
    final rows = await _client
        .from('conversations')
        .select('id, title, created_at')
        .eq('kind', 'group')
        .eq('is_discoverable', true)
        .order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> joinPublicGroup(String conversationId) async {
    await _client.rpc(
      'join_public_group',
      params: {'p_conversation_id': conversationId},
    );
  }

  Future<String> createPublicGroup(String title, String developerCode) async {
    final result = await _client.rpc(
      'create_public_group',
      params: {
        'p_title': title.trim(),
        'p_code': developerCode,
      },
    );
    return result as String;
  }

  Future<Map<String, dynamic>> myProfile() async {
    return await _client
        .from('profiles')
        .select('display_name, username')
        .eq('id', currentUserId)
        .single();
  }
}
