import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../files.dart';
import '../ui.dart';
import 'agents.dart';
import 'connections.dart';
import 'home.dart';
import 'push_section.dart';
import 'router.dart';
import 'rules.dart';
import 'skills.dart';

/// Hentikan semua kerja agent (darurat) atau lanjutkan lagi. Kembali true bila status berubah.
Future<bool> toggleEmergency(BuildContext context, bool active) async {
  if (!active) {
    final ok = await confirmDialog(context, 'Hentikan semua?', 'Hentikan semua kerja agent sekarang? Tugas terjadwal, chat, dan persetujuan ikut berhenti sampai dilanjutkan.',
        ok: 'Hentikan', danger: true);
    if (!ok) return false;
  }
  try {
    await Api.instance.post('/emergency', {'active': !active, 'reason': active ? '' : 'dari aplikasi'});
    if (context.mounted) toast(context, active ? 'Agent dilanjutkan.' : 'Semua kerja agent dihentikan.');
    return true;
  } catch (e) {
    if (context.mounted) toast(context, e.toString());
    return false;
  }
}

typedef _Item = (IconData, String, String, WidgetBuilder);

Widget _menu(BuildContext context, List<_Item> items) => Column(children: [
      for (final i in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              leading: Icon(i.$1, color: C.accent),
              title: Text(i.$2, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(i.$3, style: const TextStyle(color: C.muted)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: i.$4)),
            ),
          ),
        ),
    ]);

class _SubMenu extends StatelessWidget {
  final String title;
  final List<_Item> items;
  const _SubMenu(this.title, this.items);
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView(padding: const EdgeInsets.all(16), children: [_menu(context, items)]),
      );
}

/// Semua yang jarang dipakai, di satu tempat (dibuka dari ikon Setelan di Chat dan Tugas).
class SettingsHome extends StatefulWidget {
  final VoidCallback onLogout;
  const SettingsHome({super.key, required this.onLogout});
  @override
  State<SettingsHome> createState() => _SettingsHomeState();
}

class _SettingsHomeState extends State<SettingsHome> {
  bool stopped = false;

  @override
  void initState() {
    super.initState();
    check();
  }

  Future<void> check() async {
    try {
      final s = await Api.instance.get('/dashboard/summary') as Map;
      if (mounted) setState(() => stopped = s['emergency'] != null);
    } catch (_) {} // offline: tombol tetap menghentikan
  }

  @override
  Widget build(BuildContext context) {
    final List<_Item> items = [
      (Icons.hub_outlined, 'Koneksi', 'GitHub, server MCP, laporan bisnis', (_) => const ConnectionsScreen()),
      (Icons.alt_route, 'Router model', 'Penyedia, combo, urutan, dan tes model', (_) => const RouterScreen()),
      (Icons.data_usage, 'Ringkasan dan pemakaian', 'Kondisi agent dan token', (_) => _SubMenu('Ringkasan dan pemakaian', [
            (Icons.dashboard_outlined, 'Ringkasan', 'Kondisi, grafik 14 hari, aktivitas', (_) => const SummaryScreen()),
            (Icons.data_usage, 'Pemakaian', 'Token per model dan batas', (_) => const UsageScreen()),
          ])),
      (Icons.verified_user_outlined, 'Izin', 'Aturan izin dan persetujuan', (_) => const _SubMenu('Izin', [
            (Icons.lock_outline, 'Aturan izin', 'Jangan pernah, tanya dulu, tidak usah tanya', _rules),
            (Icons.verified_user_outlined, 'Persetujuan', 'Yang menunggu dan riwayatnya', _approvals),
          ])),
      (Icons.extension_outlined, 'Skill', 'Cari, pasang, dan perbarui skill agent', (_) => const SkillsScreen()),
      (Icons.folder_outlined, 'File', 'Dokumen yang kamu simpan dari chat', (_) => const DocumentsScreen()),
      (Icons.settings_outlined, 'Server dan akun', 'Model, batas token, perangkat, keluar', (_) => SettingsScreen(onLogout: widget.onLogout)),
      (Icons.receipt_long_outlined, 'Audit', 'Jejak aksi penting', (_) => const AuditScreen()),
      (Icons.groups_outlined, 'Mode perusahaan', 'Divisi dan alatnya', (_) => Scaffold(appBar: AppBar(), body: const SafeArea(child: AgentsScreen()))),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Setelan')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        _menu(context, items),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: stopped ? C.ok : C.bad, side: BorderSide(color: stopped ? C.ok : C.bad), minimumSize: const Size.fromHeight(48)),
          onPressed: () async {
            if (await toggleEmergency(context, stopped)) await check();
          },
          icon: Icon(stopped ? Icons.play_arrow : Icons.stop_circle_outlined),
          label: Text(stopped ? 'Lanjutkan agent' : 'Hentikan semua (darurat)'),
        ),
      ]),
    );
  }
}

