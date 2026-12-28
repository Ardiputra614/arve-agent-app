import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../api.dart';
import '../ui.dart';
import 'commands.dart';
import 'more.dart';
import 'task_card.dart';
import 'topics.dart';

class _Msg {
  final String role; // user, assistant, ev, ask, card
  String text;
  final int? card; // id tugas, untuk role 'card'
  Map<String, dynamic>? ask;
  String? answered;
  final List<Map> files;
  _Msg(this.role, this.text, {this.ask, this.card, List<Map>? files}) : files = files ?? [];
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
  /// Bila diisi, ikon Setelan tampil di kepala layar (tab Chat utama).
  final VoidCallback? onSettings;
  const ChatScreen({super.key, this.conversationId, this.onSettings});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final input = TextEditingController();

  /// Perintah "/" dari server, untuk daftar saran. Kosong di server lama: kolom chat seperti biasa.
  List<Map> commands = [];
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

  /// Mic sudah diketuk tetapi mesin suaranya belum siap mendengar.
  bool preparing = false;

  /// Satu kali siapkan mesin suara untuk semua layar chat (pluginnya juga hanya satu).
  static Future<bool>? _sttInit;

  /// Nomor sesi mic. Hasil suara dari sesi lama diabaikan, supaya teks yang sudah dikirim tidak muncul lagi di kotak pesan.
  int voice = 0;
  bool sending = false;

  /// Keterangan selagi pesan dikirim, supaya tombol kirim yang sedang terkunci terlihat sebabnya.
  String? sendNote;
  Timer? slowTimer;
  final pending = <_Pending>[];

  /// Naik tiap kali percakapan yang tampil diganti, supaya jawaban server yang terlambat tidak menimpa layar.
  int view = 0;

  /// Percakapan yang sedang diambil dari server (null: tidak ada).
  int? opening;

  /// Isi percakapan yang sudah pernah dibuka, supaya pindah topik langsung tampil selagi server ditanya.
  final _seen = <int, ({List<_Msg> msgs, List<Map>? cards, String mode, int lastId})>{};

  /// Riwayat percakapan terakhir, supaya daftarnya langsung tampil saat dibuka lagi.
  List? _convs;

  /// Tugas latar belakang percakapan ini. Chat tetap bisa dipakai selama tugas berjalan; hasilnya masuk sebagai pesan baru.
  List<Map> bg = [];

  /// Kartu tugas percakapan ini (server 2.17.0+). Null: server lama, pakai bilah tugas saja.
  List<Map>? cards;
  int lastId = 0;
  Timer? bgTimer;

  @override
  void initState() {
    super.initState();
    restore();
    loadFree();
    loadUsage();
    loadTopics();
    loadCommands();
    warmVoice();
  }

  Future<void> loadCommands() async {
    try {
      final r = await Api.instance.get('/commands') as Map;
      if (mounted) setState(() => commands = [for (final c in r['items'] as List) c as Map]);
    } catch (_) {} // server lama atau offline: tanpa saran
  }

  /// Topik dari server. Null: server lama atau layar ini dibuka dari detail tugas, deretan topik tidak tampil.
  List<Map>? topics;

  Future<void> loadTopics() async {
    if (widget.conversationId != null) return;
    try {
      final r = await Api.instance.get('/topics') as Map;
      if (mounted) setState(() => topics = [for (final t in r['items'] as List) t as Map]);
    } catch (_) {} // server lama atau offline: biarkan yang terakhir
  }

  bool isTopic(int? id) => topics?.any((t) => t['conversation_id'] == id) ?? false;

  Future<void> openGeneral() async {
    if (sending || !isTopic(opening ?? conv)) return;
    int? id;
    try {
      id = int.tryParse(await Api.instance.pref('last_general') ?? '');
    } catch (_) {}
    if (!mounted) return;
    newConv();
    if (id != null && !isTopic(id)) await openConv({'id': id}, quiet: true);
  }

  Future<void> openTopic(int id) async {
    if (sending || id == (opening ?? conv)) return;
    await openConv({'id': id});
  }

