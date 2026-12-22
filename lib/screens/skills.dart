import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';
import 'connections.dart' show OldServerNotice, serverTooOld;

const skillsTooOldText = 'Server ARVE Agent masih versi lama dan belum bisa memperbarui skill dari aplikasi. Jalankan "sudo arve update" di server (2.14.0 atau lebih baru), lalu coba lagi.';

/// Skill yang terpasang di server, dengan tombol Perbarui untuk yang punya sumber GitHub.
class SkillsScreen extends StatefulWidget {
  const SkillsScreen({super.key});
  @override
  State<SkillsScreen> createState() => _SkillsScreenState();
}

class _SkillsScreenState extends State<SkillsScreen> {
  final key = GlobalKey<LoaderState<List?>>();
  final updating = <String>{};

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

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Skill')),
        body: Loader<List?>(
          key: key,
          load: load,
          isEmpty: (l) => l != null && l.isEmpty,
          emptyText: 'Belum ada skill.',
          builder: (context, l, _) => ListView(padding: const EdgeInsets.all(16), children: [
            if (l == null) const OldServerNotice(text: skillsTooOldText),
            for (final s in l ?? const [])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SkillCard(s as Map, busy: updating.contains(s['name']), onUpdate: () => update(s)),
              ),
          ]),
        ),
      );
}

class SkillCard extends StatelessWidget {
  final Map skill;
  final bool busy;
  final VoidCallback onUpdate;
  const SkillCard(this.skill, {super.key, required this.busy, required this.onUpdate});

  @override
  Widget build(BuildContext context) => Card(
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
          ]),
        ),
      );
}
