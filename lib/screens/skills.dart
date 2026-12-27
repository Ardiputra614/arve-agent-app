import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';
import 'connections.dart' show OldServerNotice, serverTooOld;
import 'skill_edit.dart';
import 'skill_search.dart';

const skillsTooOldText = 'Server ARVE Agent masih versi lama dan belum bisa memperbarui skill dari aplikasi. Jalankan "sudo arve update" di server (2.14.0 atau lebih baru), lalu coba lagi.';

/// Skill yang terpasang di server (tombol Perbarui untuk yang punya sumber GitHub), dan kolom cari untuk memasang yang baru.
class SkillsScreen extends StatefulWidget {
  const SkillsScreen({super.key});
  @override
  State<SkillsScreen> createState() => _SkillsScreenState();
}

class _SkillsScreenState extends State<SkillsScreen> {
  final key = GlobalKey<LoaderState<List?>>();
  final updating = <String>{};
  final field = TextEditingController();
  String query = '';

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  /// null = server belum punya rute /skills.
  Future<List?> load() async {
    try {
      return (await Api.instance.get('/skills') as Map)['items'] as List;
    } catch (e) {
      if (serverTooOld(e)) return null;
      rethrow;
    }
  }

  Future<void> update(Map skill) async {
    final name = skill['name'] as String;
    if (!await confirmDialog(context, 'Perbarui skill $name?',
        'Versi terbaru diambil dari:\n${skill['source']}\n\nSuntinganmu pada skill ini akan tertimpa.', ok: 'Perbarui')) {
      return;
    }
    if (!mounted) return;
    setState(() => updating.add(name));
    try {
      final r = await Api.instance.post('/skills/$name/update', null, const Duration(seconds: 90)) as Map;
      if (mounted) toast(context, (r['info'] ?? 'Skill diperbarui').toString());
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
    if (!mounted) return;
    setState(() => updating.remove(name));
    key.currentState?.reload();
  }

  Future<void> open(Map skill) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => SkillEditScreen(skill['name'] as String)));
    if (mounted) key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Skill')),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              controller: field,
              textInputAction: TextInputAction.search,
              onSubmitted: (v) => setState(() => query = v.trim()),
              decoration: InputDecoration(
                hintText: 'Cari skill baru, mis. laporan keuangan',
                helperText: 'Tanpa token AI. Bisa juga diisi owner/repo.',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Kembali ke skill terpasang',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() {
                          field.clear();
                          query = '';
                        }),
                      ),
              ),
            ),
          ),
          Expanded(
            child: query.isNotEmpty
                ? SkillResults(query, key: ValueKey(query))
                : Loader<List?>(
                    key: key,
                    load: load,
                    isEmpty: (l) => l != null && l.isEmpty,
                    emptyText: 'Belum ada skill.',
                    builder: (context, l, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
                      if (l == null) const OldServerNotice(text: skillsTooOldText),
                      for (final s in l ?? const [])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: SkillCard(s as Map, busy: updating.contains(s['name']), onUpdate: () => update(s), onOpen: () => open(s)),
                        ),
                    ]),
                  ),
          ),
        ]),
      );
}

class SkillCard extends StatelessWidget {
  final Map skill;
  final bool busy;
  final VoidCallback onUpdate;
  final VoidCallback? onOpen;
  const SkillCard(this.skill, {super.key, required this.busy, required this.onUpdate, this.onOpen});

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(skill['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text((skill['description'] ?? '').toString(), maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted)),
            const SizedBox(height: 8),
            if (skill['updatable'] == true)
              Align(
                alignment: Alignment.centerRight,
                child: busy
                    ? const Padding(padding: EdgeInsets.all(10), child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)))
                    : OutlinedButton.icon(onPressed: onUpdate, icon: const Icon(Icons.refresh, size: 18), label: const Text('Perbarui')),
              )
            else
              const Text('Tanpa sumber GitHub. Skill bawaan server ikut diperbarui bersama server.', style: TextStyle(color: C.muted, fontSize: 12)),
            if (onOpen != null)
              const Padding(padding: EdgeInsets.only(top: 4), child: Text('Ketuk untuk lihat dan edit isinya', style: TextStyle(color: C.muted, fontSize: 12))),
          ]),
        ),
        ),
      );
}