  Future<void> addTopic() async {
    final v = await topicDialog(context);
    if (v == null) return;
    try {
      final t = await Api.instance.post('/topics', {'name': v.name, 'note': v.note}) as Map;
      await loadTopics();
      if (mounted) await openConv({'id': t['conversation_id']});
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  Future<void> editTopic(Map t) async {
    final v = await topicDialog(context, name: '${t['name']}', note: '${t['note'] ?? ''}');
    if (v == null) return;
    try {
      await Api.instance.patch('/topics/${t['conversation_id']}', {'name': v.name, 'note': v.note});
      await loadTopics();
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  Future<void> dropTopic(Map t) async {
    if (!await confirmDialog(context, 'Lepas topik "${t['name']}"?', 'Percakapannya tetap ada di riwayat.', ok: 'Lepas')) return;
    try {
      await Api.instance.delete('/topics/${t['conversation_id']}');
      await loadTopics();
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  /// Token hari ini, dari catatan server (tanpa panggilan AI). Null: belum atau tidak bisa diambil.
  String? usageLine;
  bool stopped = false;

  Future<void> loadUsage() async {
    try {
      final s = await Api.instance.get('/dashboard/summary') as Map;
      final u = s['usage'] as Map;
      final limit = (u['limits']?['daily_tokens'] ?? 0) as num;
      if (mounted) {
        setState(() {
          stopped = s['emergency'] != null;
          usageLine = 'Hari ini ${fmtNum(u['today_total'])}${limit > 0 ? ' dari ${fmtNum(limit)}' : ''} token';
        });
      }
    } catch (_) {} // offline: baris tidak ditampilkan
  }

  Future<void> menu(String v) async {
    if (v == 'new') newConv();
    if (v == 'history') history();
    if (v == 'ceo') {
      newConv();
      setState(() => mode = 'ceo');
    }
    if (v == 'free') await freeMenu();
    if (v == 'stop' && mounted && await toggleEmergency(context, stopped)) await loadUsage();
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
    if (widget.conversationId != null) return;
    Api.instance.setPref('last_conv', conv?.toString()).catchError((_) {});
    if (conv != null && !isTopic(conv)) Api.instance.setPref('last_general', conv.toString()).catchError((_) {});
  }

  Future<bool> initVoice() async {
    try {
      final ok = await (_sttInit ??= stt.initialize());
      if (!ok) _sttInit = null;
      return ok;
    } catch (_) {
      _sttInit = null;
      return false;
    }
  }

  /// Siapkan mesin suara lebih dulu bila izin mic sudah ada, supaya ketukan pertama tidak menunggu.
  /// Tanpa izin tidak dilakukan apa-apa: dialog izin baru muncul saat mic diketuk.
  Future<void> warmVoice() async {
    try {
      if (await stt.hasPermission) await initVoice();
    } catch (_) {} // HP tanpa pengenal suara: pesannya muncul saat mic diketuk
  }

  /// Mic ke teks: suara diubah menjadi teks di kotak pesan, dalam bahasa Indonesia.
  Future<void> mic() async {
    if (listening) {
      if (preparing) voice++; // dibatalkan sebelum mic sempat menyala
      setState(() => listening = preparing = false);
      if (sttReady) await stt.stop();
      return;
    }
    final session = ++voice;
    setState(() => listening = preparing = true); // tombol berubah seketika
    final ok = await initVoice();
    if (!mounted || session != voice) return;
    if (!ok) {
      setState(() => listening = preparing = false);
      toast(context, 'Mic tidak bisa dipakai. Izinkan mikrofon untuk ARVE Agent dan pastikan Google Speech tersedia di HP.');
      return;
    }
    sttReady = true;
    // dipasang tiap kali: layar chat lain (dari detail tugas) memakai mesin suara yang sama
    stt.statusListener = (st) {
      if (!mounted || session != voice) return;
      if (st == 'listening') setState(() => preparing = false);
      if (st == 'done' || st == 'notListening') setState(() => listening = preparing = false);
    };
    stt.errorListener = (e) {
      if (mounted && session == voice) setState(() => listening = preparing = false);
    };
    final base = input.text.trim();
    try {
      await stt.listen(
        listenOptions: SpeechListenOptions(
          // Bahasa disebut langsung: menanyakan daftar bahasa ke HP lambat, dan di sebagian HP tidak pernah dijawab.
          localeId: 'id_ID',
          listenFor: const Duration(minutes: 2),
          pauseFor: const Duration(seconds: 5), // jeda sebelum mulai bicara
          partialResults: true,
          listenMode: ListenMode.dictation,
          cancelOnError: true,
        ),
        onResult: (r) {
          // Hasil akhir dari Android bisa datang terlambat, setelah pesannya dikirim.
          if (!mounted || session != voice) return;
          final t = base.isEmpty ? r.recognizedWords : '$base ${r.recognizedWords}';
          input.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
          // sudah mulai bicara: diam 2 detik cukup untuk selesai
          if (!r.finalResult && r.recognizedWords.isNotEmpty && stt.isListening) {
            stt.changePauseFor(const Duration(seconds: 2));
          }
        },
      );
      // dibatalkan selagi mic baru menyala: matikan lagi, kecuali sudah ada sesi baru
      if (session != voice && !listening) await stt.cancel();
    } catch (e) {
      if (mounted && session == voice) {
        setState(() => listening = preparing = false);
        toast(context, 'Mic tidak bisa dipakai: $e');
      }
    }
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
        // daftar chat dibalik: pesan terbaru ada di posisi 0
        if (scroll.hasClients) scroll.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      });

  /// Simpan isi yang sedang tampil sebelum pindah percakapan.
  void keep() {
    final id = conv;
    if (id != null && msgs.isNotEmpty) _seen[id] = (msgs: List.of(msgs), cards: cards, mode: mode, lastId: lastId);
  }

  Future<void> openConv(Map c, {bool quiet = false}) async {
    final id = c['id'] as int;
    final v = ++view;
    keep();
    final old = _seen[id];
    setState(() {
      opening = id;
      if (old != null) {
        // tampilkan dulu yang sudah ada di HP; diperbarui begitu server menjawab
        stopListening();
        bgTimer?.cancel();
        bgTimer = null;
        bg = [];
        conv = id;
        cards = old.cards;
        mode = old.mode;
        lastId = old.lastId;
        msgs
          ..clear()
          ..addAll(old.msgs);
      }
    });
    if (old != null) jumpToEnd();
    try {
      final res = await Future.wait([
        Api.instance.get('/conversations/$id'),
        Api.instance.get('/conversations/$id/messages'),
      ]);
      if (!mounted || v != view) return;
      final d = res[0] as Map;
      final m = res[1] as Map;
      stopListening();
      final active = [
        for (final t in (d['active_task_ids'] as List? ?? [if (d['active_task_id'] != null) d['active_task_id']])) t as int
      ];
      final items = m['items'] as List;
      setState(() {
        opening = null;
        bg = [for (final b in (d['background'] as List? ?? [])) b as Map];
        cards = d['tasks'] is List ? [for (final c in d['tasks'] as List) c as Map] : null;
        lastId = items.isEmpty ? 0 : items.last['id'] as int;
        conv = id;
        mode = (d['mode'] ?? 'agent').toString();
        if (d['free_mode'] is Map) free = d['free_mode'] as Map;
        for (final t in active) {
          working[t] = 'Sedang bekerja…';
        }
        msgs
          ..clear()
          ..addAll(_withCards(items));
      });
      remember();
      for (final t in active) {
        listen(t);
      }
      watchBg();
      jumpToEnd();
    } on ApiError catch (e) {
      if (!mounted || v != view) return;
      setState(() => opening = null);
      if (e.code == 404) {
        if (conv == id) newConv();
        _seen.remove(id);
        Api.instance.setPref('last_conv', null).catchError((_) {});
        if (!quiet) toast(context, 'Percakapan sudah dihapus.');
      } else if (!quiet) {
        toast(context, e.toString());
      }
    } catch (e) {
      if (!mounted || v != view) return;
      setState(() => opening = null);
      if (!quiet) toast(context, e.toString());
    }
  }

  void jumpToEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) scroll.jumpTo(0);
      });

  /// Pesan pertanyaan/hasil tugas yang sudah diwakili kartunya tidak ditampilkan dua kali.
  bool _onCard(Map meta) {
    final id = meta['task_result'] ?? meta['ask_task'];
    return id != null && (cards?.any((c) => c['id'] == id) ?? false);
  }

  /// Susun pesan dan kartu: tiap kartu diletakkan setelah jawaban agent yang memulainya.
  List<_Msg> _withCards(List items) {
    final left = [...?cards]..sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));
    final out = <_Msg>[];
    for (final x in items) {
      final meta = x['meta'] as Map? ?? {};
      if (_onCard(meta)) continue;
      out.add(_Msg(x['role'] as String, x['content'] as String, files: [for (final f in (meta['files'] as List? ?? [])) f as Map]));
      if (x['role'] == 'assistant' && meta['background'] != true) {
        final ts = (x['ts'] ?? 0) as num;
        while (left.isNotEmpty && (left.first['created_ts'] as num) <= ts) {
          out.add(_Msg('card', '', card: left.removeAt(0)['id'] as int));
        }
      }
    }
    for (final c in left) {
      out.add(_Msg('card', '', card: c['id'] as int));
    }
    return out;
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
    view++;
    keep();
    setState(() {
      opening = null;
      stopListening();
      bgTimer = null;
      bg = [];
      cards = null;
      lastId = 0;
      conv = null;
      mode = 'agent';
      msgs.clear();
    });
    remember();
  }

