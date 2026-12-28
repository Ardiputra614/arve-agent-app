import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../files.dart';
import '../markdown.dart';
import '../ui.dart';
import 'tasks.dart';

/// Label dan warna status kartu tugas.
(String, Color) cardStatus(String? state) => switch (state) {
  'running' => ('Berjalan', C.accent),
  'queued' => ('Antre', C.muted),
  'waiting' => ('Menunggu kamu', C.warn),
  'approval' => ('Butuh izin', C.warn),
  'done' => ('Selesai', C.ok),
  'failed' => ('Gagal', C.bad),
  'cancelled' => ('Dibatalkan', C.bad),
  _ => (state ?? '-', C.muted),
};

bool cardNeedsYou(Map c) => c['state'] == 'waiting' || c['state'] == 'approval';
bool cardFinished(Map c) => const ['done', 'failed', 'cancelled'].contains(c['state']);

String answerLabel(String ok) =>
    ok == 'n' ? 'Ditolak' : ok == 'r' ? 'Diizinkan, aturan disimpan' : ok == 'a' ? 'Diizinkan + file 10 menit' : 'Diizinkan';

/// Isi permintaan izin: Tolak / Izinkan, plus "Selalu izinkan" bila tindakannya bukan batas keras.
class AskBody extends StatelessWidget {
  final Map data;
  final String? answered;
  final void Function(String) onAnswer;
  const AskBody(this.data, this.onAnswer, {super.key, this.answered});

  @override
  Widget build(BuildContext context) {
    final pattern = data['rule_pattern'] as String?;
    final hard = data['hard_limit'] as String?;
    final reason = (data['reason'] ?? '').toString();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      const Row(children: [Icon(Icons.shield_outlined, color: C.warn), SizedBox(width: 8), Text('Butuh izinmu', style: TextStyle(fontWeight: FontWeight.w600))]),
      if (hard != null) ...[
        const SizedBox(height: 6),
        Row(children: [const Icon(Icons.lock_outline, color: C.bad, size: 16), const SizedBox(width: 6), Expanded(child: Text('Batas keras: $hard. Selalu ditanya.', style: const TextStyle(color: C.bad, fontSize: 12)))]),
      ] else if (reason.startsWith('aturan')) ...[
        const SizedBox(height: 6),
        Text(reason, style: const TextStyle(color: C.muted, fontSize: 12)),
      ],
      const SizedBox(height: 8),
      Text((data['what'] ?? '').toString()),
      const SizedBox(height: 10),
      if (answered != null)
        Text(answered!, style: TextStyle(color: answered == 'Ditolak' ? C.bad : C.ok))
      else ...[
        Row(children: [
          Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: C.bad, minimumSize: const Size(0, 48)), onPressed: () => onAnswer('n'), child: const Text('Tolak'))),
          const SizedBox(width: 10),
          Expanded(child: FilledButton(style: FilledButton.styleFrom(backgroundColor: C.ok, minimumSize: const Size(0, 48)), onPressed: () => onAnswer('y'), child: const Text('Izinkan'))),
        ]),
        if (data['file_grant'] == true)
          TextButton(onPressed: () => onAnswer('a'), child: const Text('Izinkan + tulis file 10 menit')),
        if (pattern != null)
          TextButton.icon(
            onPressed: () => onAnswer('r'),
            icon: const Icon(Icons.done_all, size: 18),
            label: Text('Selalu izinkan $pattern', overflow: TextOverflow.ellipsis),
          ),
      ],
    ]);
  }
}

class AskCard extends StatelessWidget {
  final Map data;
  final String? answered;
  final void Function(String) onAnswer;
  const AskCard(this.data, this.onAnswer, {super.key, this.answered});

  @override
  Widget build(BuildContext context) => Card(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: C.warn)),
    child: Padding(padding: const EdgeInsets.all(14), child: AskBody(data, onAnswer, answered: answered)),
  );
}

/// Tombol pilihan jawaban. Terkunci setelah ditekan supaya tidak terkirim dua kali.
class QuestionOptions extends StatefulWidget {
  final List options;
  final Future<bool> Function(String) onPick;
  const QuestionOptions(this.options, this.onPick, {super.key});
  @override
  State<QuestionOptions> createState() => _QuestionOptionsState();
}

class _QuestionOptionsState extends State<QuestionOptions> {
  String? picked;

  Future<void> pick(String o) async {
    setState(() => picked = o);
    final ok = await widget.onPick(o);
    if (!ok && mounted) setState(() => picked = null);
  }

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
    for (final (i, o) in widget.options.indexed)
      i == 0
          ? FilledButton(onPressed: picked == null ? () => pick(o.toString()) : null, child: Text(o.toString()))
          : OutlinedButton(onPressed: picked == null ? () => pick(o.toString()) : null, child: Text(o.toString())),
  ]);
}

