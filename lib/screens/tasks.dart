import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../markdown.dart';
import '../ui.dart';
import 'chat.dart';
import 'more.dart';
import 'task_card.dart';

/// Bagian daftar Tugas untuk status sebuah tugas: 0 menunggu kamu, 1 dikerjakan, 2 selesai.
int taskGroup(Map t) => switch (t['status']) {
      'review' || 'approval_required' => 0,
      'completed' || 'failed' || 'cancelled' => 2,
      _ => 1,
    };

class TasksScreen extends StatefulWidget {
  final VoidCallback? onSettings;
  const TasksScreen({super.key, this.onSettings});
  @override
  State<TasksScreen> createState() => TasksScreenState();
}

class TasksScreenState extends State<TasksScreen> {
  String q = '';
  bool allDone = false;
  final key = GlobalKey<LoaderState<Map>>();

  /// Dipanggil saat tab Tugas dibuka lagi.
  Future<void> reload() async => key.currentState?.reload();

  Future<Map> load() async {
    Future<List> items(String path, [Map<String, String>? query]) async => (await Api.instance.get(path, query) as Map)['items'] as List;
    final tasks = items('/tasks', {'limit': '300'});
    // persetujuan dan jadwal hanya tambahan: bila gagal, daftar tugas tetap tampil
    final approvals = items('/approvals').catchError((_) => <dynamic>[]);
    final jobs = items('/workflows').catchError((_) => <dynamic>[]);
    return {'tasks': await tasks, 'approvals': await approvals, 'jobs': await jobs};
  }

  Future<void> push(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    await reload();
  }

  Future<void> clearDone() async {
    if (!await confirmDialog(context, 'Hapus riwayat tugas?', 'Tugas yang selesai, gagal, atau dibatalkan dihapus. Yang masih berjalan tetap ada.',
        ok: 'Hapus', danger: true)) {
      return;
    }
    try {
      final r = await Api.instance.delete('/tasks') as Map;
      if (mounted) toast(context, '${r['deleted']} tugas dihapus.');
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
    await reload();
  }

  Widget taskRow(Map t) {
    final running = ['running', 'planning'].contains(t['status']);
    final background = t['owner'] == 'background';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            final id = t['id'] as int;
            push(background ? TaskThread(id) : TaskDetail(id));
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(t['title'] ?? '-', style: const TextStyle(fontWeight: FontWeight.w600), maxLines: 2, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 8),
                background && t['status'] == 'review' ? const Pill('Menunggu kamu', C.warn) : StatusPill(t['status'] as String?),
              ]),
              const SizedBox(height: 6),
              Text(fmtTs(t['updated_ts']), style: const TextStyle(color: C.muted, fontSize: 12)),
              if (running) ...[const SizedBox(height: 10), const LinearProgressIndicator(minHeight: 4)],
            ]),
          ),
        ),
      ),
    );
  }

  Widget approvalRow(Map a) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Card(
          child: ListTile(
            leading: const Icon(Icons.shield_outlined, color: C.warn),
            title: Text('Izin: ${a['tool']}', maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('${a['role'] ?? ''} · ${a['created'] ?? ''}', style: const TextStyle(color: C.muted, fontSize: 12)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => push(const ApprovalsScreen()),
          ),
        ),
      );

  /// Jadwal yang aktif. Tiap jalannya memakai token, jadi frekuensinya selalu terlihat.
  Widget jobsCard(List jobs) => Card(
        child: ListTile(
          leading: const Icon(Icons.schedule, color: C.accent),
          title: jobs.isEmpty
              ? const Text('Belum ada jadwal')
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final w in jobs.take(5))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text('${w['prompt'] ?? w['kind']} · ${w['schedule']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)),
                    ),
                  if (jobs.length > 5) Text('dan ${jobs.length - 5} lagi', style: const TextStyle(color: C.muted, fontSize: 12)),
                ]),
          subtitle: jobs.isEmpty ? const Text('Minta di chat, mis. "tiap jam 7 kirim ringkasan".', style: TextStyle(color: C.muted)) : null,
          trailing: const Icon(Icons.chevron_right),
          onTap: () => push(const AutomationsScreen()),
        ),
      );

  Widget body(Map d) {
    bool match(Object? text) => q.isEmpty || '$text'.toLowerCase().contains(q);
    final tasks = [for (final t in d['tasks'] as List) if (match((t as Map)['title'])) t];
    final approvals = [for (final a in d['approvals'] as List) if ((a as Map)['status'] == 'pending' && match(a['tool'])) a];
    final jobs = [for (final w in d['jobs'] as List) if ((w as Map)['enabled'] == true && match(w['prompt'])) w];
    final waiting = tasks.where((t) => taskGroup(t) == 0).toList();
    final running = tasks.where((t) => taskGroup(t) == 1).toList();
    final done = tasks.where((t) => taskGroup(t) == 2).toList();
    const none = TextStyle(color: C.muted);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
      SectionTitle('Menunggu kamu', trailing: Text('${waiting.length + approvals.length}', style: none)),
      if (waiting.isEmpty && approvals.isEmpty) const Text('Tidak ada yang menunggu.', style: none),
      for (final a in approvals) approvalRow(a),
      for (final t in waiting) taskRow(t),
      SectionTitle('Dikerjakan', trailing: Text('${running.length}', style: none)),
      if (running.isEmpty) const Text('Tidak ada yang sedang dikerjakan.', style: none),
      for (final t in running) taskRow(t),
      const SectionTitle('Terjadwal'),
      jobsCard(jobs),
      SectionTitle('Selesai',
          trailing: done.isEmpty
              ? null
              : IconButton(tooltip: 'Hapus tugas yang sudah selesai', onPressed: clearDone, icon: const Icon(Icons.delete_sweep_outlined, color: C.muted))),
      if (done.isEmpty) const Text('Belum ada.', style: none),
      for (final t in allDone ? done : done.take(5)) taskRow(t),
      if (done.length > 5)
        TextButton(onPressed: () => setState(() => allDone = !allDone), child: Text(allDone ? 'Ringkas lagi' : 'Tampilkan semua (${done.length})')),
    ]);
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 4),
          child: Row(children: [
            const Expanded(child: Text('Tugas', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700))),
            SizedBox(
              width: 170,
              child: TextField(
                onChanged: (v) => setState(() => q = v.toLowerCase()),
                decoration: const InputDecoration(isDense: true, hintText: 'Cari', prefixIcon: Icon(Icons.search, size: 20)),
              ),
            ),
            if (widget.onSettings != null)
              IconButton(tooltip: 'Setelan', onPressed: widget.onSettings, icon: const Icon(Icons.tune, color: C.muted)),
          ]),
        ),
        Expanded(child: Loader<Map>(key: key, load: load, builder: (context, d, _) => body(d))),
      ]);
}