  Future<void> deleteConv(Map c, VoidCallback reload) async {
    if (!await confirmDialog(context, 'Hapus percakapan?', (c['title'] ?? '-').toString(), ok: 'Hapus', danger: true)) return;
    try {
      await Api.instance.delete('/conversations/${c['id']}');
      if (c['id'] == conv) newConv();
      _seen.remove(c['id']);
      _convs?.removeWhere((x) => x['id'] == c['id']);
      reload();
      await loadTopics();
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  Future<void> deleteAll(BuildContext sheet) async {
    if (!await confirmDialog(context, 'Hapus semua percakapan?', 'Semua riwayat chat dihapus dari server. Tugasnya tetap ada di Tugas.',
        ok: 'Hapus semua', danger: true)) {
      return;
    }
    try {
      await Api.instance.delete('/conversations');
      newConv();
      _seen.clear();
      _convs = null;
      await loadTopics();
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

  /// Matikan mic dan buang hasil suara yang belum sampai.
  void endVoice() {
    voice++;
    if (sttReady) stt.cancel();
    listening = preparing = false;
  }

  Future<void> send() async {
    final t = input.text.trim();
    if ((t.isEmpty && pending.isEmpty) || sending || opening != null) return;
    endVoice();
    final uploading = pending.isNotEmpty;
    final v = view;
    // Tanpa lampiran, pesan langsung tampil di chat; server menyusul.
    final shown = uploading ? null : _Msg('user', t);
    setState(() {
      sending = true;
      sendNote = uploading ? 'Mengunggah lampiran…' : 'Mengirim…';
      if (shown != null) msgs.add(shown);
    });
    if (shown != null) {
      input.clear();
      toEnd();
    }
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
      if (!mounted) return;
      if (uploading) {
        input.clear();
        setState(pending.clear);
      }
      if (v != view) return; // sudah pindah percakapan: jawabannya ada di percakapan asal
      final id = r['task_id'] as int;
      setState(() {
        conv = r['conversation_id'] as int;
        working[id] = 'Sedang bekerja…';
        if (shown == null) msgs.add(_Msg('user', t, files: up));
      });
      remember();
      toEnd();
      listen(id);
    } catch (e) {
      if (mounted) {
        if (shown != null) {
          // gagal terkirim: pesannya kembali ke kotak ketik
          setState(() => msgs.remove(shown));
          final back = input.text.isEmpty ? t : '$t\n${input.text}';
          input.value = TextEditingValue(text: back, selection: TextSelection.collapsed(offset: back.length));
        }
        toast(context, e.toString());
      }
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
        msgs.add(_Msg('ev', 'Koneksi terputus: $e. Status tugas bisa dilihat di Tugas.'));
        finish(id);
      });
    });
  }