/// Kartu satu tugas di chat: status, progres, pertanyaan atau izin, dan pintu ke obrolan tugasnya.
class TaskCard extends StatelessWidget {
  final Map card;
  final VoidCallback onOpen;
  final Future<bool> Function(String) onReply;
  final void Function(String) onAllow;
  const TaskCard(this.card, {super.key, required this.onOpen, required this.onReply, required this.onAllow});

  @override
  Widget build(BuildContext context) {
    final state = card['state'] as String?;
    final (label, color) = cardStatus(state);
    final total = (card['steps_total'] ?? 0) as int;
    final done = (card['steps_done'] ?? 0) as int;
    final current = (card['current'] ?? '').toString();
    final summary = (card['summary'] ?? '').toString();
    final question = state == 'waiting' ? card['question'] as Map? : null;
    final ask = card['ask'] as Map?;
    final footer = state == 'waiting'
        ? 'Jawab dengan kalimat sendiri'
        : state == 'done'
        ? 'Lihat hasil'
        : cardFinished(card)
        ? 'Lihat rincian'
        : 'Buka obrolan tugas';
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: cardNeedsYou(card) ? C.warn : C.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text((card['title'] ?? '-').toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
              const SizedBox(width: 8),
              Pill(label, color),
            ]),
            if (state == 'running' || state == 'queued') ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(value: total > 0 ? done / total : (state == 'queued' ? 0.0 : null), minHeight: 5),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(child: Text(state == 'queued' ? 'Menunggu giliran' : (current.isEmpty ? 'Sedang bekerja…' : current), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted, fontSize: 12))),
                if (total > 0) Text('$done dari $total langkah', style: const TextStyle(color: C.muted, fontSize: 12)),
              ]),
            ],
            if (question != null) ...[
              const SizedBox(height: 8),
              Text((question['text'] ?? '').toString()),
              if ((question['options'] as List? ?? []).isNotEmpty) ...[
                const SizedBox(height: 10),
                QuestionOptions(question['options'] as List, onReply, key: ValueKey('${card['id']}-${question['text']}')),
              ],
            ],
            if (ask != null) ...[const SizedBox(height: 10), AskBody(ask, onAllow)],
            if (cardFinished(card) && summary.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(summary, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted, fontSize: 12)),
            ],
          ]),
        ),
        const Divider(height: 1),
        InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              Expanded(child: Text(footer, style: const TextStyle(color: C.accent, fontWeight: FontWeight.w600, fontSize: 13))),
              const Icon(Icons.chevron_right, color: C.accent, size: 18),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Gelembung pesan, sama di chat utama dan obrolan tugas.
class MessageBubble extends StatelessWidget {
  final bool me;
  final String text;
  final List<Map> files;
  const MessageBubble({super.key, required this.me, required this.text, this.files = const []});

  @override
  Widget build(BuildContext context) => Align(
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
        for (final f in files) FileBubble(f, mine: me),
        if (text.isNotEmpty)
          me ? SelectableText(text, style: const TextStyle(color: Colors.white)) : MarkdownText(text, style: const TextStyle(color: C.text)),
      ]),
    ),
  );
}

/// Obrolan satu tugas (server 2.17.0+): langkah, pesan, jawaban, dan arahan.
class TaskThread extends StatefulWidget {
  final int id;
  const TaskThread(this.id, {super.key});
  @override
  State<TaskThread> createState() => _TaskThreadState();
}

class _TaskThreadState extends State<TaskThread> {
  /// Obrolan tugas yang sudah pernah dibuka, supaya langsung tampil saat dibuka lagi.
  static final _seen = <String, Map>{};
  String get _key => '${Api.instance.token}/${widget.id}';

  /// Sudah pernah dijawab server sejak layar ini dibuka.
  bool fresh = false;
  final input = TextEditingController();
  final scroll = ScrollController();
  Map? task;
  Object? error;
  Timer? timer;
  bool sending = false, loading = false;
  String seen = '';

