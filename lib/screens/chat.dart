import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../api.dart';
import '../files.dart';
import '../markdown.dart';
import '../ui.dart';

class _Msg {
  final String role; // user, assistant, ev, ask
  String text;
  Map<String, dynamic>? ask;
  String? answered;
  final List<Map> files;
  _Msg(this.role, this.text, {this.ask, List<Map>? files}) : files = files ?? [];
}

/// Lampiran yang dipilih tapi belum dikirim.
class _Pending {
  final String name;
  final Uint8List bytes;
  _Pending(this.name, this.bytes);
  bool get image => RegExp(r'\.(png|jpe?g|webp|gif)$', caseSensitive: false).hasMatch(name);
}

const _maxUpload = 25 * 1024 * 1024;

/// Chat dengan agent atau CEO, streaming lewat SSE (spesifikasi 13.3 Chat).
class ChatScreen extends StatefulWidget {
  /// Bila diisi (mis. dari detail tugas), percakapan ini yang dibuka. Bila kosong, percakapan terakhir dibuka lagi.
  final int? conversationId;
  const ChatScreen({super.key, this.conversationId});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final input = TextEditingController();
  final scroll = ScrollController();
  final msgs = <_Msg>[];
  int? conv;
  String mode = 'agent';

  /// Setiap pesan dikerjakan di latar belakang dengan stream-nya sendiri, jadi chat tidak pernah dikunci:
  /// pesan berikutnya boleh dikirim kapan saja dan beberapa jawaban bisa berjalan bersamaan.
  final subs = <int, StreamSubscription<StreamEvent>>{};
  final working = <int, String>{};
  final stt = SpeechToText();
  bool sttReady = false, listening = false;
  String? sttLocale;
  bool sending = false;

  /// Keterangan selagi pesan dikirim, supaya tombol kirim yang sedang terkunci terlihat sebabnya.
  String? sendNote;
  Timer? slowTimer;
  final pending = <_Pending>[];

  /// Tugas latar belakang percakapan ini. Chat tetap bisa dipakai selama tugas berjalan; hasilnya masuk sebagai pesan baru.
  List<Map> bg = [];
  int lastId = 0;
  Timer? bgTimer;

  @override
  void initState() {
    super.initState();
    restore();
    loadFree();
  }

  /// Mode bebas: semua tindakan jalan tanpa minta izin, kecuali batas keras.
  Map? free;

  Future<void> loadFree() async {
    try {
      final f = await Api.instance.get('/rules/free-mode') as Map;
      if (mounted) setState(() => free = f);
    } catch (_) {} // server lama tanpa mode bebas: abaikan
  }

