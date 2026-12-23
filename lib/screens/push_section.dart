import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../push.dart';
import '../ui.dart';

/// Bagian "Notifikasi HP" di Settings.
class PushSection extends StatefulWidget {
  const PushSection({super.key});
  @override
  State<PushSection> createState() => _PushSectionState();
}

class _PushSectionState extends State<PushSection> {
  Map? st;
  String? error;
  bool allowed = true, busy = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    await Push.sync();
    final ok = await Push.allowed();
    try {
      final r = await Api.instance.get('/push/config') as Map;
      if (mounted) {
        setState(() {
          st = r;
          allowed = ok;
          error = null;
        });
      }
    } on ApiError catch (e) {
      if (mounted) setState(() => error = e.code == 404 ? 'Server perlu versi 2.19.0 atau lebih baru.' : e.message);
    }
  }

  Future<void> setup() async {
    final done = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const PushSetupScreen()));
    if (done == true) await load();
  }

  Future<void> test() async {
    setState(() => busy = true);
    try {
      final r = await Api.instance.post('/push/test', null, const Duration(seconds: 60)) as Map;
      if (mounted) toast(context, 'Terkirim ke ${r['sent']} HP. Tutup aplikasi lalu coba lagi untuk melihat bannernya.');
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = st;
    if (s == null) {
      return Card(child: ListTile(title: Text(error ?? 'Memuat…', style: const TextStyle(color: C.muted))));
    }
    final on = s['enabled'] == true;
    return Card(
      child: Column(children: [
        ListTile(
          leading: Icon(on ? Icons.notifications_active_outlined : Icons.notifications_off_outlined, color: on ? C.ok : C.muted),
          title: Text(on ? 'Aktif' : 'Belum dipasang'),
          subtitle: Text(on ? '${s['project_id']} · ${s['devices']} HP terdaftar' : 'Butuh dua file dari Firebase.',
              style: const TextStyle(color: C.muted)),
        ),
        if (on && !allowed)
          const ListTile(
            leading: Icon(Icons.warning_amber, color: C.warn),
            title: Text('Notifikasi diblokir di HP ini'),
            subtitle: Text('Buka Pengaturan HP → Aplikasi → ARVE Agent → Notifikasi, lalu nyalakan.'),
          ),
        if (on && Push.lastError != null)
          ListTile(
            leading: const Icon(Icons.error_outline, color: C.bad),
            title: const Text('HP ini belum terdaftar'),
            subtitle: Text(Push.lastError!),
          ),
        ListTile(title: Text(on ? 'Ganti atau matikan' : 'Pasang Firebase'), trailing: const Icon(Icons.chevron_right), onTap: setup),
        if (on)
          ListTile(
            title: const Text('Kirim notifikasi uji'),
            trailing: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send_outlined, size: 20),
            onTap: busy ? null : test,
          ),
      ]),
    );
  }
}

/// Unggah dua file Firebase ke server. Server meminta password (dan kode autentikator) sekali lagi,
/// dan kuncinya tidak pernah bisa dibaca kembali.
class PushSetupScreen extends StatefulWidget {
  const PushSetupScreen({super.key});
  @override
  State<PushSetupScreen> createState() => _PushSetupScreenState();
}

class _PushSetupScreenState extends State<PushSetupScreen> {
  static const _maxJson = 64 * 1024;
  final pw = TextEditingController(), code = TextEditingController();
  String? serviceName, service, appName, app, err;
  bool busy = false, twoFactor = false;

  @override
  void initState() {
    super.initState();
    checkTwoFactor();
  }

  Future<void> checkTwoFactor() async {
    try {
      final r = await Api.instance.get('/auth/security') as Map;
      if (mounted) setState(() => twoFactor = r['two_factor'] == true);
    } catch (_) {} // kolom kode tetap bisa digantikan: password lalu langsung kodenya
  }

