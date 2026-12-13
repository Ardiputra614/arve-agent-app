import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../ui.dart';
import 'more.dart' show ReportScreen;

/// Server sebelum versi 2.1.0 belum punya rute /connections.
bool serverTooOld(Object e) => e is ApiError && e.code == 404 && e.message == 'rute tidak ada';

const tooOldText = 'Server ARVE Agent masih versi lama dan belum mendukung Koneksi. Jalankan "sudo arve update" di server, lalu coba lagi.';

/// Pilihan bawaan, dipakai bila server tidak mengirim daftar pilihan.
const builtinTemplates = <Map<String, dynamic>>[
  {
    'id': 'github',
    'type': 'mcp',
    'title': 'GitHub',
    'url': 'https://api.githubcopilot.com/mcp/',
    'login': true,
    'token_hint': 'Personal access token GitHub (github_pat_… atau ghp_…)',
    'help': 'Repo, issue dan pull request. Aksi yang mengubah sesuatu tetap minta izin.',
  },
  {
    'id': 'mcp',
    'type': 'mcp',
    'title': 'Server MCP lain',
    'url': '',
    'token_hint': 'Token atau API key (kosongkan bila tidak perlu)',
    'help': 'Alamat Streamable HTTP, misalnya https://contoh.com/mcp.',
  },
  {
    'id': 'arvepos',
    'type': 'report',
    'title': 'ARVEPoS',
    'url': '',
    'token_hint': 'Token baca-saja dari ARVEPoS',
    'help': 'Laporan baca-saja. URL dasar endpoint agent di ARVEPoS, misalnya https://…/api/agent/v1.',
  },
  {
    'id': 'arvemart',
    'type': 'report',
    'title': 'ARVEMART',
    'url': '',
    'token_hint': 'Token baca-saja dari ARVEMART',
    'help': 'Laporan baca-saja. URL dasar endpoint agent di ARVEMART, misalnya https://…/api/agent/v1.',
  },
];

class OldServerNotice extends StatelessWidget {
  const OldServerNotice({super.key});
  @override
  Widget build(BuildContext context) => Card(
        color: C.warn.withValues(alpha: 0.12),
        child: const Padding(
          padding: EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.system_update_alt, color: C.warn),
            SizedBox(width: 12),
            Expanded(child: Text(tooOldText)),
          ]),
        ),
      );
}

/// Koneksi gaya MCP: daftar mulai kosong, pemilik menambah sendiri. Semua koneksi berjalan di server.
class ConnectionsScreen extends StatefulWidget {
  const ConnectionsScreen({super.key});
  @override
  State<ConnectionsScreen> createState() => _ConnectionsScreenState();
}

class _ConnectionsScreenState extends State<ConnectionsScreen> {
  final key = GlobalKey<LoaderState<List>>();
  bool old = false;

  Future<void> add() async {
    final done = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const AddConnectionScreen()));
    if (done == true) key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Koneksi')),
        floatingActionButton: FloatingActionButton.extended(onPressed: add, icon: const Icon(Icons.add), label: const Text('Tambah')),
        body: Loader<List>(
          key: key,
          load: () async {
            try {
              return ((await Api.instance.get('/connections') as Map)['items'] as List?) ?? [];
            } catch (e) {
              if (serverTooOld(e)) {
                if (mounted) setState(() => old = true);
                return [];
              }
              rethrow;
            }
          },
          isEmpty: (l) => l.isEmpty && !old,
          emptyText: 'Belum ada koneksi.\nTekan Tambah untuk menyambungkan GitHub, server MCP lain, atau laporan ARVEPoS/ARVEMART.',
          builder: (context, l, reload) => ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 90), children: [
            if (old) const OldServerNotice(),
            for (final c in l)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    leading: Icon(c['type'] == 'mcp' ? Icons.extension_outlined : Icons.bar_chart, color: C.accent),
                    title: Text(c['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(_subtitle(c as Map), style: const TextStyle(color: C.muted, fontSize: 12)),
                    trailing: _statusPill(c),
                    onTap: () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => ConnectionDetail(c['id'].toString())));
                      reload();
                    },
                  ),
                ),
              ),
          ]),
        ),
      );
}

String _subtitle(Map c) {
  if (c['type'] != 'mcp') return 'Laporan baca-saja';
  final off = (c['tools_off'] ?? 0) as num;
  return 'MCP · ${c['tools']} tool${off > 0 ? ' ($off mati)' : ''}';
}

Widget _statusPill(Map c) => switch (c['status']) {
      'ok' => const Pill('Tersambung', C.ok),
      'off' => const Pill('Mati', C.muted),
      _ => const Pill('Gagal', C.bad),
    };

class AddConnectionScreen extends StatefulWidget {
  const AddConnectionScreen({super.key});
  @override
  State<AddConnectionScreen> createState() => _AddConnectionScreenState();
}

