import 'package:material_ui/material_ui.dart';

import 'api.dart';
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

  void go(int i) => setState(() => tab = i);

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
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: 'Chat'),
          NavigationDestination(icon: Icon(Icons.task_alt_outlined), selectedIcon: Icon(Icons.task_alt), label: 'Tasks'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Agents'),
          NavigationDestination(icon: Icon(Icons.more_horiz), selectedIcon: Icon(Icons.more_horiz), label: 'More'),
        ],
      ),
      backgroundColor: C.bg,
    );
  }
}
