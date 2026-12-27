import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';
import 'connections.dart' show OldServerNotice, serverTooOld;

const skillEditTooOldText = 'Server ARVE Agent masih versi lama dan belum bisa membuka isi skill dari aplikasi. Jalankan "sudo arve update" di server, lalu coba lagi.';

/// Isi SKILL.md satu skill: dibaca dan disimpan lewat server. Skill milik proyek hanya bisa dilihat.
class SkillEditScreen extends StatefulWidget {
  final String name;
  const SkillEditScreen(this.name, {super.key});
  @override
  State<SkillEditScreen> createState() => _SkillEditScreenState();
}

class _SkillEditScreenState extends State<SkillEditScreen> {
  final field = TextEditingController();
  String saved = '';
  bool editable = false, loading = true, saving = false, old = false;
  Object? error;

  bool get dirty => editable && field.text != saved;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final r = await Api.instance.get('/skills/${widget.name}') as Map;
      if (!mounted) return;
      saved = (r['text'] ?? '').toString();
      field.text = saved;
      setState(() {
        editable = r['editable'] == true;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        old = serverTooOld(e);
        error = e;
        loading = false;
      });
    }
  }

  Future<void> save() async {
    setState(() => saving = true);
    try {
      final text = field.text;
      await Api.instance.patch('/skills/${widget.name}', {'text': text});
      if (!mounted) return;
      saved = text;
      toast(context, 'Skill disimpan');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
    if (mounted) setState(() => saving = false);
  }

  Future<void> leave() async {
    if (await confirmDialog(context, 'Buang perubahan?', 'Suntinganmu belum disimpan.', ok: 'Buang') && mounted) {
      saved = field.text;
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<TextEditingValue>(
        valueListenable: field,
        builder: (context, _, _) => PopScope(
          canPop: !dirty,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) leave();
          },
          child: Scaffold(
            appBar: AppBar(title: Text(widget.name), actions: [
              if (editable)
                saving
                    ? const Padding(padding: EdgeInsets.all(16), child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)))
                    : TextButton(onPressed: dirty ? save : null, child: const Text('Simpan')),
            ]),
            body: body(),
          ),
        ),
      );

  Widget body() {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (old) return const Padding(padding: EdgeInsets.all(16), child: OldServerNotice(text: skillEditTooOldText));
    if (error != null) return StateView.error(error!, load);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!editable)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('Skill milik proyek: hanya bisa dilihat di sini.', style: TextStyle(color: C.muted, fontSize: 12)),
          ),
        Expanded(
          child: TextField(
            controller: field,
            readOnly: !editable || saving,
            expands: true,
            maxLines: null,
            minLines: null,
            textAlignVertical: TextAlignVertical.top,
            keyboardType: TextInputType.multiline,
            autocorrect: false,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            decoration: const InputDecoration(contentPadding: EdgeInsets.all(12)),
          ),
        ),
      ]),
    );
  }
}
