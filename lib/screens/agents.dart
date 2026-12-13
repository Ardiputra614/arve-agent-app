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
                    subtitle: Text('model ${(a['model'] ?? '').toString().isEmpty ? 'utama' : a['model']}', style: const TextStyle(color: C.muted)),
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
  bool loaded = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Divisi ${widget.id}'), actions: [
          IconButton(
            tooltip: 'Simpan',
            icon: const Icon(Icons.save_outlined),
            onPressed: () async {
              try {
                await Api.instance.patch('/agents/${Uri.encodeComponent(widget.id)}', {'text': text.text});
                if (context.mounted) toast(context, 'Tersimpan');
              } catch (e) {
                if (context.mounted) toast(context, e.toString());
              }
            },
          ),
        ]),
        body: Loader<Map>(
          load: () async => await Api.instance.get('/agents/${Uri.encodeComponent(widget.id)}') as Map,
          builder: (context, a, _) {
            if (!loaded) {
              text.text = (a['text'] ?? '').toString();
              loaded = true;
            }
            return ListView(padding: const EdgeInsets.all(16), children: [
              Text(a['title'] ?? widget.id, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                Pill('model ${(a['model'] ?? '').toString().isEmpty ? 'utama' : a['model']}', C.accent),
                for (final t in (a['tools'] as List? ?? [])) Pill(t.toString(), C.muted),
              ]),
              const SectionTitle('Peran dan batas izin'),
              TextField(controller: text, maxLines: null, minLines: 14, style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
            ]);
          },
        ),
      );
}
