import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'chat_service.dart';

const _chatBg = Color(0xFF09090D);
const _chatSurface = Color(0xFF14141C);
const _chatAlt = Color(0xFF1D1B29);
const _chatViolet = Color(0xFF9B75FF);
const _chatMuted = Color(0xFF9693A5);

// showDialog completes when pop starts, before the reverse transition removes
// its TextFields. Delay disposal so focused fields are not torn down mid-frame.
void _disposeDialogController(TextEditingController controller) {
  Future<void>.delayed(const Duration(milliseconds: 500), controller.dispose);
}

class LiveChatsPage extends StatefulWidget {
  const LiveChatsPage({super.key});

  @override
  State<LiveChatsPage> createState() => _LiveChatsPageState();
}

class _LiveChatsPageState extends State<LiveChatsPage> {
  final _service = VerzuChatService();
  late Future<List<VerzuChat>> _chats;

  @override
  void initState() {
    super.initState();
    _chats = _service.loadChats();
  }

  void _reload() => setState(() => _chats = _service.loadChats());

  Future<void> _newChat() async {
    final controller = TextEditingController();
    final username = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Новый диалог'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'VERZU username',
            hintText: 'username_12345',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Открыть'),
          ),
        ],
      ),
    );
    _disposeDialogController(controller);
    if (username == null || username.isEmpty || !mounted) return;
    try {
      final id = await _service.createDirectChat(username);
      _reload();
      final chats = await _service.loadChats();
      final matches = chats.where((chat) => chat.id == id);
      if (matches.isEmpty || !mounted) return;
      await _open(matches.first);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _newGroup() async {
    final titleController = TextEditingController();
    final membersController = TextEditingController();
    final values = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Создать группу'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              autofocus: true,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Название группы',
                hintText: 'Например, Друзья',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: membersController,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'VERZU username участников',
                hintText: 'user_12345, user_67890',
                helperText: 'Можно указать несколько через запятую или пробел.',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, {
              'title': titleController.text.trim(),
              'members': membersController.text.trim(),
            }),
            child: const Text('Создать'),
          ),
        ],
      ),
    );
    _disposeDialogController(titleController);
    _disposeDialogController(membersController);
    if (values == null || !mounted) return;

    final title = values['title'] ?? '';
    final usernames = (values['members'] ?? '')
        .split(RegExp(r'[,\s]+'))
        .map((value) => value.trim().replaceFirst(RegExp(r'^@'), ''))
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList();
    try {
      final id = await _service.createGroup(title, usernames);
      _reload();
      final chats = await _service.loadChats();
      final matches = chats.where((chat) => chat.id == id);
      if (matches.isNotEmpty && mounted) await _open(matches.first);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _showCreateMenu() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _chatSurface,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.person_add_alt_1, color: _chatViolet),
              title: const Text('Личный диалог'),
              onTap: () => Navigator.pop(sheetContext, 'direct'),
            ),
            ListTile(
              leading: const Icon(Icons.group_add_outlined, color: _chatViolet),
              title: const Text('Создать группу'),
              onTap: () => Navigator.pop(sheetContext, 'group'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'direct') await _newChat();
    if (choice == 'group') await _newGroup();
  }

  Future<void> _openPublicGroups() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const PublicGroupsPage(),
    ));
    if (mounted) _reload();
  }

  Future<void> _open(VerzuChat chat) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LiveChatScreen(chat: chat, service: _service),
    ));
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _chatBg,
      body: FutureBuilder<List<VerzuChat>>(
        future: _chats,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_outlined, size: 42, color: _chatMuted),
                    const SizedBox(height: 12),
                    const Text('Не удалось загрузить чаты',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Text('${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: _chatMuted, fontSize: 12)),
                    TextButton(onPressed: _reload, child: const Text('Повторить')),
                  ],
                ),
              ),
            );
          }
          final chats = snapshot.data ?? [];
          if (chats.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.forum_outlined, size: 56, color: _chatViolet),
                    const SizedBox(height: 16),
                    const Text('Пока нет диалогов',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    const Text('Найди человека по его VERZU username и начни общение.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _chatMuted)),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: _newChat,
                      icon: const Icon(Icons.add),
                      label: const Text('Новый диалог'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _newGroup,
                      icon: const Icon(Icons.group_add_outlined),
                      label: const Text('Создать группу'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _openPublicGroups,
                      icon: const Icon(Icons.public_rounded),
                      label: const Text('Открытые группы VERZU'),
                    ),
                  ],
                ),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: _chatSurface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: const TextField(
                    decoration: InputDecoration(
                      hintText: 'Поиск по чатам',
                      hintStyle: TextStyle(color: _chatMuted),
                      border: InputBorder.none,
                      icon: Icon(Icons.search_rounded, color: _chatMuted),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _openPublicGroups,
                    icon: const Icon(Icons.public_rounded),
                    label: const Text('Открытые группы VERZU'),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(
                      child: Text('ПОСЛЕДНИЕ ДИАЛОГИ',
                        style: TextStyle(color: _chatMuted, fontSize: 10,
                          letterSpacing: 1.7, fontWeight: FontWeight.w700)),
                    ),
                    TextButton.icon(
                      onPressed: _newGroup,
                      icon: const Icon(Icons.group_add_outlined, size: 17),
                      label: const Text('Группа'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final chat in chats)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
                    onTap: () => _open(chat),
                    leading: CircleAvatar(
                      radius: 26,
                      backgroundColor: _chatAlt,
                      child: Text(chat.initial,
                        style: const TextStyle(color: _chatViolet,
                          fontWeight: FontWeight.w800)),
                    ),
                    title: Text(chat.name,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(chat.lastMessage,
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _chatMuted, fontSize: 12)),
                    trailing: Text(chat.time,
                      style: const TextStyle(color: _chatMuted, fontSize: 10)),
                  ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showCreateMenu,
        backgroundColor: _chatViolet,
        foregroundColor: Colors.white,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class PublicGroupsPage extends StatefulWidget {
  const PublicGroupsPage({super.key});

  @override
  State<PublicGroupsPage> createState() => _PublicGroupsPageState();
}

class _PublicGroupsPageState extends State<PublicGroupsPage> {
  final _service = VerzuChatService();
  List<Map<String, dynamic>> _groups = [];
  Set<String> _joined = {};
  bool _loading = true;
  String? _error;
  String? _joining;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final userId = Supabase.instance.client.auth.currentUser!.id;
      final results = await Future.wait([
        _service.loadPublicGroups(),
        Supabase.instance.client
            .from('conversation_members')
            .select('conversation_id')
            .eq('user_id', userId),
      ]);
      final members = results[1] as List;
      if (!mounted) return;
      setState(() {
        _groups = results[0];
        _joined = members.map((row) => row['conversation_id'] as String).toSet();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _join(Map<String, dynamic> group) async {
    final id = group['id'] as String;
    setState(() => _joining = id);
    try {
      await _service.joinPublicGroup(id);
      if (!mounted) return;
      setState(() {
        _joined.add(id);
        _joining = null;
      });
      final chats = await _service.loadChats();
      final matches = chats.where((chat) => chat.id == id);
      if (matches.isNotEmpty && mounted) {
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => LiveChatScreen(chat: matches.first, service: _service),
        ));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _joining = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _chatBg,
      appBar: AppBar(
        backgroundColor: _chatSurface,
        title: const Text('Открытые группы'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        TextButton(onPressed: _refresh, child: const Text('Повторить')),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _refresh,
                  child: _groups.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 130),
                            Icon(Icons.public_rounded, size: 54, color: _chatViolet),
                            SizedBox(height: 14),
                            Center(child: Text('Пока нет открытых групп')),
                            SizedBox(height: 6),
                            Center(
                              child: Text(
                                'Новые общедоступные группы появятся здесь.',
                                style: TextStyle(color: _chatMuted),
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _groups.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final group = _groups[index];
                            final id = group['id'] as String;
                            final title = group['title'] as String? ?? 'Группа VERZU';
                            final joined = _joined.contains(id);
                            return Container(
                              decoration: BoxDecoration(
                                color: _chatSurface,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: ListTile(
                                leading: const CircleAvatar(
                                  backgroundColor: _chatAlt,
                                  child: Icon(Icons.groups_rounded, color: _chatViolet),
                                ),
                                title: Text(title,
                                  style: const TextStyle(fontWeight: FontWeight.w700)),
                                subtitle: const Text('Общедоступная группа VERZU',
                                  style: TextStyle(color: _chatMuted, fontSize: 11)),
                                trailing: joined
                                    ? const Text('Вы вступили',
                                        style: TextStyle(color: _chatMuted, fontSize: 11))
                                    : FilledButton(
                                        onPressed: _joining == id ? null : () => _join(group),
                                        child: _joining == id
                                            ? const SizedBox(
                                                width: 16, height: 16,
                                                child: CircularProgressIndicator(strokeWidth: 2))
                                            : const Text('Вступить'),
                                      ),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}

class LiveChatScreen extends StatefulWidget {
  const LiveChatScreen({super.key, required this.chat, required this.service});

  final VerzuChat chat;
  final VerzuChatService service;

  @override
  State<LiveChatScreen> createState() => _LiveChatScreenState();
}

class _LiveChatScreenState extends State<LiveChatScreen> {
  final _controller = TextEditingController();
  bool _sending = false;
  String? _error;
  late final Stream<List<Map<String, dynamic>>> _messageStream;

  @override
  void initState() {
    super.initState();
    _messageStream = widget.service.messages(widget.chat.id);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final body = _controller.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.service.sendMessage(widget.chat.id, body);
      _controller.clear();
    } catch (error) {
      if (mounted) setState(() => _error = 'Не удалось отправить: $error');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _formatTime(dynamic value) {
    final date = DateTime.parse(value as String).toLocal();
    return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final myId = Supabase.instance.client.auth.currentUser!.id;
    return Scaffold(
      backgroundColor: _chatBg,
      appBar: AppBar(
        backgroundColor: _chatSurface,
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: _chatAlt,
              child: Text(widget.chat.initial,
                style: const TextStyle(color: _chatViolet,
                  fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.chat.name,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  Text(widget.chat.username.isEmpty ? 'VERZU' : '@${widget.chat.username}',
                    style: const TextStyle(color: _chatMuted, fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
        actions: const [
          IconButton(onPressed: null, icon: Icon(Icons.call_outlined, color: _chatViolet)),
          IconButton(onPressed: null, icon: Icon(Icons.videocam_outlined, color: _chatViolet)),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: _messageStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Ошибка: ${snapshot.error}'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final messages = snapshot.data!;
                if (messages.isEmpty) {
                  return const Center(child: Text('Напиши первое сообщение.',
                    style: TextStyle(color: _chatMuted)));
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 18, 14, 18),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final mine = message['sender_id'] == myId;
                    return Align(
                      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment:
                            mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            child: Text(
                              (message['sender_name'] as String?) ?? 'VERZU user',
                              style: const TextStyle(
                                color: _chatViolet,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.sizeOf(context).width * .78),
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.fromLTRB(13, 10, 11, 7),
                            decoration: BoxDecoration(
                              color: mine ? _chatAlt : _chatSurface,
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(17),
                                topRight: const Radius.circular(17),
                                bottomLeft: Radius.circular(mine ? 17 : 5),
                                bottomRight: Radius.circular(mine ? 5 : 17),
                              ),
                              border: Border.all(color: mine
                                ? _chatViolet.withValues(alpha: .22)
                                : Colors.white.withValues(alpha: .04)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(message['body'] as String,
                                  style: const TextStyle(fontSize: 14, height: 1.35)),
                                const SizedBox(height: 4),
                                Text(_formatTime(message['created_at']),
                                  style: const TextStyle(color: _chatMuted, fontSize: 9)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(_error!, style: const TextStyle(color: Color(0xFFFF7777))),
            ),
          SafeArea(
            top: false,
            child: Container(
              color: _chatSurface,
              padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 5,
                      textCapitalization: TextCapitalization.sentences,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: 'Сообщение...',
                        hintStyle: const TextStyle(color: _chatMuted, fontSize: 13),
                        filled: true,
                        fillColor: _chatBg,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 15, vertical: 11),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: _chatViolet,
                    shape: const CircleBorder(),
                    child: IconButton(
                      onPressed: _sending ? null : _send,
                      icon: _sending
                        ? const SizedBox(width: 18, height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.arrow_upward_rounded,
                            color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