  void finish(int id) {
    working.remove(id);
    loadUsage();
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
        if (d['tasks'] is List) cards = [for (final c in d['tasks'] as List) c as Map];
        for (final x in m['items'] as List) {
          final xid = x['id'] as int;
          if (xid > lastId) lastId = xid;
          final meta = x['meta'] as Map? ?? {};
          // pesan chat biasa sudah tampil lewat stream; yang diambil di sini hanya hasil tugas latar belakang
          if (meta['background'] == true && x['role'] == 'assistant' && !_onCard(meta)) {
            msgs.add(_Msg('assistant', x['content'] as String, files: [for (final f in (meta['files'] as List? ?? [])) f as Map]));
            toEnd();
          }
        }
        for (final c in cards ?? const <Map>[]) {
          if (!msgs.any((x) => x.card == c['id'])) {
            msgs.add(_Msg('card', '', card: c['id'] as int));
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
        if (b['ask'] is Map) AskCard(b['ask'] as Map, (ok) => answerBg(b['ask'] as Map, ok)),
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

  Future<bool> replyTask(int id, String text) async {
    try {
      await Api.instance.post('/background/$id/message', {'text': text});
      await pollBg();
      return true;
    } catch (e) {
      if (mounted) toast(context, e.toString());
      return false;
    }
  }

  Future<void> openTask(int id) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => TaskThread(id)));
    if (mounted) await pollBg();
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
                initial: _convs,
                load: () async => _convs = (await Api.instance.get('/conversations') as Map)['items'] as List,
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
    if (m.role == 'ask') return AskCard(m.ask!, (ok) => answer(m, ok), answered: m.answered);
    if (m.role == 'card') {
      final c = cards?.where((c) => c['id'] == m.card).firstOrNull;
      if (c == null) return const SizedBox.shrink();
      final id = c['id'] as int;
      return TaskCard(
        c,
        key: ValueKey('task-$id'),
        onOpen: () => openTask(id),
        onReply: (t) => replyTask(id, t),
        onAllow: (ok) => answerBg(c['ask'] as Map, ok),
      );
    }
    return MessageBubble(me: m.role == 'user', text: m.text, files: m.files);
  }

