import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';

const _icons = {
  'ceo': Icons.workspace_premium, 'marketing': Icons.campaign_outlined, 'riset': Icons.search, 'research': Icons.search,
  'keuangan': Icons.insights, 'finance': Icons.insights, 'coding': Icons.code, 'operasional': Icons.settings_suggest_outlined,
  'cs': Icons.support_agent, 'sosmed': Icons.photo_camera_outlined,
};

class AgentsScreen extends StatelessWidget {
  const AgentsScreen({super.key});

  @override
  Widget build(BuildContext context) => Loader<Map>(
        load: () async {
          final a = await Api.instance.get('/agents') as Map;
          final s = await Api.instance.get('/dashboard/summary') as Map;
          return {'items': a['items'], 'busy': s['busy'], 'company': s['company']};
        },
        builder: (context, d, reload) {
          final items = d['items'] as List;
          return ListView(padding: const EdgeInsets.all(16), children: [
            const Text('AI Agents', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: StatCard(Icons.groups, '${items.length}', 'Agent')),
              const SizedBox(width: 10),
              Expanded(child: StatCard(Icons.bolt, d['busy'] == true ? '1' : '0', 'Sedang bekerja', color: C.ok)),
              const SizedBox(width: 10),
              Expanded(child: StatCard(Icons.business, d['company'] == true ? 'Aktif' : 'Mati', 'Mode perusahaan', color: C.accent2)),
            ]),
            const SizedBox(height: 14),
            if (items.isEmpty)
              const StateView(icon: Icons.groups_outlined, title: 'Belum ada divisi', detail: 'Aktifkan mode perusahaan (ARVE_COMPANY=1) di server agar CEO dan divisi muncul di sini.'),
            for (final a in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    leading: CircleAvatar(backgroundColor: C.elevated, child: Icon(_icons[a['id']] ?? Icons.smart_toy_outlined, color: C.accent)),
                    title: Text(a['title'] ?? a['id'], style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('model ${(a['model'] ?? '').toString().isEmpty ? 'utama' : a['model']} · ${(a['tools'] as List? ?? []).length} alat',
                        style: const TextStyle(color: C.muted)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AgentDetail(a['id'].toString()))),
                  ),
                ),
              ),
          ]);
        },
      );
}

class AgentDetail extends StatefulWidget {
  final String id;
  const AgentDetail(this.id, {super.key});
  @override
  State<AgentDetail> createState() => _AgentDetailState();
}

class _AgentDetailState extends State<AgentDetail> {
  final text = TextEditingController();
  final loader = GlobalKey<LoaderState<Map>>();
  bool loaded = false;
  Set<String>? picked;
  bool saving = false;

  String get _path => '/agents/${Uri.encodeComponent(widget.id)}';

  Future<void> _save(Map<String, dynamic> body, String done) async {
    setState(() => saving = true);
    try {
      await Api.instance.patch(_path, body);
      loaded = false;
      picked = null;
      await loader.currentState?.reload();
      if (mounted) toast(context, done);
    } catch (e) {
      if (mounted) toast(context, e.toString());
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Divisi ${widget.id}'), actions: [
          IconButton(
            tooltip: 'Simpan',
            icon: const Icon(Icons.save_outlined),
            onPressed: saving ? null : () => _save({'text': text.text}, 'Tersimpan'),
          ),
        ]),
        body: Loader<Map>(
          key: loader,
          load: () async => await Api.instance.get(_path) as Map,
          builder: (context, a, _) {
            if (!loaded) {
              text.text = (a['text'] ?? '').toString();
              loaded = true;
            }
            final groups = (a['tool_groups'] as List?) ?? [];
            picked ??= {for (final g in groups) if (g['enabled'] == true) g['id'].toString()};
            final sel = picked!;
            return ListView(padding: const EdgeInsets.all(16), children: [
              Text(a['title'] ?? widget.id, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                Pill('model ${(a['model'] ?? '').toString().isEmpty ? 'utama' : a['model']}', C.accent),
              ]),
              const SectionTitle('Alat divisi'),
              if (groups.isEmpty)
                const Text('Server belum mendukung pengaturan alat. Perbarui server dengan sudo arve update.',
                    style: TextStyle(color: C.muted, fontSize: 12))
              else ...[
                const Text('Centang alat yang boleh dipakai divisi ini. Aksi berisiko tetap minta izinmu.',
                    style: TextStyle(color: C.muted, fontSize: 12)),
                const SizedBox(height: 4),
                for (final g in groups)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(g['label'].toString(), style: const TextStyle(fontSize: 14)),
                    subtitle: Text(
                        g['locked'] == true ? '${g['description']} Tidak tersedia untuk divisi ini.' : g['description'].toString(),
                        style: const TextStyle(color: C.muted, fontSize: 12)),
                    value: sel.contains(g['id'].toString()),
                    onChanged: g['locked'] == true || saving
                        ? null
                        : (v) => setState(() {
                            if (v == true) {
                              sel.add(g['id'].toString());
                            } else {
                              sel.remove(g['id'].toString());
                            }
                          }),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: saving || sel.isEmpty ? null : () => _save({'tools': [for (final g in groups) if (sel.contains(g['id'].toString())) g['id']]}, 'Alat disimpan'),
                    icon: const Icon(Icons.check),
                    label: const Text('Simpan alat'),
                  ),
                ),
              ],
              const SectionTitle('Peran dan batas izin'),
              TextField(controller: text, maxLines: null, minLines: 14, style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
            ]);
          },
        ),
      );
}
