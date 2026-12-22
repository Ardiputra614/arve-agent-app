import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../files.dart' show fmtSize;
import '../ui.dart';
import 'connections.dart' show OldServerNotice, serverTooOld;

const searchTooOldText = 'Server ARVE Agent masih versi lama dan belum punya pencari skill. Jalankan "sudo arve update" di server (2.15.0 atau lebih baru), lalu coba lagi.';

/// Hasil pencarian skill. Server yang mencari dengan kode biasa, jadi tidak memakai token AI.
class SkillResults extends StatefulWidget {
  final String query;
  const SkillResults(this.query, {super.key});
  @override
  State<SkillResults> createState() => _SkillResultsState();
}

class _SkillResultsState extends State<SkillResults> {
  final key = GlobalKey<LoaderState<Map?>>();

  /// null = server belum punya rute pencarian.
  Future<Map?> load() async {
    try {
      final r = await Api.instance.get('/skills/search', {'q': widget.query}) as Map;
      if (building(r)) {
        // katalog pertama masih diunduh server: cari ulang sebentar lagi supaya hasilnya lengkap
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) key.currentState?.reload();
        });
      }
      return r;
    } catch (e) {
      if (serverTooOld(e)) return null;
      rethrow;
    }
  }

  static bool building(Map r) => (r['catalog'] as Map?)?['building'] == true;

  Future<void> open(Map s) async {
    final done = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => SkillPreviewScreen(s['source'].toString(), s['name'].toString())));
    if (done == true && mounted) key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) => Loader<Map?>(
        key: key,
        load: load,
        isEmpty: (r) => r != null && !building(r) && (r['items'] as List).isEmpty,
        emptyText: 'Tidak ada skill yang cocok. Coba kata lain.',
        builder: (context, r, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
          if (r == null) const OldServerNotice(text: searchTooOldText),
          if (r != null && building(r))
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Text('Katalog skill sedang diunduh server, hasilnya masih bisa bertambah.', style: TextStyle(color: C.muted)),
            ),
          for (final s in (r?['items'] as List?) ?? const [])
            Padding(padding: const EdgeInsets.only(bottom: 10), child: SkillResultCard(s as Map, onOpen: () => open(s))),
        ]),
      );
}

class SkillResultCard extends StatelessWidget {
  final Map skill;
  final VoidCallback onOpen;
  const SkillResultCard(this.skill, {super.key, required this.onOpen});

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(skill['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text((skill['description'] ?? '').toString(), maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted)),
            const SizedBox(height: 6),
            Text('Sumber: ${skill['source']}', style: const TextStyle(color: C.muted, fontSize: 12)),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: skill['installed'] == true
                  ? const Text('Sudah terpasang', style: TextStyle(color: C.ok))
                  : OutlinedButton(onPressed: onOpen, child: const Text('Lihat & pasang')),
            ),
          ]),
        ),
      );
}

/// Isi skill sebelum dipasang. Tombol Pasang mengirim sidik jari isi yang tampil, jadi server menolak bila isinya sudah berubah.
class SkillPreviewScreen extends StatefulWidget {
  final String source;
  final String name;
  const SkillPreviewScreen(this.source, this.name, {super.key});
  @override
  State<SkillPreviewScreen> createState() => _SkillPreviewScreenState();
}

class _SkillPreviewScreenState extends State<SkillPreviewScreen> {
  final key = GlobalKey<LoaderState<Map>>();
  Map? skill;
  bool busy = false;

  Future<Map> load() async {
    final r = await Api.instance.get('/skills/preview', {'source': widget.source}) as Map;
    if (mounted) setState(() => skill = r);
    return r;
  }

  Future<void> install() async {
    setState(() => busy = true);
    try {
      final r = await Api.instance.post('/skills/install', {'source': widget.source, 'digest': skill!['digest']}, const Duration(seconds: 90)) as Map;
      if (!mounted) return;
      toast(context, (r['info'] ?? 'Skill terpasang').toString());
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => busy = false);
      toast(context, e.toString());
      if (e is ApiError && e.code == 409) key.currentState?.reload(); // isinya berubah atau namanya sudah ada
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.name)),
        body: Loader<Map>(key: key, load: load, builder: (context, s, _) => SkillPreview(s)),
        bottomNavigationBar: skill == null
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                    onPressed: busy || skill!['installed'] == true ? null : install,
                    child: Text(skill!['installed'] == true ? 'Skill bernama ini sudah terpasang' : (busy ? 'Memasang…' : 'Pasang skill ini')),
                  ),
                ),
              ),
      );
}

class SkillPreview extends StatelessWidget {
  final Map skill;
  const SkillPreview(this.skill, {super.key});

  @override
  Widget build(BuildContext context) {
    final files = (skill['files'] as List?) ?? const [];
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text((skill['description'] ?? '').toString(), style: const TextStyle(color: C.muted)),
      const SizedBox(height: 12),
      Text('Sumber: ${skill['source']}', style: const TextStyle(fontSize: 13)),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => launchUrl(Uri.parse((skill['web_url'] ?? skill['source']).toString()), mode: LaunchMode.externalApplication),
          icon: const Icon(Icons.open_in_new, size: 18),
          label: const Text('Buka di GitHub'),
        ),
      ),
      for (final w in ['Skill ini buatan orang lain dan akan diikuti agent. Baca isinya dulu.', ...(skill['warnings'] as List?) ?? const []])
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.warning_amber_rounded, color: C.warn, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(w.toString())),
          ]),
        ),
      SectionTitle('File (${files.length})'),
      for (final f in files)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text('${f['path']} · ${fmtSize(f['size'])}${f['script'] == true ? ' · skrip' : ''}', style: TextStyle(fontSize: 13, color: f['script'] == true ? C.warn : C.muted)),
        ),
      const SectionTitle('Isi SKILL.md'),
      // teks mentah, bukan markdown: komentar dan tautan tersembunyi ikut terlihat
      SelectableText((skill['text'] ?? '').toString(), style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5, height: 1.45)),
    ]);
  }
}