class _AddConnectionScreenState extends State<AddConnectionScreen> {
  Map? tpl;
  final name = TextEditingController(), url = TextEditingController(), token = TextEditingController();
  bool busy = false, loading = true, old = false;
  List<Map> templates = builtinTemplates;

  @override
  void initState() {
    super.initState();
    loadTemplates();
  }

  /// Daftar pilihan dari server; bila gagal atau kosong, pilihan bawaan tetap tampil.
  Future<void> loadTemplates() async {
    try {
      final l = ((await Api.instance.get('/connections/templates') as Map)['items'] as List?)?.whereType<Map>().toList();
      if (l != null && l.isNotEmpty) templates = l;
    } catch (e) {
      old = serverTooOld(e);
    }
    if (mounted) setState(() => loading = false);
  }

  void pick(Map t) {
    setState(() {
      tpl = t;
      url.text = (t['url'] ?? '').toString();
      name.text = t['type'] == 'report' || t['id'] == 'mcp' ? '' : t['id'].toString();
      token.clear();
    });
  }

  Future<void> githubLogin() async {
    setState(() => busy = true);
    try {
      final r = await Api.instance.post('/github/login') as Map;
      if (!mounted) return;
      final info = await showDialog<String>(context: context, barrierDismissible: false, builder: (_) => GithubLoginDialog(r));
      if (info != null && mounted) {
        toast(context, info.split('\n').first);
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) toast(context, serverTooOld(e) ? tooOldText : e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save() async {
    final t = tpl!;
    setState(() => busy = true);
    try {
      final r = await Api.instance.post('/connections', {
        'type': t['type'],
        'name': name.text.trim(),
        'source': t['id'],
        'url': url.text.trim(),
        'token': token.text.trim(),
        if (t['type'] == 'mcp' && t['id'] != 'mcp') 'title': t['title'],
      }) as Map;
      if (!mounted) return;
      toast(context, r['info'].toString().split('\n').first);
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) toast(context, serverTooOld(e) ? tooOldText : e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tpl == null ? 'Tambah koneksi' : tpl!['title'].toString())),
        body: tpl == null
            ? ListView(padding: const EdgeInsets.all(16), children: [
                if (loading) const LinearProgressIndicator(),
                if (old) const OldServerNotice(),
                for (final t in templates)
                  Card(
                    child: ListTile(
                      leading: Icon(t['type'] == 'mcp' ? Icons.extension_outlined : Icons.bar_chart, color: C.accent),
                      title: Text(t['title'].toString()),
                      subtitle: Text((t['help'] ?? '').toString(), style: const TextStyle(color: C.muted, fontSize: 12)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => pick(t),
                    ),
                  ),
              ])
            : ListView(padding: const EdgeInsets.all(16), children: [
                Text((tpl!['help'] ?? '').toString(), style: const TextStyle(color: C.muted)),
                const SizedBox(height: 16),
                if (tpl!['id'] == 'github' && tpl!['login'] == true) ...[
                  GradientButton('Masuk dengan GitHub', icon: Icons.login, onPressed: busy ? null : githubLogin),
                  const SizedBox(height: 16),
                  const Text('Atau tempel personal access token:', style: TextStyle(color: C.muted)),
                  const SizedBox(height: 12),
                ],
                if (tpl!['type'] == 'mcp') ...[
                  TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama', hintText: 'huruf kecil, mis. github')),
                  const SizedBox(height: 12),
                ],
                TextField(controller: url, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'URL')),
                const SizedBox(height: 12),
                TextField(
                  controller: token,
                  obscureText: true,
                  autocorrect: false,
                  decoration: InputDecoration(labelText: 'Token', helperText: (tpl!['token_hint'] ?? '').toString(), helperMaxLines: 2),
                ),
                const SizedBox(height: 8),
                const Text('Token disimpan di server, bukan di HP ini.', style: TextStyle(color: C.muted, fontSize: 12)),
                const SizedBox(height: 20),
                GradientButton(busy ? 'Menyambungkan…' : 'Sambungkan', icon: Icons.link, onPressed: busy ? null : save),
              ]),
      );
}

class ConnectionDetail extends StatefulWidget {
  final String id;
  const ConnectionDetail(this.id, {super.key});
  @override
  State<ConnectionDetail> createState() => _ConnectionDetailState();
}

class _ConnectionDetailState extends State<ConnectionDetail> {
  final key = GlobalKey<LoaderState<Map>>();

  Future<void> act(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
    key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Koneksi'), actions: [
          IconButton(
            tooltip: 'Hapus',
            icon: const Icon(Icons.delete_outline, color: C.bad),
            onPressed: () async {
              if (!await confirmDialog(context, 'Hapus koneksi?', 'Token-nya ikut dihapus dari server.', ok: 'Hapus', danger: true)) return;
              try {
                await Api.instance.delete('/connections/${widget.id}');
                if (context.mounted) Navigator.pop(context);
              } catch (e) {
                if (context.mounted) toast(context, e.toString());
              }
            },
          ),
        ]),
        body: Loader<Map>(
          key: key,
          load: () async => await Api.instance.get('/connections/${widget.id}') as Map,
          builder: (context, c, _) {
            final mcp = c['type'] == 'mcp';
            return ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                Expanded(child: Text(c['title'].toString(), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
                _statusPill(c),
              ]),
              const SizedBox(height: 4),
              Text(c['url'].toString(), style: const TextStyle(color: C.muted, fontSize: 12)),
              if (c['error'] != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(c['error'].toString(), style: const TextStyle(color: C.bad))),
              if (mcp) ...[
                const SizedBox(height: 8),
                Card(
                  child: SwitchListTile(
                    title: const Text('Aktif'),
                    value: c['enabled'] == true,
                    onChanged: (v) => act(() => Api.instance.patch('/connections/${widget.id}', {'enabled': v})),
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => act(() => Api.instance.post('/connections/${widget.id}/test')),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Sambung ulang'),
                  ),
                ),
                const SectionTitle('Tool'),
                const Text('Tool "baca" langsung jalan. Tool "ubah" selalu minta izinmu dulu. Tool yang dimatikan tidak dipakai agent.',
                    style: TextStyle(color: C.muted, fontSize: 12)),
                const SizedBox(height: 8),
                if ((c['tools_list'] as List).isEmpty)
                  const Padding(padding: EdgeInsets.all(12), child: Text('Belum ada tool (koneksi mati atau gagal).', style: TextStyle(color: C.muted))),
                for (final t in c['tools_list'] as List)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(t['name'].toString(), style: const TextStyle(fontSize: 14)),
                    subtitle: Text('${t['readonly'] == true ? 'baca' : 'ubah'} · ${t['description']}', maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: C.muted, fontSize: 12)),
                    value: t['enabled'] == true,
                    onChanged: (v) => act(() => Api.instance.patch('/connections/${widget.id}/tools', {'tool': t['name'], 'enabled': v})),
                  ),
              ] else ...[
                const SectionTitle('Laporan'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final r in (c['reports'] as Map).entries)
                    ActionChip(
                      label: Text(r.value.toString()),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReportScreen(widget.id, r.key, r.value.toString()))),
                    ),
                ]),
              ],
            ]);
          },
        ),
      );
}

