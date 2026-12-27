import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_screen.dart';

// Supabase publishable keys are intended for client apps. Never place a service-role key here.
const _supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://geodzkquclvmfdhufgfo.supabase.co',
);
const _supabaseKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
  defaultValue: 'sb_publishable_qLgUtNtL2Hd9N3hzdAmZzg_l7NGS8S7',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final configured = _supabaseUrl.isNotEmpty && _supabaseKey.isNotEmpty;
  if (configured) {
    await Supabase.initialize(
      url: _supabaseUrl,
      publishableKey: _supabaseKey,
    );
  }
  runApp(VerzuApp(supabaseConfigured: configured));
}

const _background = Color(0xFF09090D);
const _surface = Color(0xFF14141C);
const _surfaceAlt = Color(0xFF1D1B29);
const _violet = Color(0xFF9B75FF);
const _muted = Color(0xFF9693A5);

class VerzuApp extends StatelessWidget {
  const VerzuApp({super.key, required this.supabaseConfigured});

  final bool supabaseConfigured;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VERZU Messenger',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _background,
        colorScheme: const ColorScheme.dark(
          primary: _violet,
          surface: _surface,
        ),
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      home: supabaseConfigured ? const AuthGate() : const MessengerHome(),
    );
  }
}


class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const AuthScreen();
        }
        final session = snapshot.data?.session ?? auth.currentSession;
        if (session == null) return const AuthScreen();
        return const MessengerHome();
      },
    );
  }
}

class MessengerHome extends StatefulWidget {
  const MessengerHome({super.key});

  @override
  State<MessengerHome> createState() => _MessengerHomeState();
}

class _MessengerHomeState extends State<MessengerHome> {
  int _tab = 0;

  static const _tabs = [
    _TabInfo('Чаты', Icons.chat_bubble_rounded),
    _TabInfo('Контакты', Icons.people_alt_rounded),
    _TabInfo('Звонки', Icons.call_rounded),
    _TabInfo('Профиль', Icons.person_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(
              title: _tabs[_tab].label,
              action: _tab == 0 ? Icons.edit_square : null,
            ),
            Expanded(child: _page()),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: _surface,
        indicatorColor: _violet.withValues(alpha: 0.18),
        selectedIndex: _tab,
        onDestinationSelected: (value) => setState(() => _tab = value),
        destinations: [
          for (final item in _tabs)
            NavigationDestination(
              icon: Icon(item.icon),
              selectedIcon: Icon(item.icon, color: _violet),
              label: item.label,
            ),
        ],
      ),
    );
  }

  void _openChat(_ChatData chat) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ChatScreen(chat: chat)),
    );
  }

  Widget _page() {
    switch (_tab) {
      case 0:
        return _ChatsPage(onChatOpen: _openChat);
      case 1:
        return const _EmptyPage(
          icon: Icons.people_alt_rounded,
          title: 'Контакты',
          subtitle: 'Здесь появятся твои друзья в VERZU.',
        );
      case 2:
        return const _EmptyPage(
          icon: Icons.call_rounded,
          title: 'Звонки',
          subtitle: 'История аудио- и видеозвонков появится здесь.',
        );
      default:
        return const _ProfilePage();
    }
  }
}

class _TabInfo {
  const _TabInfo(this.label, this.icon);
  final String label;
  final IconData icon;
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, this.action});
  final String title;
  final IconData? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: _violet.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(13),
            ),
            alignment: Alignment.center,
            child: const Text(
              'V',
              style: TextStyle(
                color: _violet,
                fontSize: 23,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                    )),
                const Text(
                  'VERZU MESSENGER',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 9,
                    letterSpacing: 2.1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (action != null)
            IconButton(
              onPressed: () {},
              icon: Icon(action, color: _violet),
              tooltip: 'Новое сообщение',
            ),
        ],
      ),
    );
  }
}

class _ChatsPage extends StatelessWidget {
  const _ChatsPage({required this.onChatOpen});

  final ValueChanged<_ChatData> onChatOpen;