Widget _rules(BuildContext _) => const RulesScreen();
Widget _approvals(BuildContext _) => const ApprovalsScreen();

class ApprovalsScreen extends StatefulWidget {
  const ApprovalsScreen({super.key});
  @override
  State<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovalsScreenState extends State<ApprovalsScreen> {
  bool pendingOnly = true;
  final key = GlobalKey<LoaderState<List>>();

  Future<void> decide(Map a, bool ok) async {
    if (!await confirmDialog(context, ok ? 'Setujui #${a['id']}?' : 'Tolak #${a['id']}?', '${a['role']} → ${a['tool']}\n\n${a['why'] ?? ''}',
        ok: ok ? 'Setujui' : 'Tolak', danger: !ok)) {
      return;
    }
    try {
      final r = await Api.instance.post('/approvals/${a['id']}/decision', {'decision': ok ? 'approve' : 'reject'}) as Map;
      if (mounted) toast(context, (r['info'] ?? 'Selesai').toString().split('\n').first);
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
    key.currentState?.reload();
  }

  Future<void> remove(Map a) async {
    if (!await confirmDialog(context, 'Hapus #${a['id']} dari riwayat?', '${a['tool']}', ok: 'Hapus', danger: true)) return;
    try {
      await Api.instance.delete('/approvals/${a['id']}');
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
    key.currentState?.reload();
  }

  Future<void> clear() async {
    if (!await confirmDialog(context, 'Hapus riwayat persetujuan?', 'Yang sudah disetujui, ditolak, atau kedaluwarsa dihapus. Yang masih menunggu tetap ada.',
        ok: 'Hapus semua', danger: true)) {
      return;
    }
    try {
      final r = await Api.instance.delete('/approvals') as Map;
      if (mounted) toast(context, '${r['deleted']} riwayat dihapus.');
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
    key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Approvals'), actions: [
          IconButton(tooltip: 'Hapus riwayat', onPressed: clear, icon: const Icon(Icons.delete_sweep_outlined)),
          FilterChip(label: const Text('Menunggu'), selected: pendingOnly, onSelected: (v) {
            setState(() => pendingOnly = v);
            key.currentState?.reload();
          }),
          const SizedBox(width: 12),
        ]),
        body: Loader<List>(
          key: key,
          load: () async => (await Api.instance.get('/approvals', {'limit': '200', if (pendingOnly) 'status': 'pending'}) as Map)['items'] as List,
          isEmpty: (l) => l.isEmpty,
          emptyText: pendingOnly ? 'Tidak ada yang menunggu izin.' : 'Belum ada persetujuan.',
          builder: (context, l, _) => ListView(padding: const EdgeInsets.all(16), children: [
            for (final a in l)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(
                            child: Text(a['tool'] == 'chat.confirm' ? '#${a['id']} Izin dari chat · tugas #${a['task_id']}' : '#${a['id']} ${a['tool']}',
                                style: const TextStyle(fontWeight: FontWeight.w600))),
                        StatusPill(a['status'] as String?),
                        if (a['status'] != 'pending')
                          IconButton(
                              tooltip: 'Hapus',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => remove(a as Map),
                              icon: const Icon(Icons.delete_outline, color: C.muted, size: 20)),
                      ]),
                      const SizedBox(height: 4),
                      Text('Diminta ${a['role']} · ${a['created'] ?? ''}', style: const TextStyle(color: C.muted, fontSize: 12)),
                      if ((a['why'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(a['why'].toString())),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: C.elevated, borderRadius: BorderRadius.circular(10)),
                        child: Text((a['preview'] ?? jsonEncode(a['args'])).toString(), maxLines: 12, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                      ),
                      if (a['status'] == 'pending') ...[
                        const SizedBox(height: 10),
                        Row(children: [
                          Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: C.bad, minimumSize: const Size(0, 48)), onPressed: () => decide(a as Map, false), child: const Text('Tolak'))),
                          const SizedBox(width: 10),
                          Expanded(child: FilledButton(style: FilledButton.styleFrom(backgroundColor: C.ok, minimumSize: const Size(0, 48)), onPressed: () => decide(a as Map, true), child: const Text('Setujui'))),
                        ]),
                      ] else if ((a['result'] ?? '').toString().isNotEmpty)
                        Padding(padding: const EdgeInsets.only(top: 8), child: Text(a['result'].toString(), maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted))),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      );
}

