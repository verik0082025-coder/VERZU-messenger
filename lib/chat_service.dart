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

  String get currentUserId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw const AuthException('Требуется войти в VERZU.');
    return id;
  }

  Future<List<VerzuChat>> loadChats() async {
    final userId = currentUserId;
    final membershipRows = await _client
        .from('conversation_members')
        .select('conversation_id')
        .eq('user_id', userId);

    final ids = membershipRows
        .map((row) => row['conversation_id'] as String)
        .toList();
    if (ids.isEmpty) return [];

    final conversations = await _client
        .from('conversations')
        .select('id, kind, title, last_message_at')
        .inFilter('id', ids)
        .order('last_message_at', ascending: false);

    final result = <VerzuChat>[];
    for (final conversation in conversations) {
      final id = conversation['id'] as String;
      var name = (conversation['title'] as String?) ?? 'Новый чат';
      var username = '';
      if (conversation['kind'] == 'direct') {
        final others = await _client
            .from('conversation_members')
            .select('user_id, profiles(display_name, username)')
            .eq('conversation_id', id)
            .neq('user_id', userId)
            .limit(1);
        if (others.isNotEmpty) {
          final profile = others.first['profiles'] as Map<String, dynamic>?;
          name = (profile?['display_name'] as String?) ?? name;
          username = (profile?['username'] as String?) ?? '';
        }
      }

      final latest = await _client
          .from('messages')
          .select('body, created_at')
          .eq('conversation_id', id)
          .order('created_at', ascending: false)
          .limit(1);

      var preview = 'Начните общение';
      var time = '';
      if (latest.isNotEmpty) {
        preview = latest.first['body'] as String;
        final created = DateTime.parse(latest.first['created_at'] as String).toLocal();
        time = '${created.hour.toString().padLeft(2, '0')}:${created.minute.toString().padLeft(2, '0')}';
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
        .order('created_at');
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
