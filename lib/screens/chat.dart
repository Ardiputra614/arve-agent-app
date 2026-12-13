import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../api.dart';
import '../ui.dart';

class _Msg {
  final String role; // user, assistant, ev, ask
  String text;
  Map<String, dynamic>? ask;
  String? answered;
  _Msg(this.role, this.text, {this.ask});
}

/// Chat dengan agent atau CEO, streaming lewat SSE (spesifikasi 13.3 Chat).
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final input = TextEditingController();
  final scroll = ScrollController();
  final msgs = <_Msg>[];
  int? conv, task;
  String mode = 'agent';
  StreamSubscription<StreamEvent>? sub;
  String? working;
  final stt = SpeechToText();
  bool sttReady = false, listening = false;
  String? sttLocale;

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
    sub?.cancel();
    super.dispose();
  }

  void toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) scroll.animateTo(scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      });

  Future<void> openConv(Map c) async {
    try {
      final m = await Api.instance.get('/conversations/${c['id']}/messages') as Map;
      setState(() {
        conv = c['id'] as int;
        mode = (c['mode'] ?? 'agent').toString();
        msgs
          ..clear()
          ..addAll([for (final x in m['items'] as List) _Msg(x['role'] as String, x['content'] as String)]);
      });
      toEnd();
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  Future<void> send() async {
    final t = input.text.trim();
    if (t.isEmpty || task != null) return;
    try {
      final r = await Api.instance.post('/chat', {'text': t, 'conversation_id': conv, 'mode': mode}) as Map;
      input.clear();
      setState(() {
        conv = r['conversation_id'] as int;
        task = r['task_id'] as int;
        working = 'Sedang bekerja…';
        msgs.add(_Msg('user', t));
      });
      toEnd();
      listen(task!);
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  void listen(int id) {
    _Msg? answer;
    sub = Api.instance.stream(id).listen((e) {
      setState(() {
        switch (e.event) {
          case 'assistant.delta':
            answer ??= (msgs..add(_Msg('assistant', ''))).last;
            answer!.text = e.data['text'] ?? '';
          case 'tool.result':
            working = '🔧 ${e.data['role'] != null ? '${e.data['role']} › ' : ''}${e.data['tool']}';
          case 'agent.started':
            msgs.add(_Msg('ev', '▶ ${e.data['agent']} mulai bekerja'));
          case 'agent.completed':
            msgs.add(_Msg('ev', '✓ ${e.data['agent']} selesai'));
          case 'approval.required':
            msgs.add(_Msg('ask', e.data['what'] ?? '', ask: e.data));
            working = 'Menunggu izinmu';
          case 'task.status':
            if (e.data['status'] == 'running') working = 'Sedang bekerja…';
          case 'task.completed':
            answer ??= (msgs..add(_Msg('assistant', ''))).last;
            answer!.text = e.data['text'] ?? answer!.text;
            finish();
          case 'task.failed':
            msgs.add(_Msg('assistant', '⚠️ ${e.data['error'] ?? 'Gagal'}'));
            finish();
        }
      });
      toEnd();
    }, onError: (Object e) {
      setState(() {
        msgs.add(_Msg('ev', 'Koneksi terputus: $e. Status tugas bisa dilihat di Tasks.'));
        finish();
      });
    });
  }

  void finish() {
    task = null;
    working = null;
    sub?.cancel();
    sub = null;
  }

  Future<void> stop() async {
    final id = task;
    if (id == null) return;
    try {
      await Api.instance.post('/tasks/$id/cancel', {'reason': 'dihentikan dari aplikasi'});
      setState(() => working = 'Menghentikan…');
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  Future<void> answer(_Msg m, String ok) async {
    try {
      await Api.instance.post('/chat/${m.ask!['task_id']}/confirm', {'id': m.ask!['id'], 'ok': ok});
      setState(() => m.answered = ok == 'y' ? 'Diizinkan' : 'Ditolak');
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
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
                    setState(() {
                      conv = null;
                      msgs.clear();
                    });
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Baru')),
            ),
            Expanded(
              child: Loader<List>(
                load: () async => (await Api.instance.get('/conversations') as Map)['items'] as List,
                isEmpty: (l) => l.isEmpty,
                emptyText: 'Belum ada percakapan.',
                builder: (context, l, _) => ListView(children: [
                  for (final x in l)
                    ListTile(
                      leading: Icon(x['mode'] == 'ceo' ? Icons.workspace_premium : Icons.chat_bubble_outline, color: C.accent),
                      title: Text(x['title'] ?? '-', maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${x['messages']} pesan · ${fmtTs(x['updated_ts'])}', style: const TextStyle(color: C.muted)),
                      onTap: () {
                        Navigator.pop(c);
                        openConv(x as Map);
                      },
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
    if (m.role == 'ask') {
      return Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: C.warn)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [Icon(Icons.shield_outlined, color: C.warn), SizedBox(width: 8), Text('Butuh izinmu', style: TextStyle(fontWeight: FontWeight.w600))]),
            const SizedBox(height: 8),
            Text(m.text),
            const SizedBox(height: 10),
            if (m.answered != null)
              Text(m.answered!, style: TextStyle(color: m.answered == 'Diizinkan' ? C.ok : C.bad))
            else
              Row(children: [
                Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: C.bad, minimumSize: const Size(0, 48)), onPressed: () => answer(m, 'n'), child: const Text('Tolak'))),
                const SizedBox(width: 10),
                Expanded(child: FilledButton(style: FilledButton.styleFrom(backgroundColor: C.ok, minimumSize: const Size(0, 48)), onPressed: () => answer(m, 'y'), child: const Text('Setujui'))),
              ]),
          ]),
        ),
      );
    }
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
        child: SelectableText(m.text, style: TextStyle(color: me ? Colors.white : C.text)),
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
            IconButton(tooltip: 'Riwayat', onPressed: history, icon: const Icon(Icons.history)),
          ]),
        ),
        Expanded(
          child: msgs.isEmpty
              ? const StateView(icon: Icons.forum_outlined, title: 'Mulai percakapan', detail: 'Tulis perintah, misalnya: ringkas penjualan minggu ini.')
              : ListView(controller: scroll, padding: const EdgeInsets.symmetric(horizontal: 16), children: [for (final m in msgs) bubble(m)]),
        ),
        if (working != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
                child: Row(children: [
                  const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: 12),
                  Expanded(child: Text(working!, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  TextButton.icon(onPressed: stop, icon: const Icon(Icons.stop_circle_outlined, color: C.bad), label: const Text('Stop', style: TextStyle(color: C.bad))),
                ]),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: Row(children: [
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
              child: IconButton(onPressed: task == null ? send : null, icon: const Icon(Icons.send_rounded, color: Colors.white), iconSize: 24, padding: const EdgeInsets.all(12)),
            ),
          ]),
        ),
      ]);
}