class AutomationsScreen extends StatefulWidget {
  const AutomationsScreen({super.key});
  @override
  State<AutomationsScreen> createState() => _AutomationsScreenState();
}

class _AutomationsScreenState extends State<AutomationsScreen> {
  final key = GlobalKey<LoaderState<List>>();

  Future<void> create() async {
    final sched = TextEditingController(), prompt = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: C.elevated,
        title: const Text('Workflow baru'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: sched, decoration: const InputDecoration(labelText: 'Jadwal', hintText: 'daily 07:00 · every 30m · 0 9 * * 1-5')),
          const SizedBox(height: 10),
          TextField(controller: prompt, minLines: 2, maxLines: 5, decoration: const InputDecoration(labelText: 'Perintah', hintText: 'Kirim ringkasan penjualan kemarin')),
          const SizedBox(height: 8),
          const Text('Tugas terjadwal berjalan baca-saja. Aksi lain masuk antrean persetujuan.', style: TextStyle(color: C.muted, fontSize: 12)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Buat')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Api.instance.post('/workflows', {'schedule': sched.text, 'prompt': prompt.text});
      key.currentState?.reload();
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Automations')),
        floatingActionButton: FloatingActionButton.extended(onPressed: create, icon: const Icon(Icons.add), label: const Text('Workflow baru')),
        body: Loader<List>(
          key: key,
          load: () async => (await Api.instance.get('/workflows') as Map)['items'] as List,
          isEmpty: (l) => l.isEmpty,
          emptyText: 'Belum ada tugas terjadwal.',
          builder: (context, l, reload) => ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 90), children: [
            for (final w in l)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text((w['prompt'] ?? w['kind']).toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          Text('${w['schedule']} · berikutnya ${fmtTs(w['next_ts'])} · terakhir ${fmtTs(w['last_ts'])}', style: const TextStyle(color: C.muted, fontSize: 12)),
                          Text('model ${(w['model'] ?? '').toString().isEmpty ? 'utama' : w['model']}', style: const TextStyle(color: C.muted, fontSize: 12)),
                        ]),
                      ),
                      IconButton(
                        tooltip: 'Jalankan sekarang',
                        icon: const Icon(Icons.play_circle_outline),
                        onPressed: () async {
                          try {
                            await Api.instance.post('/workflows/${w['id']}/run');
                            if (context.mounted) toast(context, 'Dijalankan');
                          } catch (e) {
                            if (context.mounted) toast(context, e.toString());
                          }
                        },
                      ),
                      Switch(
                        value: w['enabled'] == true,
                        onChanged: (v) async {
                          try {
                            await Api.instance.patch('/workflows/${w['id']}', {'enabled': v});
                          } catch (e) {
                            if (context.mounted) toast(context, e.toString());
                          }
                          reload();
                        },
                      ),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      );
}

