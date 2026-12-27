import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_config.dart';
import 'auth_screen.dart';
import 'connection_check_page.dart';
import 'live_chats_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (supabaseConfigured) {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
    );
  }
  runApp(const VerzuApp(supabaseConfigured: supabaseConfigured));
}

const _background = Color(0xFF09090D);
const _surface = Color(0xFF14141C);
const _surfaceAlt = Color(0xFF1D1B29);
const _violet = Color(0xFF9B75FF);
const _muted = Color(0xFF9693A5);

// Dialog routes finish their reverse animation after showDialog returns.
// Keep text controllers alive until their TextFields are fully unmounted.
void _disposeDialogController(TextEditingController controller) {
  Future<void>.delayed(const Duration(milliseconds: 500), controller.dispose);
}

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
              onSettings: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
              ),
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
        return const LiveChatsPage();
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
  const _TopBar({required this.title, this.onSettings});
  final String title;
  final VoidCallback? onSettings;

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
          if (onSettings != null)
            IconButton(
              onPressed: onSettings,
              icon: const Icon(Icons.settings_rounded, color: _violet),
              tooltip: 'Настройки',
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

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<void> _openDeveloperMenu(BuildContext context) async {
    final codeController = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Меню разработчика'),
        content: TextField(
          controller: codeController,
          autofocus: true,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Код разработчика',
            prefixIcon: Icon(Icons.key_rounded),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, codeController.text),
            child: const Text('Продолжить'),
          ),
        ],
      ),
    );
    _disposeDialogController(codeController);
    if (code == null || !context.mounted) return;

    final titleController = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Новая общедоступная группа'),
        content: TextField(
          controller: titleController,
          autofocus: true,
          maxLength: 80,
          decoration: const InputDecoration(
            labelText: 'Название группы',
            hintText: 'Например, Общага',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, titleController.text.trim()),
            child: const Text('Создать'),
          ),
        ],
      ),
    );
    _disposeDialogController(titleController);
    if (title == null || title.trim().isEmpty || !context.mounted) return;

    try {
      await Supabase.instance.client.rpc(
        'create_public_group',
        params: {'p_title': title.trim(), 'p_code': code},
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Общедоступная группа создана. Она уже видна в каталоге VERZU.')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Настройки'),
        backgroundColor: _surface,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('АККАУНТ И ПРИЛОЖЕНИЕ',
            style: TextStyle(color: _muted, fontSize: 10, letterSpacing: 1.5)),
          const SizedBox(height: 8),
          const _ProfileItem(Icons.lock_outline, 'Конфиденциальность'),
          const _ProfileItem(Icons.notifications_none, 'Уведомления'),
          const _ProfileItem(Icons.palette_outlined, 'Оформление'),
          const Divider(height: 28),
          ListTile(
            leading: const Icon(Icons.network_check_rounded, color: _violet),
            title: const Text('Проверка соединения'),
            subtitle: const Text('Проверить работу VERZU без VPN'),
            trailing: const Icon(Icons.chevron_right, color: _muted),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ConnectionCheckPage(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.code_rounded, color: _violet),
            title: const Text('Меню разработчика'),
            subtitle: const Text('Управление общедоступными группами'),
            trailing: const Icon(Icons.chevron_right, color: _muted),
            onTap: () => _openDeveloperMenu(context),
          ),
        ],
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
        const SizedBox(height: 12),
        FutureBuilder<Map<String, dynamic>>(
          future: Supabase.instance.client
              .from('profiles')
              .select('display_name, username')
              .eq('id', Supabase.instance.client.auth.currentUser!.id)
              .single(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final profile = snapshot.data!;
            return Column(
              children: [
                Text(profile['display_name'] as String? ?? 'VERZU user',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                SelectableText('@${profile['username'] ?? ''}',
                  style: const TextStyle(color: _violet, fontSize: 13)),
                const Text('Твой username — отправь его друзьям, чтобы они нашли тебя.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _muted, fontSize: 11)),
              ],
            );
          },
        ),
        const SizedBox(height: 28),
        const _ProfileItem(Icons.person_outline, 'Личные данные'),
        const _ProfileItem(Icons.lock_outline, 'Конфиденциальность'),
        const _ProfileItem(Icons.notifications_none, 'Уведомления'),
        const _ProfileItem(Icons.palette_outlined, 'Оформление'),
        const _ProfileItem(Icons.info_outline, 'О приложении'),
        const SizedBox(height: 20),
        FilledButton.tonalIcon(
          onPressed: () async {
            await Supabase.instance.client.auth.signOut();
          },
          icon: const Icon(Icons.logout),
          label: const Text('Выйти из аккаунта'),
        ),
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
