import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../markdown.dart';
import '../ui.dart';
import 'chat.dart';
import 'more.dart';
import 'task_card.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});
  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  static const filters = [('Semua', ''), ('Berjalan', 'running'), ('Butuh izin', 'approval_required'), ('Menunggu kamu', 'review'), ('Menunggu', 'pending'), ('Selesai', 'completed'), ('Gagal', 'failed')];
  String filter = '';
  String q = '';
  final key = GlobalKey<LoaderState<List>>();

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(children: [
            const Expanded(child: Text('Tasks', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700))),
            IconButton(
              tooltip: 'Hapus tugas yang sudah selesai',
              onPressed: () async {
                if (!await confirmDialog(context, 'Hapus riwayat tugas?', 'Tugas yang selesai, gagal, atau dibatalkan dihapus. Yang masih berjalan tetap ada.',
                    ok: 'Hapus', danger: true)) {
                  return;
                }
                try {
                  final r = await Api.instance.delete('/tasks') as Map;
                  if (context.mounted) toast(context, '${r['deleted']} tugas dihapus.');
                } catch (e) {
                  if (context.mounted) toast(context, e.toString());
                }
                key.currentState?.reload();
              },
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
            SizedBox(
              width: 170,
              child: TextField(
                onChanged: (v) => setState(() => q = v.toLowerCase()),
                decoration: const InputDecoration(isDense: true, hintText: 'Cari', prefixIcon: Icon(Icons.search, size: 20)),
              ),
            ),
          ]),
        ),
        SizedBox(
          height: 52,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            for (final f in filters)
              Padding(
                padding: const EdgeInsets.all(4),
                child: ChoiceChip(
                  label: Text(f.$1),
                  selected: filter == f.$2,
                  onSelected: (_) {
                    setState(() => filter = f.$2);
                    key.currentState?.reload();
                  },
                ),
              ),
          ]),
        ),
        Expanded(
          child: Loader<List>(
            key: key,
            load: () async => (await Api.instance.get('/tasks', {'limit': '300', if (filter.isNotEmpty) 'status': filter}) as Map)['items'] as List,
            isEmpty: (l) => l.isEmpty,
            emptyText: 'Belum ada tugas di sini.',
            builder: (context, l, reload) {
              final rows = l.where((t) => q.isEmpty || '${t['title']} ${t['owner']}'.toLowerCase().contains(q)).toList();
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: rows.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final t = rows[i];
                  final running = ['running', 'planning'].contains(t['status']);
                  final background = t['owner'] == 'background';
                  return Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () async {
                        final id = t['id'] as int;
                        await Navigator.push(context, MaterialPageRoute(builder: (_) => background ? TaskThread(id) : TaskDetail(id)));
                        reload();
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
                          Text('${t['owner']} · ${fmtTs(t['updated_ts'])}', style: const TextStyle(color: C.muted, fontSize: 12)),
                          if (running) ...[const SizedBox(height: 10), const LinearProgressIndicator(minHeight: 4)],
                        ]),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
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