class UsageScreen extends StatelessWidget {
  const UsageScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Usage'), actions: [
          IconButton(
              tooltip: 'Hapus riwayat pemakaian',
              onPressed: () => clearHistory(context, '/usage', 'Hapus riwayat pemakaian?',
                  'Semua catatan token dihapus, termasuk hitungan hari ini dan bulan ini untuk batas.', const UsageScreen()),
              icon: const Icon(Icons.delete_sweep_outlined)),
        ]),
        body: Loader<Map>(
          load: () async {
            final s = await Api.instance.get('/usage/summary') as Map;
            final h = await Api.instance.get('/usage/history', {'days': '30'}) as Map;
            return {...s, 'history': h['items']};
          },
          builder: (context, s, _) {
            final lim = s['limits'] as Map, today = s['today'] as Map;
            final dl = (lim['daily_tokens'] ?? 0) as num, ml = (lim['monthly_tokens'] ?? 0) as num;
            Widget bar(String label, num used, num limit) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(label, style: const TextStyle(color: C.muted)),
                      const SizedBox(height: 4),
                      Text('${fmtNum(used)} ${limit > 0 ? '/ ${fmtNum(limit)}' : '(tanpa batas)'}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                      if (limit > 0) ...[
                        const SizedBox(height: 8),
                        LinearProgressIndicator(value: (used / limit).clamp(0, 1).toDouble(), minHeight: 6, color: used >= limit ? C.bad : C.accent),
                      ],
                    ]),
                  ),
                );
            return ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                Expanded(child: StatCard(Icons.call_received, fmtNum(today['in']), 'Masuk hari ini')),
                const SizedBox(width: 10),
                Expanded(child: StatCard(Icons.call_made, fmtNum(today['out']), 'Keluar hari ini', color: C.accent2)),
                const SizedBox(width: 10),
                Expanded(child: StatCard(Icons.cached, fmtNum(today['cached']), 'Dari cache', color: C.ok)),
              ]),
              const SizedBox(height: 10),
              bar('Batas harian', (s['today_total'] ?? 0) as num, dl),
              const SizedBox(height: 10),
              bar('Batas bulanan', (s['month_total'] ?? 0) as num, ml),
              const SectionTitle('30 hari'),
              Card(child: Padding(padding: const EdgeInsets.all(14), child: Bars([for (final d in s['history'] as List) ((d['in'] ?? 0) as num) + ((d['out'] ?? 0) as num)]))),
              const SectionTitle('Per model (bulan ini)'),
              for (final m in (s['by_model'] as List? ?? []))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('${m['model']}'),
                  subtitle: Text('${m['provider']} · ${fmtNum(m['calls'])} panggilan', style: const TextStyle(color: C.muted)),
                  trailing: Text(fmtNum(((m['tokens_in'] ?? 0) as num) + ((m['tokens_out'] ?? 0) as num))),
                ),
              const SizedBox(height: 8),
              const Text('Biaya tidak dihitung di sini karena harga tiap penyedia berbeda. Lihat tagihan di dasbor penyedia AI.', style: TextStyle(color: C.muted, fontSize: 12)),
            ]);
          },
        ),
      );
}

/// Hapus semua riwayat di [path] setelah dikonfirmasi, lalu muat ulang layar.
Future<void> clearHistory(BuildContext context, String path, String title, String body, Widget again) async {
  if (!await confirmDialog(context, title, body, ok: 'Hapus', danger: true)) return;
  try {
    await Api.instance.delete(path);
    if (context.mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => again));
  } catch (e) {
    if (context.mounted) toast(context, e.toString());
  }
}

class ReportScreen extends StatelessWidget {
  final String source, report, title;
  const ReportScreen(this.source, this.report, this.title, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Loader<dynamic>(
          load: () => Api.instance.get('/reports/$source/$report'),
          builder: (context, d, _) => ListView(padding: const EdgeInsets.all(16), children: [
            SelectableText(const JsonEncoder.withIndent('  ').convert(d), style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
          ]),
        ),
      );
}

class AuditScreen extends StatelessWidget {
  const AuditScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Audit logs'), actions: [
          IconButton(
              tooltip: 'Kosongkan log audit',
              onPressed: () => clearHistory(context, '/audit', 'Kosongkan log audit?',
                  'Semua catatan dihapus. Tersisa satu catatan bahwa log dikosongkan dan kapan.', const AuditScreen()),
              icon: const Icon(Icons.delete_sweep_outlined)),
        ]),
        body: Loader<List>(
          load: () async => (await Api.instance.get('/audit', {'limit': '200'}) as Map)['items'] as List,
          isEmpty: (l) => l.isEmpty,
          builder: (context, l, _) => ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: l.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final a = l[i];
              final sec = a['action'].toString().startsWith('security');
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(sec ? Icons.gpp_maybe_outlined : Icons.history, color: sec ? C.bad : C.muted),
                title: Text('${a['action']} ${a['target'] ?? ''}'),
                subtitle: Text('${fmtTs(a['ts'])} · ${a['actor']}', style: const TextStyle(color: C.muted, fontSize: 12)),
              );
            },
          ),
        ),
      );
}

class SettingsScreen extends StatelessWidget {
  final VoidCallback onLogout;
  const SettingsScreen({super.key, required this.onLogout});