/// Login GitHub seperti ARVEDEPLOY: tampilkan kode, buka github.com/login/device, server menunggu token.
class GithubLoginDialog extends StatefulWidget {
  final Map start;
  const GithubLoginDialog(this.start, {super.key});
  @override
  State<GithubLoginDialog> createState() => _GithubLoginDialogState();
}

class _GithubLoginDialogState extends State<GithubLoginDialog> {
  Timer? timer;
  String? error;

  String get code => widget.start['user_code'].toString();
  String get uri => (widget.start['verification_uri'] ?? 'https://github.com/login/device').toString();

  @override
  void initState() {
    super.initState();
    schedule((widget.start['interval'] as num?)?.toInt() ?? 5);
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void schedule(int seconds) => timer = Timer(Duration(seconds: seconds), poll);

  Future<void> poll() async {
    try {
      final r = await Api.instance.post('/github/login/poll', {'login_id': widget.start['login_id']}) as Map;
      if (!mounted) return;
      if (r['status'] == 'authorized') {
        Navigator.pop(context, (r['info'] ?? 'GitHub tersambung.').toString());
        return;
      }
      schedule((r['interval'] as num?)?.toInt() ?? 5);
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.code == 410 || e.code == 404) {
        setState(() => error = e.message);
      } else {
        schedule(5);
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Masuk dengan GitHub'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('1. Salin kode ini.\n2. Buka GitHub, tempel kode, lalu setujui ARVE Agent.'),
          const SizedBox(height: 16),
          Center(child: SelectableText(code, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: 3))),
          const SizedBox(height: 8),
          Center(
            child: TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: code));
                toast(context, 'Kode disalin');
              },
              icon: const Icon(Icons.copy),
              label: const Text('Salin kode'),
            ),
          ),
          const SizedBox(height: 8),
          if (error == null)
            const Row(children: [
              SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              SizedBox(width: 10),
              Expanded(child: Text('Menunggu persetujuan di GitHub…', style: TextStyle(color: C.muted))),
            ])
          else
            Text(error!, style: const TextStyle(color: C.bad)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
          if (error == null)
            FilledButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: code));
                launchUrl(Uri.parse(uri), mode: LaunchMode.externalApplication);
              },
              icon: const Icon(Icons.open_in_new),
              label: const Text('Buka GitHub'),
            ),
        ],
      );
}
