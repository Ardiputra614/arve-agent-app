import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';
import 'connections.dart' show OldServerNotice, serverTooOld;

const routerTooOldText = 'Server ARVE Agent masih versi lama dan belum punya Router. Jalankan "sudo arve update" di server, lalu coba lagi.';

/// Keterangan singkat satu penyedia: login, jumlah key, atau cara mengisinya.
String providerState(Map p) {
  if (p['login'] == true) return 'login aktif';
  final keys = (p['keys'] ?? 0) as int;
  if (keys > 0) return '$keys key';
  if (p['ready'] == true) return 'siap';
  final command = (p['login_command'] ?? '').toString();
  return command.isEmpty ? 'belum diisi' : 'belum diisi · login di server: $command';
}

/// Penyedia AI dan combo model: sama dengan halaman Router di dashboard. API key hanya dikirim ke server,
/// tidak pernah dibaca kembali.
class RouterScreen extends StatefulWidget {
  const RouterScreen({super.key});
  @override
  State<RouterScreen> createState() => _RouterScreenState();
}

class _RouterScreenState extends State<RouterScreen> {
  final key = GlobalKey<LoaderState<Map?>>();

  /// null = server belum punya rute /router.
  Future<Map?> load() async {
    try {
      return await Api.instance.get('/router') as Map;
    } catch (e) {
      if (serverTooOld(e)) return null;
      rethrow;
    }
  }

  Future<void> act(Map<String, dynamic> body) async {
    try {
      final r = await Api.instance.post('/router/combo', body) as Map;
      if (mounted) toast(context, (r['info'] ?? 'Tersimpan').toString().split('\n').first);
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
    key.currentState?.reload();
  }

  Future<void> edit(List providers, [String name = '', List members = const []]) async {
    final saved = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => ComboEditScreen(name: name, members: members.cast<String>(), providers: providers)));
    if (saved == true) key.currentState?.reload();
  }

  Future<void> addKey(Map p) async {
    final value = TextEditingController();
    var number = ((p['keys'] ?? 0) as int) + 1;
    if (number > 5) number = 5;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          backgroundColor: C.elevated,
          title: Text('API key ${p['name']}'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButton<int>(
              value: number,
              isExpanded: true,
              items: [
                for (var i = 1; i <= 5; i++) DropdownMenuItem(value: i, child: Text(i == 1 ? 'Key utama' : 'Key cadangan $i')),
              ],
              onChanged: (v) => set(() => number = v!),
            ),
            TextField(controller: value, obscureText: true, autocorrect: false, enableSuggestions: false, decoration: const InputDecoration(hintText: 'Tempel API key')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    if (ok != true || value.text.trim().isEmpty) return;
    try {
      final env = number == 1 ? '${p['env']}' : '${p['env']}_$number';
      final r = await Api.instance.post('/router/key', {'key': env, 'value': value.text.trim()}) as Map;
      if (mounted) toast(context, (r['info'] ?? 'Tersimpan').toString());
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
    key.currentState?.reload();
  }

  Widget combo(List providers, String name, List members, bool active) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Card(
          child: ListTile(
            title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('${active ? 'dipakai · ' : ''}${members.join(' → ')}', style: const TextStyle(color: C.muted)),
            onTap: () => edit(providers, name, members),
            trailing: PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'delete' && !await confirmDialog(context, 'Hapus combo $name?', members.join(' → '), ok: 'Hapus', danger: true)) return;
                await act({'action': v, 'name': name});
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'use', child: Text('Pakai combo ini')),
                PopupMenuItem(value: 'delete', child: Text('Hapus')),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Router model')),
        body: Loader<Map?>(
          key: key,
          load: load,
          builder: (context, r, _) {
            if (r == null) return ListView(padding: const EdgeInsets.all(16), children: const [OldServerNotice(text: routerTooOldText)]);
            final providers = r['providers'] as List;
            final combos = r['combos'] as Map;
            final names = combos.keys.cast<String>().toList()..sort();
            return ListView(padding: const EdgeInsets.all(16), children: [
              Text((r['router'] as Map)['running'] == true ? 'Router aktif.' : 'Router belum menyala; combo tetap jalan dengan cara bawaan.',
                  style: const TextStyle(color: C.muted)),
              const SectionTitle('Combo'),
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: Text('Model dicoba dari atas. Kena limit, galat, atau terlalu lambat: pindah ke bawahnya.', style: TextStyle(color: C.muted)),
              ),
              for (final n in names) combo(providers, n, combos[n] as List, r['active'] == n),
              OutlinedButton.icon(onPressed: () => edit(providers), icon: const Icon(Icons.add), label: const Text('Buat combo')),
              const SectionTitle('Penyedia'),
              Card(
                child: Column(children: [
                  for (final p in providers.cast<Map>())
                    ListTile(
                      dense: true,
                      leading: Icon(p['ready'] == true ? Icons.check_circle : Icons.circle_outlined, color: p['ready'] == true ? C.ok : C.muted),
                      title: Text(p['name'].toString()),
                      subtitle: Text(providerState(p), style: const TextStyle(color: C.muted)),
                      trailing: p['web_key'] == true ? const Icon(Icons.key_outlined, size: 20) : null,
                      onTap: p['web_key'] == true ? () => addKey(p) : null,
                    ),
                ]),
              ),
            ]);
          },
        ),
      );
}

