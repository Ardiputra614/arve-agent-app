import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'push.dart';
import 'screens/chat.dart';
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

/// Dua tab: Chat untuk meminta apa saja, Tugas untuk yang perlu waktu atau menunggu kamu. Sisanya di Setelan.
class Shell extends StatefulWidget {
  final VoidCallback onLogout;
  const Shell({super.key, required this.onLogout});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;

  /// Yang menunggu jawaban atau izin, untuk penanda di tab Tugas. Diambil dari data server, tanpa AI.
  int waiting = 0;
  Timer? timer;
  final tasks = GlobalKey<TasksScreenState>();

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
    var n = 0;
    try {
      n = ((await Api.instance.get('/background') as Map)['waiting'] ?? 0) as int;
    } catch (_) {} // offline atau server lama: biarkan
    try {
      n += ((await Api.instance.get('/dashboard/summary') as Map)['approvals_pending'] ?? 0) as int;
    } catch (_) {}
    if (mounted && n != waiting) setState(() => waiting = n);
  }

  void go(int i) {
    setState(() => tab = i);
    if (i == 1) tasks.currentState?.reload();
    checkWaiting();
  }

  Future<void> openSettings() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsHome(onLogout: widget.onLogout)));
    if (mounted) go(tab);
  }

  @override
  Widget build(BuildContext context) {
    Widget badge(IconData icon) => Badge(isLabelVisible: waiting > 0, label: Text('$waiting'), child: Icon(icon));
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: tab, children: [
          ChatScreen(onSettings: openSettings),
          TasksScreen(key: tasks, onSettings: openSettings),
        ]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: go,
        destinations: [
          const NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: 'Chat'),
          NavigationDestination(icon: badge(Icons.task_alt_outlined), selectedIcon: badge(Icons.task_alt), label: 'Tugas'),
        ],
      ),
      backgroundColor: C.bg,
    );
  }
}
