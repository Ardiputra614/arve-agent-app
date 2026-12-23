import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'push.dart';
import 'screens/agents.dart';
import 'screens/chat.dart';
import 'screens/home.dart';
import 'screens/login.dart';
import 'screens/more.dart';
import 'screens/tasks.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.instance.load();
  runApp(const ArveApp());
}

class ArveApp extends StatefulWidget {
  const ArveApp({super.key});
  @override
  State<ArveApp> createState() => ArveAppState();
}

class ArveAppState extends State<ArveApp> {
  static final key = GlobalKey<ArveAppState>();

  void refresh() => setState(() {});

  @override
  Widget build(BuildContext context) => MaterialApp(
        key: key,
        title: 'ARVE Agent',
        debugShowCheckedModeBanner: false,
        theme: arveTheme(),
        home: Api.instance.loggedIn ? Shell(onLogout: refresh) : LoginScreen(onDone: refresh),
      );
}

/// Navigasi bawah 5 tab (spesifikasi 13.2).
class Shell extends StatefulWidget {
  final VoidCallback onLogout;
  const Shell({super.key, required this.onLogout});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;

  /// Tugas yang menunggu jawaban atau izin, untuk penanda di tab Tasks (server 2.17.0+).
  int waiting = 0;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    checkWaiting();
    Push.sync(); // daftarkan HP ini bila Firebase sudah dipasang di server
    timer = Timer.periodic(const Duration(seconds: 15), (_) => checkWaiting());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> checkWaiting() async {
    try {
      final r = await Api.instance.get('/background') as Map;
      final n = (r['waiting'] ?? 0) as int;
      if (mounted && n != waiting) setState(() => waiting = n);
    } catch (_) {} // offline atau server lama: biarkan
  }

  void go(int i) {
    setState(() => tab = i);
    checkWaiting();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onGo: go),
      const ChatScreen(),
      const TasksScreen(),
      const AgentsScreen(),
      MoreScreen(onLogout: widget.onLogout),
    ];
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: tab, children: pages)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: go,
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
          const NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: 'Chat'),
          NavigationDestination(
            icon: Badge(isLabelVisible: waiting > 0, label: Text('$waiting'), child: const Icon(Icons.task_alt_outlined)),
            selectedIcon: Badge(isLabelVisible: waiting > 0, label: Text('$waiting'), child: const Icon(Icons.task_alt)),
            label: 'Tasks',
          ),
          const NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Agents'),
          const NavigationDestination(icon: Icon(Icons.more_horiz), selectedIcon: Icon(Icons.more_horiz), label: 'More'),
        ],
      ),
      backgroundColor: C.bg,
    );
  }
}