/// Nama combo, urutan model, dan tombol Tes per model.
class ComboEditScreen extends StatefulWidget {
  final String name;
  final List<String> members;
  final List providers;
  const ComboEditScreen({super.key, this.name = '', this.members = const [], this.providers = const []});
  @override
  State<ComboEditScreen> createState() => _ComboEditScreenState();
}

class _ComboEditScreenState extends State<ComboEditScreen> {
  late final name = TextEditingController(text: widget.name);
  late final members = [...widget.members];
  final results = <String, String>{};
  bool saving = false;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> add() async {
    final picked = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => ModelPickScreen(widget.providers)));
    if (picked == null || !mounted || members.contains(picked)) return;
    setState(() => members.add(picked));
  }

  Future<void> test(String model) async {
    setState(() => results[model] = 'menguji…');
    String out;
    try {
      final r = await Api.instance.post('/router/test', {'model': model}, const Duration(seconds: 70)) as Map;
      out = '${r['ok'] == true ? '✅' : '❌'} ${r['info']}';
    } catch (e) {
      out = '❌ $e';
    }
    if (mounted) setState(() => results[model] = out);
  }

  Future<void> save() async {
    final n = name.text.trim().toLowerCase();
    if (n.isEmpty || members.isEmpty) {
      toast(context, 'Isi nama dan pilih minimal satu model.');
      return;
    }
    setState(() => saving = true);
    try {
      await Api.instance.post('/router/combo', {'action': 'save', 'name': n, 'members': members});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => saving = false);
        toast(context, e.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.name.isEmpty ? 'Combo baru' : 'Ubah combo')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(controller: name, enabled: widget.name.isEmpty, decoration: const InputDecoration(labelText: 'Nama combo, mis. kerja')),
          const SectionTitle('Urutan model'),
          for (var i = 0; i < members.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: ListTile(
                  title: Text('${i + 1}. ${members[i]}'),
                  subtitle: results[members[i]] == null ? null : Text(results[members[i]]!, style: const TextStyle(color: C.muted)),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(tooltip: 'Tes', icon: const Icon(Icons.play_arrow_outlined), onPressed: () => test(members[i])),
                    IconButton(
                        tooltip: 'Naikkan',
                        icon: const Icon(Icons.arrow_upward),
                        onPressed: i == 0 ? null : () => setState(() => members.insert(i - 1, members.removeAt(i)))),
                    IconButton(tooltip: 'Lepas', icon: const Icon(Icons.close), onPressed: () => setState(() => members.removeAt(i))),
                  ]),
                ),
              ),
            ),
          OutlinedButton.icon(onPressed: add, icon: const Icon(Icons.add), label: const Text('Tambah model')),
          const SizedBox(height: 10),
          FilledButton(onPressed: saving ? null : save, child: const Text('Simpan combo')),
        ]),
      );
}

/// Pilih penyedia lalu modelnya (dari daftar penyedia, atau diketik sendiri).
class ModelPickScreen extends StatefulWidget {
  final List providers;
  const ModelPickScreen(this.providers, {super.key});
  @override
  State<ModelPickScreen> createState() => _ModelPickScreenState();
}

class _ModelPickScreenState extends State<ModelPickScreen> {
  late String provider;
  List<String> models = [];
  String query = '';
  String? error;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    final ready = widget.providers.cast<Map>().where((p) => p['ready'] == true);
    provider = (ready.isEmpty ? widget.providers.first as Map : ready.first)['name'].toString();
    load();
  }

  Future<void> load() async {
    final wanted = provider;
    setState(() {
      busy = true;
      models = [];
      error = null;
    });
    var list = <String>[];
    String? problem;
    try {
      final r = await Api.instance.get('/router/models', {'provider': wanted}) as Map;
      list = (r['models'] as List).cast<String>();
      problem = r['error']?.toString();
    } catch (e) {
      problem = e.toString();
    }
    if (!mounted || wanted != provider) return;
    setState(() {
      models = list;
      error = problem;
      busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final found = models.where((m) => m.toLowerCase().contains(query.toLowerCase())).take(100).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Tambah model')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        DropdownButton<String>(
          value: provider,
          isExpanded: true,
          items: [
            for (final p in widget.providers.cast<Map>())
              DropdownMenuItem(value: p['name'].toString(), child: Text('${p['name']}${p['ready'] == true ? '' : ' (belum siap)'}')),
          ],
          onChanged: (v) {
            provider = v!;
            load();
          },
        ),
        TextField(onChanged: (v) => setState(() => query = v.trim()), decoration: const InputDecoration(hintText: 'Cari atau ketik nama model', prefixIcon: Icon(Icons.search))),
        if (busy) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
        if (error != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(error!, style: const TextStyle(color: C.warn))),
        ListTile(title: const Text('Model bawaan penyedia'), onTap: () => Navigator.pop(context, provider)),
        if (query.isNotEmpty && !found.contains(query)) ListTile(title: Text('Pakai "$query"'), onTap: () => Navigator.pop(context, '$provider:$query')),
        for (final m in found) ListTile(dense: true, title: Text(m), onTap: () => Navigator.pop(context, '$provider:$m')),
      ]),
    );
  }
}
