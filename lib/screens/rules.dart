import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';

/// Aturan izin tetap: "jangan pernah", "tanya dulu", "tidak usah tanya" per jenis tindakan, plus daftar batas keras.
class RulesScreen extends StatefulWidget {
  const RulesScreen({super.key});
  @override
  State<RulesScreen> createState() => _RulesScreenState();
}

const ruleLabels = {'never': 'Jangan pernah', 'ask': 'Tanya dulu', 'allow': 'Tidak usah tanya'};

class _RulesScreenState extends State<RulesScreen> {
  final key = GlobalKey<LoaderState<Map>>();

  Future<void> add() async {
    final pattern = TextEditingController();
    final note = TextEditingController();
    var action = 'ask';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          backgroundColor: C.elevated,
          title: const Text('Aturan baru'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (final e in ruleLabels.entries)
                  ChoiceChip(label: Text(e.value), selected: action == e.key, onSelected: (_) => set(() => action = e.key)),
              ]),
              TextField(
                controller: pattern,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Tindakan', hintText: 'github:create_branch'),
              ),
              const SizedBox(height: 6),
              const Text('Contoh: github:create_branch, github:*, shell:npm test, write_file',
                  style: TextStyle(color: C.muted, fontSize: 12)),
              TextField(controller: note, decoration: const InputDecoration(labelText: 'Catatan (opsional)')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    if (ok != true || pattern.text.trim().isEmpty) return;
    try {
      final r = await Api.instance.post('/rules', {'action': action, 'pattern': pattern.text.trim(), 'note': note.text.trim()}) as Map;
      if (mounted) toast(context, (r['warning'] ?? 'Aturan disimpan').toString());
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
    key.currentState?.reload();
  }

  Future<void> freeOff() async {
    try {
      await Api.instance.delete('/rules/free-mode');
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
    key.currentState?.reload();
  }

  Future<void> change(Map r, String action) async {
    try {
      await Api.instance.patch('/rules/${r['id']}', {'action': action});
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
    key.currentState?.reload();
  }

  Future<void> remove(Map r) async {
    if (!await confirmDialog(context, 'Hapus aturan?', '${ruleLabels[r['action']]}: ${r['pattern']}', ok: 'Hapus', danger: true)) return;
    try {
      await Api.instance.delete('/rules/${r['id']}');
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
    key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Aturan izin')),
        floatingActionButton: FloatingActionButton.extended(onPressed: add, icon: const Icon(Icons.add), label: const Text('Aturan')),
        body: Loader<Map>(
          key: key,
          load: () async => await Api.instance.get('/rules') as Map,
          builder: (context, d, _) {
            final items = d['items'] as List? ?? [];
            final hard = d['hard_limits'] as List? ?? [];
            final free = d['free_mode'] as Map? ?? {};
            return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 96), children: [
              const Text('Bila beberapa aturan cocok, yang paling ketat menang. "Tidak usah tanya" berlaku di chat dan tugas latar belakang, '
                  'tidak untuk jadwal. Kamu juga bisa bilang di chat, misalnya "tidak usah tanya untuk buat branch".',
                  style: TextStyle(color: C.muted)),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: Icon(free['on'] == true ? Icons.bolt : Icons.bolt_outlined, color: free['on'] == true ? C.warn : C.muted),
                  title: const Text('Mode bebas'),
                  subtitle: Text(
                      free['on'] == true
                          ? (free['until'] == null ? 'Aktif sampai dimatikan' : 'Aktif sampai ${fmtTs(free['until'])}')
                          : 'Mati. Ubah dari tombol petir di Chat.',
                      style: const TextStyle(color: C.muted)),
                  trailing: free['on'] == true ? TextButton(onPressed: freeOff, child: const Text('Matikan')) : null,
                ),
              ),
              const SizedBox(height: 8),
              if (items.isEmpty)
                const Card(child: ListTile(title: Text('Belum ada aturan'), subtitle: Text('Agent memakai mode izin biasa.', style: TextStyle(color: C.muted)))),
              for (final r in items)
                Card(
                  child: ListTile(
                    title: Text(r['pattern'].toString(), style: const TextStyle(fontFamily: 'monospace')),
                    subtitle: Text([ruleLabels[r['action']] ?? r['action'], if ((r['note'] ?? '').toString().isNotEmpty) r['note']].join(' · '),
                        style: TextStyle(color: r['action'] == 'never' ? C.bad : r['action'] == 'allow' ? C.ok : C.warn)),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) => v == 'hapus' ? remove(r as Map) : change(r as Map, v),
                      itemBuilder: (_) => [
                        for (final e in ruleLabels.entries)
                          if (e.key != r['action']) PopupMenuItem(value: e.key, child: Text('Ubah ke: ${e.value}')),
                        const PopupMenuItem(value: 'hapus', child: Text('Hapus')),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              const Row(children: [Icon(Icons.lock_outline, color: C.bad, size: 18), SizedBox(width: 6), Text('Batas keras', style: TextStyle(fontWeight: FontWeight.w600))]),
              const SizedBox(height: 4),
              const Text('Selalu minta izin, apa pun aturan atau mode izinnya, dan tidak bisa dimatikan.', style: TextStyle(color: C.muted, fontSize: 12)),
              for (final h in hard)
                ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(h['category'].toString()), subtitle: Text(h['examples'].toString(), style: const TextStyle(color: C.muted))),
            ]);
          },
        ),
      );
}
