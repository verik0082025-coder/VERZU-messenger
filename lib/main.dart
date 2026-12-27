import 'package:flutter/material.dart';

void main() {
  runApp(const VerzuApp());
}

const _background = Color(0xFF09090D);
const _surface = Color(0xFF14141C);
const _surfaceAlt = Color(0xFF1D1B29);
const _violet = Color(0xFF9B75FF);
const _muted = Color(0xFF9693A5);

class VerzuApp extends StatelessWidget {
  const VerzuApp({super.key});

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
      home: const MessengerHome(),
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

  Widget _page() {
    switch (_tab) {
      case 0:
        return const _ChatsPage();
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
  const _ChatsPage();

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
        for (final chat in _demoChats) _ChatTile(chat: chat),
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
                  'Это демонстрационный интерфейс. Подключение аккаунтов и реальных сообщений — следующий этап.',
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
  const _ChatTile({required this.chat});
  final _ChatData chat;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: InkWell(
        borderRadius: BorderRadius.circular(17),
        onTap: () {},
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
