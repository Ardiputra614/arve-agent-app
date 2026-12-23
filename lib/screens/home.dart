import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';

class SummaryScreen extends StatefulWidget {
  const SummaryScreen({super.key});
  @override
  State<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends State<SummaryScreen> {
  Future<Map> load() async {
    final s = await Api.instance.get('/dashboard/summary') as Map;
    final h = await Api.instance.get('/usage/history', {'days': '14'}) as Map;
    return {...s, 'history': h['items']};
  }

  String greet() {
    final h = DateTime.now().hour;
    return h < 11 ? 'Selamat pagi' : h < 15 ? 'Selamat siang' : h < 19 ? 'Selamat sore' : 'Selamat malam';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Ringkasan')),
        body: Loader<Map>(
        load: load,
        builder: (context, s, reload) {
          final by = (s['tasks']['by_status'] as Map?) ?? {};
          final done = (by['completed'] ?? 0) as num, failed = (by['failed'] ?? 0) as num;
          final rate = done + failed == 0 ? '-' : '${(100 * done / (done + failed)).round()}%';
          final usage = s['usage'] as Map;
          final hist = (s['history'] as List).map((d) => ((d['in'] ?? 0) as num) + ((d['out'] ?? 0) as num)).toList();
          final active = s['emergency'] != null;
          return ListView(padding: const EdgeInsets.all(16), children: [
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
        ),
      );
}