class TaskDetail extends StatelessWidget {
  final int id;
  const TaskDetail(this.id, {super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Tugas #$id')),
        body: Loader<Map>(
          load: () async => await Api.instance.get('/tasks/$id') as Map,
          builder: (context, t, reload) {
            final open = ['pending', 'planning', 'running', 'approval_required', 'review'].contains(t['status']);
            final conv = t['conversation_id'] as int?;
            final u = t['usage'] as Map? ?? {};
            return ListView(padding: const EdgeInsets.all(16), children: [
              Text(t['title'] ?? '-', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Row(children: [StatusPill(t['status'] as String?), const SizedBox(width: 8), Text('oleh ${t['owner']}', style: const TextStyle(color: C.muted))]),
              if (t['status'] == 'approval_required') ...[
                const SizedBox(height: 12),
                GradientButton(
                  'Lihat dan jawab izinnya',
                  icon: Icons.shield_outlined,
                  onPressed: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => const ApprovalsScreen()));
                    await reload();
                  },
                ),
              ],
              if (conv != null) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: () async {
                    await Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => Scaffold(appBar: AppBar(title: const Text('Chat')), body: SafeArea(child: ChatScreen(conversationId: conv)))));
                    await reload();
                  },
                  icon: const Icon(Icons.forum_outlined),
                  label: const Text('Buka chat'),
                ),
              ],
              if (['running', 'planning'].contains(t['status'])) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator(minHeight: 4)),
              if ((t['detail'] ?? '').toString().isNotEmpty) ...[const SectionTitle('Detail'), SelectableText(t['detail'].toString())],
              const SectionTitle('Hasil'),
              Card(child: Padding(padding: const EdgeInsets.all(14), child: MarkdownText((t['result'] ?? '').toString().isEmpty ? 'Belum ada hasil.' : t['result'].toString()))),
              const SectionTitle('Pemakaian'),
              Row(children: [
                Expanded(child: StatCard(Icons.call_received, fmtNum(u['tokens_in']), 'Token masuk')),
                const SizedBox(width: 10),
                Expanded(child: StatCard(Icons.call_made, fmtNum(u['tokens_out']), 'Token keluar', color: C.accent2)),
                const SizedBox(width: 10),
                Expanded(child: StatCard(Icons.repeat, fmtNum(u['calls']), 'Panggilan', color: C.muted)),
              ]),
              const SectionTitle('Linimasa'),
              for (final e in (t['events'] as List? ?? []))
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.circle, size: 10, color: C.accent),
                  title: Text(_event(e as Map)),
                  subtitle: Text('${fmtTs(e['ts'])}${(e['actor'] ?? '').toString().isEmpty ? '' : ' · ${e['actor']}'}', style: const TextStyle(color: C.muted, fontSize: 12)),
                ),
              if (open) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: C.bad, minimumSize: const Size.fromHeight(48)),
                  onPressed: () async {
                    if (!await confirmDialog(context, 'Batalkan tugas?', t['title'].toString(), ok: 'Batalkan', danger: true)) return;
                    try {
                      await Api.instance.post('/tasks/$id/cancel', {'reason': 'dari aplikasi'});
                      await reload();
                    } catch (e) {
                      if (context.mounted) toast(context, e.toString());
                    }
                  },
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Batalkan tugas'),
                ),
              ] else ...[
                const SizedBox(height: 16),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: C.bad),
                  onPressed: () async {
                    if (!await confirmDialog(context, 'Hapus tugas ini?', t['title'].toString(), ok: 'Hapus', danger: true)) return;
                    try {
                      await Api.instance.delete('/tasks/$id');
                      if (context.mounted) Navigator.pop(context);
                    } catch (e) {
                      if (context.mounted) toast(context, e.toString());
                    }
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Hapus tugas'),
                ),
              ],
            ]);
          },
        ),
      );

  static String _event(Map e) {
    final d = e['data'] as Map? ?? {};
    return switch (e['kind']) {
      'task.created' => 'Dibuat',
      'task.status' => '${statusLabel[d['from']] ?? d['from']} → ${statusLabel[d['to']] ?? d['to']}',
      'task.note' => d['note']?.toString() ?? 'Catatan',
      _ => e['kind'].toString(),
    };
  }
}