  @override
  void dispose() {
    pw.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> pick(bool isService) async {
    try {
      for (final f in await FilePicker.pickFiles()) {
        final n = await f.length() ?? 0;
        if (n > _maxJson) {
          setState(() => err = '${f.name} terlalu besar; bukan file JSON dari Firebase.');
          return;
        }
        final text = utf8.decode(await f.readAsBytes());
        setState(() {
          if (isService) {
            serviceName = f.name;
            service = text;
          } else {
            appName = f.name;
            app = text;
          }
          err = null;
        });
        return;
      }
    } catch (_) {
      setState(() => err = 'File tidak bisa dibaca.');
    }
  }

  Map<String, dynamic> get auth => {'password': pw.text, 'code': code.text.trim()};

  Future<void> run(Future<dynamic> Function() call, String done) async {
    if (pw.text.isEmpty) {
      setState(() => err = 'Isi password panel.');
      return;
    }
    setState(() {
      busy = true;
      err = null;
    });
    try {
      final r = await call() as Map;
      await Push.sync();
      if (!mounted) return;
      final warning = (r['warning'] ?? '').toString();
      toast(context, warning.isEmpty ? done : warning);
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          err = e.toString();
          busy = false;
        });
      }
    }
  }

  Future<void> save() async {
    if (service == null || app == null) {
      setState(() => err = 'Pilih kedua file dulu.');
      return;
    }
    await run(
        () => Api.instance.post('/push/setup', {...auth, 'service_account': service, 'google_services': app}, const Duration(seconds: 60)),
        'Firebase terpasang.');
  }

  Future<void> off() async {
    if (!await confirmDialog(context, 'Matikan notifikasi HP?', 'Kunci Firebase dihapus dari server.', ok: 'Matikan', danger: true)) return;
    await run(() => Api.instance.delete('/push/setup', auth), 'Notifikasi HP dimatikan.');
  }

  @override
  Widget build(BuildContext context) {
    final insecure = Api.insecure(Api.instance.base);
    return Scaffold(
      appBar: AppBar(title: const Text('Pasang Firebase')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Unduh dua file ini dari Firebase console, lalu pilih di sini. Langkah lengkapnya ada di docs/NOTIFIKASI_HP.md di repo server.',
            style: TextStyle(color: C.muted)),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            title: const Text('Kunci service account'),
            subtitle: Text(serviceName ?? 'Project settings → Service accounts → Generate new private key', style: const TextStyle(color: C.muted)),
            trailing: const Icon(Icons.upload_file),
            onTap: busy ? null : () => pick(true),
          ),
        ),
        Card(
          child: ListTile(
            title: const Text('google-services.json'),
            subtitle: Text(appName ?? 'Project settings → General → aplikasi Android', style: const TextStyle(color: C.muted)),
            trailing: const Icon(Icons.upload_file),
            onTap: busy ? null : () => pick(false),
          ),
        ),
        const SizedBox(height: 12),
        TextField(controller: pw, obscureText: true, decoration: const InputDecoration(labelText: 'Password panel (sekali lagi)')),
        if (twoFactor) ...[
          const SizedBox(height: 10),
          TextField(
              controller: code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(labelText: 'Kode autentikator', helperText: 'Kalau baru dipakai login, tunggu kode berikutnya.')),
        ],
        if (insecure)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text('Alamat server tidak memakai HTTPS, jadi kunci tidak boleh dikirim dari sini.', style: TextStyle(color: C.warn)),
          ),
        if (err != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(err!, style: const TextStyle(color: C.bad))),
        const SizedBox(height: 20),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          onPressed: busy || insecure ? null : save,
          child: Text(busy ? 'Mengirim…' : 'Simpan'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          style: OutlinedButton.styleFrom(foregroundColor: C.bad, minimumSize: const Size.fromHeight(50)),
          onPressed: busy ? null : off,
          child: const Text('Matikan notifikasi'),
        ),
      ]),
    );
  }
}
