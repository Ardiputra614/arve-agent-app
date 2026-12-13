import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';
import 'more.dart';

class HomeScreen extends StatefulWidget {
  final void Function(int) onGo;
  const HomeScreen({super.key, required this.onGo});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final key = GlobalKey<LoaderState<Map>>();

  Future<Map> load() async {
    final s = await Api.instance.get('/dashboard/summary') as Map;
    final h = await Api.instance.get('/usage/history', {'days': '14'}) as Map;
    return {...s, 'history': h['items']};
  }

  String greet() {
    final h = DateTime.now().hour;
    return h < 11 ? 'Selamat pagi' : h < 15 ? 'Selamat siang' : h < 19 ? 'Selamat sore' : 'Selamat malam';
  }

  Future<void> emergency(bool active) async {
    if (!active) {
      final ok = await confirmDialog(context, 'Emergency stop', 'Hentikan semua kerja agent sekarang? Tugas terjadwal, chat, dan persetujuan ikut berhenti sampai dilanjutkan.',
          ok: 'Hentikan', danger: true);
      if (!ok) return;
    }
    try {
      await Api.instance.post('/emergency', {'active': !active, 'reason': active ? '' : 'dari aplikasi'});
      key.currentState?.reload();
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) => Loader<Map>(
        key: key,
        load: load,
        builder: (context, s, reload) {
          final by = (s['tasks']['by_status'] as Map?) ?? {};
          final done = (by['completed'] ?? 0) as num, failed = (by['failed'] ?? 0) as num;
          final rate = done + failed == 0 ? '-' : '${(100 * done / (done + failed)).round()}%';
          final usage = s['usage'] as Map;
          final hist = (s['history'] as List).map((d) => ((d['in'] ?? 0) as num) + ((d['out'] ?? 0) as num)).toList();
          final active = s['emergency'] != null;
          return ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              ShaderMask(shaderCallback: (r) => C.gradient.createShader(r), child: const Icon(Icons.change_history_rounded, color: Colors.white, size: 30)),
              const SizedBox(width: 10),
              const Expanded(child: Text('ARVE AGENT', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
              IconButton(tooltip: 'Persetujuan', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ApprovalsScreen())),
                  icon: Badge(isLabelVisible: (s['approvals_pending'] ?? 0) > 0, label: Text('${s['approvals_pending']}'), child: const Icon(Icons.notifications_none))),
            ]),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF1E3A8A), Color(0xFF4C1D95)]), borderRadius: BorderRadius.circular(20)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${greet()}!', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(active ? 'Agent sedang dihentikan (emergency stop).' : (s['busy'] == true ? 'Agent sedang bekerja.' : 'Agent siap menerima perintah.'),
                    style: const TextStyle(color: Color(0xFFD6DEFF))),
                const SizedBox(height: 4),
                Text('${s['model']} · v${s['version']}', style: const TextStyle(color: Color(0xFFB4C0E8), fontSize: 12)),
              ]),
            ),
            if (s['over_budget'] != null && s['over_budget'] != '')
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Card(child: ListTile(leading: const Icon(Icons.warning_amber, color: C.warn), title: Text('Batas token ${s['over_budget']} terlampaui'),
                    subtitle: const Text('Tugas terjadwal ditunda sampai batas berganti.'))),
              ),
            SectionTitle('Ringkasan', trailing: Pill(active ? 'Berhenti' : 'Online', active ? C.bad : C.ok)),
            GridView.count(
              crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: .95,
              children: [
                StatCard(Icons.pending_actions, '${s['tasks']['open']}', 'Tugas aktif'),
                StatCard(Icons.check_circle_outline, rate, 'Tingkat sukses', color: C.ok),
                StatCard(Icons.token_outlined, fmtNum(usage['today_total']), 'Token hari ini', color: C.accent2),
                StatCard(Icons.done_all, fmtNum(done), 'Tugas selesai', color: C.ok),
                StatCard(Icons.verified_user_outlined, '${s['approvals_pending']}', 'Menunggu izin', color: C.warn),
                StatCard(Icons.schedule, '${s['workflows_active']}', 'Otomasi aktif'),
              ],
            ),
            const SectionTitle('Pemakaian token 14 hari'),
            Card(child: Padding(padding: const EdgeInsets.all(14), child: Bars(hist))),
            const SectionTitle('Aksi cepat'),
            Row(children: [
              for (final q in [(Icons.chat_bubble_outline, 'Chat baru', 1), (Icons.task_alt, 'Lihat tugas', 2), (Icons.schedule, 'Otomasi', -1)])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => q.$3 >= 0 ? widget.onGo(q.$3) : Navigator.push(context, MaterialPageRoute(builder: (_) => const AutomationsScreen())),
                        child: SizedBox(height: 84, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(q.$1, color: C.accent), const SizedBox(height: 6), Text(q.$2, style: const TextStyle(fontSize: 12))])),
                      ),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: active ? C.ok : C.bad, side: BorderSide(color: active ? C.ok : C.bad), minimumSize: const Size.fromHeight(48)),
              onPressed: () => emergency(active),
              icon: Icon(active ? Icons.play_arrow : Icons.stop_circle_outlined),
              label: Text(active ? 'Lanjutkan agent' : 'Emergency stop'),
            ),
            const SectionTitle('Aktivitas terbaru'),
            if ((s['notices'] as List).isEmpty) const Text('Belum ada aktivitas.', style: TextStyle(color: C.muted)),
            for (final n in (s['notices'] as List).reversed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(child: ListTile(dense: true, title: Text(n['text'].toString().split('\n').first, maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text(n['t'].toString(), style: const TextStyle(color: C.muted, fontSize: 12)))),
              ),
          ]);
        },
      );
}