  static const _demoChats = [
    _ChatData('Александр', 'Давай вечером созвонимся', '21:42', 'A', 2, true),
    _ChatData('VERZU TEAM', 'Добро пожаловать в команду!', '20:18', 'V', 0, false),
    _ChatData('Максим', 'Фото', 'Вчера', 'M', 0, false),
    _ChatData('Друзья', 'Илья: всем привет', 'Вчера', 'D', 0, false),
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      children: [
        Container(
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.04)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: const TextField(
            decoration: InputDecoration(
              hintText: 'Поиск по чатам',
              hintStyle: TextStyle(color: _muted),
              border: InputBorder.none,
              icon: Icon(Icons.search_rounded, color: _muted),
            ),
          ),
        ),
        const SizedBox(height: 22),
        const Text(
          'ПОСЛЕДНИЕ ДИАЛОГИ',
          style: TextStyle(
            color: _muted,
            fontSize: 10,
            letterSpacing: 1.7,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        for (final chat in _demoChats)
          _ChatTile(chat: chat, onTap: () => onChatOpen(chat)),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _violet.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _violet.withValues(alpha: 0.18)),
          ),
          child: const Row(
            children: [
              Icon(Icons.info_outline_rounded, color: _violet),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Аккаунты VERZU уже подключены. Реальные диалоги подключаются следующим этапом.',
                  style: TextStyle(color: Color(0xFFD4C8F5), fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ChatData {
  const _ChatData(
    this.name,
    this.message,
    this.time,
    this.initial,
    this.unread,
    this.online,
  );

  final String name;
  final String message;
  final String time;
  final String initial;
  final int unread;
  final bool online;
}

class _ChatTile extends StatelessWidget {
  const _ChatTile({required this.chat, required this.onTap});

  final _ChatData chat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: InkWell(
        borderRadius: BorderRadius.circular(17),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 3),
          child: Row(
            children: [
              Stack(
                children: [
                  CircleAvatar(
                    radius: 27,
                    backgroundColor: _surfaceAlt,
                    child: Text(
                      chat.initial,
                      style: const TextStyle(
                        color: _violet,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (chat.online)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: const Color(0xFF48D69A),
                          shape: BoxShape.circle,
                          border: Border.all(color: _background, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(chat.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 14)),
                    const SizedBox(height: 5),
                    Text(
                      chat.message,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(chat.time,
                      style: const TextStyle(color: _muted, fontSize: 10)),
                  const SizedBox(height: 7),
                  if (chat.unread > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: const BoxDecoration(
                        color: _violet,
                        borderRadius: BorderRadius.all(Radius.circular(20)),
                      ),
                      child: Text(
                        '${chat.unread}',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class _Message {
  const _Message({required this.text, required this.isMine, required this.time});
  final String text;
  final bool isMine;
  final String time;
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.chat});
  final _ChatData chat;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  final _messages = <_Message>[
    const _Message(
      text: 'Привет! Это тестовый диалог VERZU.',
      isMine: false,
      time: '21:40',
    ),
    const _Message(
      text: 'Проверяем, как работает новый мессенджер 👀',
      isMine: true,
      time: '21:41',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _sendMessage() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    final now = TimeOfDay.now().format(context);
    setState(() {
      _messages.add(_Message(text: text, isMine: true, time: now));
      _controller.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: _surface,
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: _surfaceAlt,
              child: Text(
                widget.chat.initial,
                style: const TextStyle(
                  color: _violet,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.chat.name,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    widget.chat.online ? 'в сети' : 'был(а) недавно',
                    style: const TextStyle(color: _muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.call_outlined, color: _violet),
          ),
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.videocam_outlined, color: _violet),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(14, 18, 14, 18),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final message = _messages[index];
                return Align(
                  alignment: message.isMine
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Container(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.sizeOf(context).width * 0.78,
                    ),
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.fromLTRB(13, 10, 11, 7),
                    decoration: BoxDecoration(
                      color: message.isMine ? _surfaceAlt : _surface,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(17),
                        topRight: const Radius.circular(17),
                        bottomLeft: Radius.circular(message.isMine ? 17 : 5),
                        bottomRight: Radius.circular(message.isMine ? 5 : 17),
                      ),
                      border: Border.all(
                        color: message.isMine
                            ? _violet.withValues(alpha: 0.22)
                            : Colors.white.withValues(alpha: 0.04),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          message.text,
                          style: const TextStyle(fontSize: 14, height: 1.35),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          message.time,
                          style: const TextStyle(color: _muted, fontSize: 9),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
              decoration: const BoxDecoration(
                color: _surface,
                border: Border(top: BorderSide(color: Color(0x22FFFFFF))),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () {},
                    icon: const Icon(Icons.add_circle_outline, color: _violet),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 5,
                      textCapitalization: TextCapitalization.sentences,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: InputDecoration(
                        hintText: 'Сообщение...',
                        hintStyle: const TextStyle(color: _muted, fontSize: 13),
                        filled: true,
                        fillColor: _background,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 15,
                          vertical: 11,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Material(
                    color: _violet,
                    shape: const CircleBorder(),
                    child: IconButton(
                      onPressed: _sendMessage,
                      icon: const Icon(
                        Icons.arrow_upward_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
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

class _EmptyPage extends StatelessWidget {
  const _EmptyPage({
    required this.icon,
    required this.title,
    required this.subtitle,
  });
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: _violet),
            const SizedBox(height: 16),
            Text(title,
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _muted)),
          ],
        ),
      ),
    );
  }
}

class _ProfilePage extends StatelessWidget {
  const _ProfilePage();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 24),
        const Center(
          child: CircleAvatar(
            radius: 42,
            backgroundColor: _surfaceAlt,
            child: Text('V',
                style: TextStyle(
                    color: _violet, fontSize: 34, fontWeight: FontWeight.w900)),
          ),
        ),
        const SizedBox(height: 14),
        const Center(
          child: Text('Твой профиль',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        ),
        const Center(
          child: Text('Настрой аккаунт VERZU',
              style: TextStyle(color: _muted, fontSize: 12)),
        ),
        const SizedBox(height: 28),
        const _ProfileItem(Icons.person_outline, 'Личные данные'),
        const _ProfileItem(Icons.lock_outline, 'Конфиденциальность'),
        const _ProfileItem(Icons.notifications_none, 'Уведомления'),
        const _ProfileItem(Icons.palette_outlined, 'Оформление'),
        const _ProfileItem(Icons.info_outline, 'О приложении'),
        const SizedBox(height: 20),
        const Center(
          child: Text('VERZU MESSENGER • 0.1.0',
              style: TextStyle(color: _muted, fontSize: 10, letterSpacing: 1)),
        ),
      ],
    );
  }
}

class _ProfileItem extends StatelessWidget {
  const _ProfileItem(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: _violet),
      title: Text(label, style: const TextStyle(fontSize: 14)),
      trailing: const Icon(Icons.chevron_right, color: _muted),
      onTap: () {},
    );
  }
}