  Future<void> edit(BuildContext context, String k, String v, Future<void> Function() reload) async {
    final c = TextEditingController(text: v);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: C.elevated,
        title: Text(k),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Api.instance.patch('/settings', {k: c.text.trim()});
      await reload();
    } catch (e) {
      if (context.mounted) toast(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: Loader<Map>(
          load: () async {
            final s = await Api.instance.get('/settings') as Map;
            final t = await Api.instance.get('/auth/tokens') as Map;
            final y = await Api.instance.get('/system') as Map;
            return {...s, 'tokens': t['items'], 'system': y};
          },
          builder: (context, s, reload) {
            final y = s['system'] as Map;
            final labels = {
              'ARVE_DAILY_TOKENS': 'Batas token harian', 'ARVE_MONTHLY_TOKENS': 'Batas token bulanan',
              'ARVE_APPROVAL': 'Mode izin', 'ARVE_APPROVAL_TTL_HOURS': 'Umur persetujuan (jam)',
              'ARVE_MODEL_ECONOMICAL': 'Model hemat', 'ARVE_MODEL_STRONG': 'Model kuat',
            };
            return ListView(padding: const EdgeInsets.all(16), children: [
              Card(
                child: ListTile(
                  leading: const CircleAvatar(backgroundColor: C.elevated, child: Icon(Icons.person, color: C.accent)),
                  title: const Text('Pemilik', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(Api.instance.base, style: const TextStyle(color: C.muted)),
                ),
              ),
              const SectionTitle('Penyedia AI'),
              Card(
                child: Column(children: [
                  ListTile(title: const Text('Model utama'), trailing: Text('${s['provider']} / ${s['model']}', style: const TextStyle(color: C.muted))),
                  for (final e in (s['routing']['workloads'] as Map).entries)
                    ListTile(dense: true, title: Text(e.key), trailing: Text(e.value.toString(), style: const TextStyle(color: C.muted))),
                ]),
              ),
              const SectionTitle('Batas dan keamanan'),
              Card(
                child: Column(children: [
                  for (final e in (s['editable'] as Map).entries)
                    ListTile(
                      title: Text(labels[e.key] ?? e.key),
                      subtitle: Text(e.value.toString().isEmpty ? '(kosong)' : e.value.toString(), style: const TextStyle(color: C.muted)),
                      trailing: const Icon(Icons.edit_outlined, size: 20),
                      onTap: () => edit(context, e.key, e.value.toString(), reload),
                    ),
                ]),
              ),
              const SectionTitle('Perangkat yang login'),
              Card(
                child: Column(children: [
                  for (final t in s['tokens'] as List)
                    ListTile(
                      leading: const Icon(Icons.phone_android),
                      title: Text(t['label'].toString()),
                      subtitle: Text('dibuat ${fmtTs(t['created_ts'])} · dipakai ${fmtTs(t['last_used_ts'])}', style: const TextStyle(color: C.muted, fontSize: 12)),
                      trailing: IconButton(
                        tooltip: 'Cabut',
                        icon: const Icon(Icons.logout, color: C.bad),
                        onPressed: () async {
                          if (!await confirmDialog(context, 'Cabut akses?', 'Perangkat ini harus login lagi.', ok: 'Cabut', danger: true)) return;
                          try {
                            await Api.instance.delete('/auth/tokens/${t['id']}');
                            await reload();
                          } catch (e) {
                            if (context.mounted) toast(context, e.toString());
                          }
                        },
                      ),
                    ),
                ]),
              ),
              const SectionTitle('Notifikasi HP'),
              const PushSection(),
              const SectionTitle('Server'),
              Card(
                child: Column(children: [
                  ListTile(dense: true, title: const Text('Memori'), trailing: Text('${y['rss_mb']} MB')),
                  ListTile(dense: true, title: const Text('Disk terpakai'), trailing: Text('${y['disk_used_pct']}%')),
                  ListTile(dense: true, title: const Text('Database'), trailing: Text('${y['db_mb']} MB')),
                  ListTile(dense: true, title: const Text('Sandbox shell'), trailing: Text(y['sandbox'] == true ? 'aktif' : 'tidak aktif')),
                  const ListTile(dense: true, title: Text('Backup'), subtitle: Text('Jalankan "arve backup" di server.', style: TextStyle(color: C.muted))),
                ]),
              ),
              const SectionTitle('Tentang'),
              Card(child: ListTile(title: const Text('ARVE Agent'), subtitle: Text('server v${y['version']} · aplikasi 1.0.17', style: const TextStyle(color: C.muted)))),
              const SizedBox(height: 20),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: C.bad, minimumSize: const Size.fromHeight(50)),
                onPressed: () async {
                  await Api.instance.logout();
                  if (context.mounted) Navigator.popUntil(context, (r) => r.isFirst);
                  onLogout();
                },
                icon: const Icon(Icons.logout),
                label: const Text('Keluar'),
              ),
            ]);
          },
        ),
      );
}