  /// Penanda di atas chat bila ada tugas yang menunggu jawaban atau izin.
  Widget waitingBanner(List<Map> waiting) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
        padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
        decoration: BoxDecoration(color: C.warn.withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Expanded(child: Text('${waiting.length} tugas menunggu kamu', style: const TextStyle(fontSize: 13))),
          TextButton(onPressed: () => openTask(waiting.first['id'] as int), child: const Text('Lihat')),
        ]),
      );

  /// Pekerjaan yang tampil di bilah bawah: yang tidak diikuti lewat stream dan belum punya kartu.
  List<Map> get barItems => [
        for (final b in bg)
          if (!working.containsKey(b['id']) && (cards == null || b['kind'] != 'background')) b,
      ];

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 4),
          child: Row(children: [
            mode == 'ceo' ? const CircleAvatar(backgroundColor: C.elevated, child: Icon(Icons.workspace_premium, color: C.accent)) : const ArveLogo(size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(mode == 'ceo' ? 'CEO Agent' : 'ARVE Agent', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                Text(stopped ? 'Dihentikan (darurat)' : (usageLine ?? 'Siap menerima perintah'),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: stopped ? C.bad : C.muted, fontSize: 12)),
              ]),
            ),
            PopupMenuButton<String>(
              tooltip: 'Menu chat',
              color: C.elevated,
              icon: Icon(free?['on'] == true ? Icons.bolt : Icons.more_vert, color: free?['on'] == true ? C.warn : C.muted),
              onSelected: menu,
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'new', child: Text('Percakapan baru')),
                const PopupMenuItem(value: 'history', child: Text('Riwayat percakapan')),
                if (mode != 'ceo') const PopupMenuItem(value: 'ceo', child: Text('Percakapan baru mode CEO')),
                const PopupMenuItem(value: 'free', child: Text('Mode bebas')),
                PopupMenuItem(value: 'stop', child: Text(stopped ? 'Lanjutkan agent' : 'Hentikan semua (darurat)')),
              ],
            ),
            if (widget.onSettings != null)
              IconButton(tooltip: 'Setelan', onPressed: widget.onSettings, icon: const Icon(Icons.tune, color: C.muted)),
          ]),
        ),
        if (topics != null)
          TopicBar(topics: topics!, current: opening ?? conv, onGeneral: openGeneral, onOpen: openTopic, onAdd: addTopic, onEdit: editTopic, onDrop: dropTopic),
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
        if (cards?.any(cardNeedsYou) ?? false) waitingBanner(cards!.where(cardNeedsYou).toList()),
        if (opening != null) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: msgs.isEmpty
              ? (opening != null
                  ? const SizedBox.shrink()
                  : const StateView(icon: Icons.forum_outlined, title: 'Mulai percakapan', detail: 'Tulis perintah, misalnya: ringkas penjualan minggu ini.'))
              // Dibalik: percakapan panjang langsung terbuka di pesan terbaru, tanpa menggulung dari atas.
              : ListView(
                  controller: scroll,
                  reverse: true,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [for (final m in msgs.reversed) KeyedSubtree(key: ObjectKey(m), child: bubble(m))],
                ),
        ),
        // pekerjaan dari server yang tidak sedang diikuti di layar ini (tugas latar belakang, atau dari dashboard)
        if (barItems.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(children: [for (final b in barItems) bgCard(b)]),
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
        CommandMenu(input: input, commands: commands),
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
                  hintText: preparing ? 'Menyiapkan mic…' : listening ? 'Silakan bicara…' : 'Ketik pesan…',
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  suffixIcon: IconButton(
                    tooltip: listening ? 'Berhenti mendengarkan' : 'Bicara',
                    onPressed: sending ? null : mic,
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
                onPressed: sending || opening != null ? null : send,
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