  @override
  void initState() {
    super.initState();
    task = _seen[_key];
    if (task != null) jumpToEnd();
    load();
    timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (task != null && !cardFinished(task!)) load();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void jumpToEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
      });

  Future<void> load() async {
    if (loading) return;
    loading = true;
    try {
      final t = await Api.instance.get('/background/${widget.id}') as Map;
      if (!mounted) return;
      final now = '${(t['messages'] as List? ?? []).length}-${t['state']}';
      fresh = true;
      _seen[_key] = t;
      setState(() {
        task = t;
        error = null;
      });
      if (now != seen) {
        seen = now;
        jumpToEnd();
      }
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.code == 404 && !fresh) {
        _seen.remove(_key);
        // server lama, atau bukan tugas latar belakang: tampilkan detail tugas biasa
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => TaskDetail(widget.id)));
      } else if (task == null) {
        setState(() => error = e);
      }
    } catch (e) {
      if (mounted && task == null) setState(() => error = e);
    } finally {
      loading = false;
    }
  }

  Future<bool> reply(String text) async {
    try {
      await Api.instance.post('/background/${widget.id}/message', {'text': text});
      await load();
      return true;
    } catch (e) {
      if (mounted) toast(context, e.toString());
      return false;
    }
  }

  Future<void> send() async {
    final t = input.text.trim();
    if (t.isEmpty || sending) return;
    setState(() => sending = true);
    if (await reply(t)) input.clear();
    if (mounted) setState(() => sending = false);
  }

  Future<void> allow(Map ask, String ok) async {
    try {
      await Api.instance.post('/chat/${ask['task_id']}/confirm', {'id': ask['id'], 'ok': ok});
      if (mounted) toast(context, answerLabel(ok));
      await load();
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  Future<void> stop() async {
    if (!await confirmDialog(context, 'Hentikan tugas #${widget.id}?', (task?['title'] ?? '-').toString(), ok: 'Hentikan', danger: true)) return;
    try {
      await Api.instance.post('/background/${widget.id}/cancel', {'reason': 'dihentikan dari aplikasi'});
      await load();
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  Widget stepRow(Map s) {
    final state = s['state'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        Icon(
          state == 'done' ? Icons.check_circle : Icons.radio_button_unchecked,
          size: 18,
          color: state == 'done' ? C.ok : state == 'now' ? C.warn : C.muted,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            (s['text'] ?? '').toString(),
            style: TextStyle(color: state == 'now' ? C.text : C.muted, fontWeight: state == 'now' ? FontWeight.w600 : null, fontSize: 13),
          ),
        ),
      ]),
    );
  }

  Widget body(Map t) {
    final steps = t['steps'] as List? ?? [];
    final state = t['state'] as String?;
    final question = state == 'waiting' ? t['question'] as Map? : null;
    final options = question?['options'] as List? ?? [];
    final ask = t['ask'] as Map?;
    final detail = (t['detail'] ?? '').toString();
    return ListView(controller: scroll, padding: const EdgeInsets.all(16), children: [
      if (detail.isNotEmpty)
        Card(
          child: ExpansionTile(
            shape: const Border(),
            title: const Text('Permintaan', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [Align(alignment: Alignment.centerLeft, child: SelectableText(detail, style: const TextStyle(color: C.muted, fontSize: 13)))],
          ),
        ),
      if (steps.isNotEmpty) ...[
        const SizedBox(height: 8),
        Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [for (final s in steps) stepRow(s as Map)]))),
      ],
      const SizedBox(height: 8),
      for (final m in (t['messages'] as List? ?? []))
        MessageBubble(
          me: (m as Map)['role'] == 'user',
          text: (m['content'] ?? '').toString(),
          files: [for (final f in ((m['meta'] as Map?)?['files'] as List? ?? [])) f as Map],
        ),
      if (options.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: QuestionOptions(options, reply, key: ValueKey('${widget.id}-${question?['text']}')),
        ),
      if (ask != null) AskCard(ask, (ok) => allow(ask, ok)),
      if (state == 'running' || state == 'queued')
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                state == 'queued' ? 'Menunggu giliran…' : 'Sedang bekerja… ${t['current'] ?? ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: C.muted, fontSize: 12),
              ),
            ),
          ]),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final t = task;
    final (label, color) = cardStatus(t?['state'] as String?);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text((t?['title'] ?? 'Tugas #${widget.id}').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          Text('Obrolan tugas #${widget.id}', style: const TextStyle(color: C.muted, fontSize: 12, fontWeight: FontWeight.w400)),
        ]),
        actions: [
          if (t != null) Center(child: Pill(label, color)),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'stop') {
                await stop();
              } else {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => TaskDetail(widget.id)));
                await load();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'detail', child: Text('Detail tugas')),
              if (t != null && !cardFinished(t)) const PopupMenuItem(value: 'stop', child: Text('Hentikan tugas')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: t == null
            ? (error == null ? const Center(child: CircularProgressIndicator()) : StateView.error(error!, load))
            : Column(children: [
                Expanded(child: body(t)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                  child: Row(children: [
                    Expanded(
                      child: TextField(
                        controller: input,
                        minLines: 1,
                        maxLines: 5,
                        textInputAction: TextInputAction.newline,
                        decoration: const InputDecoration(
                          hintText: 'Tulis untuk tugas ini…',
                          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
              ]),
      ),
    );
  }
}