  Future<void> freeMenu() async {
    final on = free?['on'] == true;
    final pick = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: C.surface,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const ListTile(
            title: Text('Mode bebas', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('Agent menjalankan semua tindakan tanpa minta izin. Batas keras (hapus data, uang, keamanan akun) tetap ditanya.',
                style: TextStyle(color: C.muted)),
          ),
          if (on) ListTile(leading: const Icon(Icons.power_settings_new, color: C.bad), title: const Text('Matikan'), onTap: () => Navigator.pop(c, 'off')),
          ListTile(leading: const Icon(Icons.timer_outlined), title: const Text('10 menit'), onTap: () => Navigator.pop(c, '10')),
          ListTile(leading: const Icon(Icons.timer_outlined), title: const Text('1 jam'), onTap: () => Navigator.pop(c, '60')),
          ListTile(leading: const Icon(Icons.all_inclusive), title: const Text('Sampai dimatikan'), onTap: () => Navigator.pop(c, 'on')),
        ]),
      ),
    );
    if (pick == null) return;
    try {
      final f = pick == 'off'
          ? await Api.instance.delete('/rules/free-mode') as Map
          : await Api.instance.post('/rules/free-mode', {'minutes': pick == 'on' ? null : int.parse(pick)}) as Map;
      if (mounted) setState(() => free = f);
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  String freeLabel() => free?['until'] == null ? 'Mode bebas aktif sampai dimatikan' : 'Mode bebas aktif sampai ${fmtTs(free!['until'])}';

  /// Buka lagi percakapan terakhir (atau yang diminta), dan sambung ke jawaban yang masih dikerjakan.
  Future<void> restore() async {
    int? id = widget.conversationId;
    try {
      id ??= int.tryParse(await Api.instance.pref('last_conv') ?? '');
    } catch (_) {} // penyimpanan perangkat belum siap: mulai percakapan baru
    if (id != null && mounted) await openConv({'id': id}, quiet: widget.conversationId == null);
  }

  void remember() {
    if (widget.conversationId == null) Api.instance.setPref('last_conv', conv?.toString()).catchError((_) {});
  }

  /// Mic ke teks: suara diubah menjadi teks di kotak pesan (bahasa Indonesia bila tersedia di HP).
  Future<void> mic() async {
    if (listening) {
      await stt.stop();
      setState(() => listening = false);
      return;
    }
    if (!sttReady) {
      sttReady = await stt.initialize(
        onStatus: (st) {
          if ((st == 'done' || st == 'notListening') && mounted) setState(() => listening = false);
        },
        onError: (e) {
          if (mounted) setState(() => listening = false);
        },
      );
      if (!sttReady) {
        if (mounted) toast(context, 'Mic tidak bisa dipakai. Izinkan mikrofon untuk ARVE Agent dan pastikan Google Speech tersedia di HP.');
        return;
      }
      final locales = await stt.locales();
      sttLocale = locales.where((l) => l.localeId.toLowerCase().startsWith('id')).map((l) => l.localeId).firstOrNull;
    }
    final base = input.text.trim();
    setState(() => listening = true);
    await stt.listen(
      listenOptions: SpeechListenOptions(
        localeId: sttLocale,
        listenFor: const Duration(minutes: 2),
        pauseFor: const Duration(seconds: 5),
        partialResults: true,
        listenMode: ListenMode.dictation,
        cancelOnError: true,
      ),
      onResult: (r) {
        final t = base.isEmpty ? r.recognizedWords : '$base ${r.recognizedWords}';
        input.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
      },
    );
  }

  @override
  void dispose() {
    stt.cancel();
    for (final s in subs.values) {
      s.cancel();
    }
    bgTimer?.cancel();
    slowTimer?.cancel();
    super.dispose();
  }

  void toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) scroll.animateTo(scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      });

  Future<void> openConv(Map c, {bool quiet = false}) async {
    try {
      final d = await Api.instance.get('/conversations/${c['id']}') as Map;
      final m = await Api.instance.get('/conversations/${c['id']}/messages') as Map;
      if (!mounted) return;
      stopListening();
      final active = [
        for (final t in (d['active_task_ids'] as List? ?? [if (d['active_task_id'] != null) d['active_task_id']])) t as int
      ];
      final items = m['items'] as List;
      setState(() {
        bg = [for (final b in (d['background'] as List? ?? [])) b as Map];
        lastId = items.isEmpty ? 0 : items.last['id'] as int;
        conv = c['id'] as int;
        mode = (d['mode'] ?? 'agent').toString();
        if (d['free_mode'] is Map) free = d['free_mode'] as Map;
        for (final t in active) {
          working[t] = 'Sedang bekerja…';
        }
        msgs
          ..clear()
          ..addAll([
            for (final x in m['items'] as List)
              _Msg(x['role'] as String, x['content'] as String, files: [for (final f in ((x['meta'] as Map?)?['files'] as List? ?? [])) f as Map]),
          ]);
      });
      remember();
      for (final t in active) {
        listen(t);
      }
      watchBg();
      toEnd();
    } on ApiError catch (e) {
      if (e.code == 404) {
        Api.instance.setPref('last_conv', null).catchError((_) {});
        if (!quiet && mounted) toast(context, 'Percakapan sudah dihapus.');
      } else if (!quiet && mounted) {
        toast(context, e.toString());
      }
    } catch (e) {
      if (!quiet && mounted) toast(context, e.toString());
    }
  }

  void stopListening() {
    for (final s in subs.values) {
      s.cancel();
    }
    subs.clear();
    working.clear();
  }

  void newConv() {
    bgTimer?.cancel();
    setState(() {
      stopListening();
      bgTimer = null;
      bg = [];
      lastId = 0;
      conv = null;
      msgs.clear();
    });
    remember();
  }

  Future<void> deleteConv(Map c, VoidCallback reload) async {
    if (!await confirmDialog(context, 'Hapus percakapan?', (c['title'] ?? '-').toString(), ok: 'Hapus', danger: true)) return;
    try {
      await Api.instance.delete('/conversations/${c['id']}');
      if (c['id'] == conv) newConv();
      reload();
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  Future<void> deleteAll(BuildContext sheet) async {
    if (!await confirmDialog(context, 'Hapus semua percakapan?', 'Semua riwayat chat dihapus dari server. Tugasnya tetap ada di Tasks.',
        ok: 'Hapus semua', danger: true)) {
      return;
    }
    try {
      await Api.instance.delete('/conversations');
      newConv();
      if (sheet.mounted) Navigator.pop(sheet);
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  void addPending(String name, Uint8List? bytes) {
    if (bytes == null) return;
    if (bytes.length > _maxUpload) {
      toast(context, '$name lebih dari 25 MB, terlalu besar.');
      return;
    }
    if (pending.length >= 10) {
      toast(context, 'Maksimal 10 lampiran per pesan.');
      return;
    }
    setState(() => pending.add(_Pending(name, bytes)));
  }

  /// Lampirkan foto, kamera, atau file apa saja (PDF, dokumen, APK), seperti di WhatsApp.
  void attach() => showModalBottomSheet(
        context: context,
        backgroundColor: C.surface,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: C.accent),
              title: const Text('Foto dari galeri'),
              onTap: () async {
                Navigator.pop(c);
                try {
                  for (final x in await ImagePicker().pickMultiImage(imageQuality: 85, maxWidth: 2048)) {
                    addPending(x.name, await x.readAsBytes());
                  }
                } catch (e) {
                  if (mounted) toast(context, e.toString());
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined, color: C.accent),
              title: const Text('Kamera'),
              onTap: () async {
                Navigator.pop(c);
                try {
                  final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 85, maxWidth: 2048);
                  if (x != null) addPending(x.name, await x.readAsBytes());
                } catch (e) {
                  if (mounted) toast(context, e.toString());
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.attach_file, color: C.accent),
              title: const Text('Dokumen atau file lain'),
              subtitle: const Text('PDF, Word, Excel, CSV, APK, ZIP, dan lainnya', style: TextStyle(color: C.muted)),
              onTap: () async {
                Navigator.pop(c);
                try {
                  for (final f in await FilePicker.pickFiles()) {
                    final n = await f.length() ?? 0;
                    if (n > _maxUpload) {
                      if (mounted) toast(context, '${f.name} lebih dari 25 MB, terlalu besar.');
                      continue;
                    }
                    addPending(f.name, await f.readAsBytes());
                  }
                } catch (e) {
                  if (mounted) toast(context, e.toString());
                }
              },
            ),
          ]),
        ),
      );

  Future<void> send() async {
    final t = input.text.trim();
    if ((t.isEmpty && pending.isEmpty) || sending) return;
    final uploading = pending.isNotEmpty;
    setState(() {
      sending = true;
      sendNote = uploading ? 'Mengunggah lampiran…' : 'Mengirim…';
    });
    void slow(String note) {
      slowTimer?.cancel();
      slowTimer = Timer(const Duration(seconds: 6), () {
        if (mounted && sending) setState(() => sendNote = note);
      });
    }

    slow(uploading ? 'Masih mengunggah lampiran, koneksi atau server lambat…' : 'Server belum menjawab, masih menunggu…');
    try {
      final up = <Map>[];
      for (final p in List.of(pending)) {
        up.add(await Api.instance.upload(p.name, p.bytes, conversationId: conv));
      }
      if (uploading && mounted) {
        setState(() => sendNote = 'Mengirim…');
        slow('Server belum menjawab, masih menunggu…');
      }
      final r = await Api.instance.post('/chat', {
        'text': t,
        'conversation_id': conv,
        'mode': mode,
        if (up.isNotEmpty) 'files': [for (final f in up) f['id']],
      }) as Map;
      input.clear();
      final id = r['task_id'] as int;
      setState(() {
        conv = r['conversation_id'] as int;
        working[id] = 'Sedang bekerja…';
        msgs.add(_Msg('user', t, files: up));
        pending.clear();
      });
      remember();
      toEnd();
      listen(id);
    } catch (e) {
      if (mounted) toast(context, e.toString());
    } finally {
      slowTimer?.cancel();
      if (mounted) {
        setState(() {
          sending = false;
          sendNote = null;
        });
      }
    }
  }

  /// Juga dipakai untuk menyambung ulang ke tugas yang sedang berjalan: event lama diputar ulang dari awal.
  void listen(int id) {
    if (subs.containsKey(id)) return;
    _Msg? answer;
    subs[id] = Api.instance.stream(id).listen((e) {
      if (!mounted) return;
      setState(() {
        switch (e.event) {
          case 'assistant.delta':
            answer ??= (msgs..add(_Msg('assistant', ''))).last;
            answer!.text = e.data['text'] ?? '';
          case 'tool.result':
            working[id] = '🔧 ${e.data['role'] != null ? '${e.data['role']} › ' : ''}${e.data['tool']}';
          case 'info':
            final info = (e.data['text'] ?? '').toString();
            if (info.startsWith('Antre')) working[id] = '🕒 Antre, chat tetap bisa dipakai';
          case 'file':
            final f = Map.of(e.data['file'] as Map);
            msgs.add(_Msg('assistant', '', files: [f]));
          case 'agent.started':
            msgs.add(_Msg('ev', '▶ ${e.data['agent']} mulai bekerja'));
          case 'agent.completed':
            msgs.add(_Msg('ev', '✓ ${e.data['agent']} selesai'));
          case 'approval.required':
            msgs.add(_Msg('ask', e.data['what'] ?? '', ask: {'task_id': id, ...e.data}));
            working[id] = 'Menunggu izinmu';
          case 'task.status':
            if (e.data['status'] == 'running') working[id] = e.data['side'] == true ? 'Membalas…' : 'Sedang bekerja…';
            final aid = e.data['approval'];
            if (aid != null) {
              for (final m in msgs) {
                if (m.role == 'ask' && m.ask?['id'] == aid && m.answered == null) {
                  m.answered = e.data['approved'] == true ? 'Diizinkan' : 'Ditolak';
                }
              }
            }
          case 'task.completed':
            answer ??= (msgs..add(_Msg('assistant', ''))).last;
            answer!.text = e.data['text'] ?? answer!.text;
            finish(id);
          case 'task.failed':
            msgs.add(_Msg('assistant', '⚠️ ${e.data['error'] ?? 'Gagal'}'));
            finish(id);
        }
      });
      toEnd();
    }, onError: (Object e) {
      if (!mounted) return;
      setState(() {
        msgs.add(_Msg('ev', 'Koneksi terputus: $e. Status tugas bisa dilihat di Tasks.'));
        finish(id);
      });
    });
  }

  void finish(int id) {
    working.remove(id);
    subs.remove(id)?.cancel();
    // jawaban barusan mungkin memulai tugas latar belakang
    Future.microtask(pollBg);
  }

  /// Cek tugas latar belakang tiap 4 detik selama masih ada yang berjalan atau antre.
  void watchBg() {
    bgTimer?.cancel();
    bgTimer = bg.isEmpty ? null : Timer.periodic(const Duration(seconds: 4), (_) => pollBg());
  }

  Future<void> pollBg() async {
    final id = conv;
    if (id == null) return;
    try {
      final d = await Api.instance.get('/conversations/$id') as Map;
      final m = await Api.instance.get('/conversations/$id/messages', {'after': '$lastId'}) as Map;
      if (!mounted || conv != id) return;
      final wasEmpty = bg.isEmpty;
      setState(() {
        bg = [for (final b in (d['background'] as List? ?? [])) b as Map];
        for (final x in m['items'] as List) {
          final xid = x['id'] as int;
          if (xid > lastId) lastId = xid;
          final meta = x['meta'] as Map? ?? {};
          // pesan chat biasa sudah tampil lewat stream; yang diambil di sini hanya hasil tugas latar belakang
          if (meta['background'] == true && x['role'] == 'assistant') {
            msgs.add(_Msg('assistant', x['content'] as String, files: [for (final f in (meta['files'] as List? ?? [])) f as Map]));
            toEnd();
          }
        }
      });
      if (wasEmpty != bg.isEmpty || bgTimer == null) watchBg();
    } catch (_) {} // jaringan putus: coba lagi di putaran berikutnya
  }

  Future<void> steerBg(Map b) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: C.elevated,
        title: Text('Arahkan tugas #${b['id']}'),
        content: TextField(
            controller: note,
            autofocus: true,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(hintText: 'Mis. fokus ke harga saja')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Kirim')),
        ],
      ),
    );
    if (ok != true || note.text.trim().isEmpty) return;
    try {
      final r = await Api.instance.post('/background/${b['id']}/note', {'text': note.text.trim()}) as Map;
      if (mounted) toast(context, (r['info'] ?? 'Terkirim').toString());
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  Future<void> stopBg(Map b) async {
    if (!await confirmDialog(context, 'Hentikan tugas #${b['id']}?', (b['title'] ?? '-').toString(), ok: 'Hentikan', danger: true)) return;
    try {
      await Api.instance.post('/background/${b['id']}/cancel', {'reason': 'dihentikan dari aplikasi'});
      await pollBg();
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  String bgStatus(Map b) {
    if (b['running'] == true) {
      final last = (b['last_tool'] ?? '').toString();
      return 'Berjalan · langkah ${b['steps'] ?? 0}${last.isEmpty ? '' : ' · $last'}';
    }
    if (b['status'] == 'approval_required') return 'Menunggu izinmu';
    return 'Antre ke-${b['queue_position'] ?? '?'}';
  }

  Widget bgCard(Map b) => Column(children: [
        bgRow(b),
        if (b['ask'] is Map) askCard(b['ask'] as Map, null, (ok) => answerBg(b['ask'] as Map, ok)),
      ]);

  Widget bgRow(Map b) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
          child: Row(children: [
            Icon(b['running'] == true ? Icons.autorenew : Icons.schedule, color: C.accent, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('#${b['id']} ${b['title'] ?? '-'}', maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(bgStatus(b), style: const TextStyle(color: C.muted, fontSize: 12)),
              ]),
            ),
            IconButton(tooltip: 'Arahkan', onPressed: () => steerBg(b), icon: const Icon(Icons.edit_note, color: C.muted)),
            IconButton(tooltip: 'Hentikan', onPressed: () => stopBg(b), icon: const Icon(Icons.stop_circle_outlined, color: C.bad)),
          ]),
        ),
      );

  Future<void> stop(int id) async {
    try {
      await Api.instance.post('/tasks/$id/cancel', {'reason': 'dihentikan dari aplikasi'});
      if (mounted && working.containsKey(id)) setState(() => working[id] = 'Menghentikan…');
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  static String answerLabel(String ok) =>
      ok == 'n' ? 'Ditolak' : ok == 'r' ? 'Diizinkan, aturan disimpan' : ok == 'a' ? 'Diizinkan + file 10 menit' : 'Diizinkan';

  Future<void> answer(_Msg m, String ok) async {
    try {
      await Api.instance.post('/chat/${m.ask!['task_id']}/confirm', {'id': m.ask!['id'], 'ok': ok});
      setState(() => m.answered = answerLabel(ok));
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  /// Izin untuk tugas latar belakang: kartu yang sama, dijawab dari bar tugas.
  Future<void> answerBg(Map ask, String ok) async {
    try {
      await Api.instance.post('/chat/${ask['task_id']}/confirm', {'id': ask['id'], 'ok': ok});
      if (mounted) toast(context, answerLabel(ok));
      await pollBg();
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  /// Kartu izin di chat: Tolak / Izinkan, plus "Selalu izinkan" bila tindakannya bukan batas keras.
  Widget askCard(Map d, String? answered, void Function(String) onAnswer) {
    final pattern = d['rule_pattern'] as String?;
    final hard = d['hard_limit'] as String?;
    final reason = (d['reason'] ?? '').toString();
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: C.warn)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [Icon(Icons.shield_outlined, color: C.warn), SizedBox(width: 8), Text('Butuh izinmu', style: TextStyle(fontWeight: FontWeight.w600))]),
          if (hard != null) ...[
            const SizedBox(height: 6),
            Row(children: [const Icon(Icons.lock_outline, color: C.bad, size: 16), const SizedBox(width: 6), Expanded(child: Text('Batas keras: $hard. Selalu ditanya.', style: const TextStyle(color: C.bad, fontSize: 12)))]),
          ] else if (reason.startsWith('aturan')) ...[
            const SizedBox(height: 6),
            Text(reason, style: const TextStyle(color: C.muted, fontSize: 12)),
          ],
          const SizedBox(height: 8),
          Text((d['what'] ?? '').toString()),
          const SizedBox(height: 10),
          if (answered != null)
            Text(answered, style: TextStyle(color: answered == 'Ditolak' ? C.bad : C.ok))
          else ...[
            Row(children: [
              Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: C.bad, minimumSize: const Size(0, 48)), onPressed: () => onAnswer('n'), child: const Text('Tolak'))),
              const SizedBox(width: 10),
              Expanded(child: FilledButton(style: FilledButton.styleFrom(backgroundColor: C.ok, minimumSize: const Size(0, 48)), onPressed: () => onAnswer('y'), child: const Text('Izinkan'))),
            ]),
            if (d['file_grant'] == true)
              TextButton(onPressed: () => onAnswer('a'), child: const Text('Izinkan + tulis file 10 menit')),
            if (pattern != null)
              TextButton.icon(
                onPressed: () => onAnswer('r'),
                icon: const Icon(Icons.done_all, size: 18),
                label: Text('Selalu izinkan $pattern', overflow: TextOverflow.ellipsis),
              ),
          ],
        ]),
      ),
    );
  }

  void history() => showModalBottomSheet(
        context: context,
        backgroundColor: C.surface,
        isScrollControlled: true,
        builder: (c) => SizedBox(
          height: MediaQuery.of(c).size.height * .7,
          child: Column(children: [
            ListTile(
              title: const Text('Percakapan', style: TextStyle(fontWeight: FontWeight.w600)),
              trailing: TextButton.icon(
                  onPressed: () {
                    Navigator.pop(c);
                    newConv();
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Baru')),
            ),
            Expanded(
              child: Loader<List>(
                load: () async => (await Api.instance.get('/conversations') as Map)['items'] as List,
                isEmpty: (l) => l.isEmpty,
                emptyText: 'Belum ada percakapan.',
                builder: (context, l, reload) => ListView(children: [
                  for (final x in l)
                    ListTile(
                      trailing: IconButton(
                          tooltip: 'Hapus',
                          onPressed: () => deleteConv(x as Map, reload),
                          icon: const Icon(Icons.delete_outline, color: C.muted)),
                      leading: Icon(x['mode'] == 'ceo' ? Icons.workspace_premium : Icons.chat_bubble_outline, color: C.accent),
                      title: Text(x['title'] ?? '-', maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${x['messages']} pesan · ${fmtTs(x['updated_ts'])}', style: const TextStyle(color: C.muted)),
                      onTap: () {
                        Navigator.pop(c);
                        openConv(x as Map);
                      },
                    ),
                  if (l.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: TextButton.icon(
                          style: TextButton.styleFrom(foregroundColor: C.bad),
                          onPressed: () => deleteAll(c),
                          icon: const Icon(Icons.delete_sweep_outlined),
                          label: const Text('Hapus semua percakapan')),
                    ),
                ]),
              ),
            ),
          ]),
        ),
      );

  Widget bubble(_Msg m) {
    if (m.role == 'ev') {
      return Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Center(child: Text(m.text, style: const TextStyle(color: C.muted, fontSize: 12))));
    }
    if (m.role == 'ask') return askCard(m.ask!, m.answered, (ok) => answer(m, ok));
    final me = m.role == 'user';
    return Align(
      alignment: me ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .8),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          gradient: me ? C.gradient : null,
          color: me ? null : C.surface,
          border: me ? null : Border.all(color: C.border),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          for (final f in m.files) FileBubble(f, mine: me),
          if (m.text.isNotEmpty)
            me ? SelectableText(m.text, style: const TextStyle(color: Colors.white)) : MarkdownText(m.text, style: const TextStyle(color: C.text)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
          child: Row(children: [
            CircleAvatar(backgroundColor: C.elevated, child: Icon(mode == 'ceo' ? Icons.workspace_premium : Icons.smart_toy_outlined, color: C.accent)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(mode == 'ceo' ? 'Chat dengan CEO Agent' : 'Chat dengan Agent', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                Text(conv == null ? 'Percakapan baru' : 'Percakapan #$conv', style: const TextStyle(color: C.muted, fontSize: 12)),
              ]),
            ),
            if (conv == null)
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [ButtonSegment(value: 'agent', label: Text('Agent')), ButtonSegment(value: 'ceo', label: Text('CEO'))],
                selected: {mode},
                onSelectionChanged: (s) => setState(() => mode = s.first),
              ),
            IconButton(
                tooltip: 'Mode bebas',
                onPressed: freeMenu,
                icon: Icon(free?['on'] == true ? Icons.bolt : Icons.bolt_outlined, color: free?['on'] == true ? C.warn : C.muted)),
            IconButton(tooltip: 'Riwayat', onPressed: history, icon: const Icon(Icons.history)),
          ]),
        ),
        if (free?['on'] == true)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
            decoration: BoxDecoration(color: C.warn.withValues(alpha: .12), border: Border.all(color: C.warn), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              const Icon(Icons.bolt, color: C.warn, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text('${freeLabel()}. Batas keras tetap ditanya.', style: const TextStyle(fontSize: 12))),
              TextButton(onPressed: freeMenu, child: const Text('Ubah')),
            ]),
          ),
        Expanded(
          child: msgs.isEmpty
              ? const StateView(icon: Icons.forum_outlined, title: 'Mulai percakapan', detail: 'Tulis perintah, misalnya: ringkas penjualan minggu ini.')
              : ListView(controller: scroll, padding: const EdgeInsets.symmetric(horizontal: 16), children: [for (final m in msgs) bubble(m)]),
        ),
        // pekerjaan dari server yang tidak sedang diikuti di layar ini (tugas latar belakang, atau dari dashboard)
        if (bg.any((b) => !working.containsKey(b['id'])))
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(children: [for (final b in bg) if (!working.containsKey(b['id'])) bgCard(b)]),
          ),
        // pesan yang sedang dikerjakan: bisa diarahkan atau dihentikan, dan chat tetap terbuka
        for (final w in working.entries)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
                child: Row(children: [
                  const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: 12),
                  Expanded(child: Text(w.value, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  IconButton(tooltip: 'Arahkan', onPressed: () => steerBg({'id': w.key}), icon: const Icon(Icons.edit_note, color: C.muted)),
                  IconButton(tooltip: 'Hentikan', onPressed: () => stop(w.key), icon: const Icon(Icons.stop_circle_outlined, color: C.bad)),
                ]),
              ),
            ),
          ),
        if (sendNote != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
            child: Align(alignment: Alignment.centerLeft, child: Text(sendNote!, style: const TextStyle(color: C.muted, fontSize: 12))),
          ),
        if (pending.isNotEmpty)
          SizedBox(
            height: 64,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
              for (final p in pending)
                Padding(
                  padding: const EdgeInsets.only(right: 8, top: 6),
                  child: InputChip(
                    avatar: p.image
                        ? ClipRRect(borderRadius: BorderRadius.circular(4), child: Image.memory(p.bytes, width: 28, height: 28, fit: BoxFit.cover))
                        : const Icon(Icons.insert_drive_file_outlined, size: 18),
                    label: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 140), child: Text(p.name, overflow: TextOverflow.ellipsis)),
                    onDeleted: sending ? null : () => setState(() => pending.remove(p)),
                  ),
                ),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 10),
          child: Row(children: [
            IconButton(tooltip: 'Lampirkan', onPressed: sending ? null : attach, icon: const Icon(Icons.attach_file, color: C.muted)),
            Expanded(
              child: TextField(
                controller: input,
                minLines: 1,
                maxLines: 5,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  hintText: listening ? 'Mendengarkan…' : 'Ketik pesan…',
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  suffixIcon: IconButton(
                    tooltip: listening ? 'Berhenti mendengarkan' : 'Bicara',
                    onPressed: mic,
                    icon: Icon(listening ? Icons.stop_circle : Icons.mic_none, color: listening ? C.bad : C.muted),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              decoration: const BoxDecoration(gradient: C.gradient, shape: BoxShape.circle),
              child: IconButton(
                tooltip: 'Kirim',
                onPressed: sending ? null : send,
                icon: sending
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.send_rounded, color: Colors.white),
                iconSize: 24,
                padding: const EdgeInsets.all(12),
              ),
            ),
          ]),
        ),
      ]);
}
