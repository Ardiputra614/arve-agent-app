import 'package:material_ui/material_ui.dart';

import '../ui.dart';

/// Deretan topik di atas Chat (server dengan /topics). Tiap topik punya riwayat dan catatan pendek sendiri,
/// jadi hanya obrolan terbaru topik itu yang dikirim ke AI.
class TopicBar extends StatelessWidget {
  final List<Map> topics;

  /// Percakapan yang sedang dibuka; bila bukan topik, "Umum" yang terpilih.
  final int? current;
  final VoidCallback onGeneral, onAdd;
  final void Function(int) onOpen;
  final void Function(Map) onEdit, onDrop;

  const TopicBar({super.key, required this.topics, required this.current, required this.onGeneral, required this.onOpen,
      required this.onAdd, required this.onEdit, required this.onDrop});

  @override
  Widget build(BuildContext context) {
    final on = topics.where((t) => t['conversation_id'] == current).firstOrNull;
    Widget chip(Widget c) => Padding(padding: const EdgeInsets.only(right: 6), child: c);
    return Column(children: [
      SizedBox(
        height: 48,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
          chip(ChoiceChip(label: const Text('Umum'), selected: on == null, onSelected: (_) => onGeneral())),
          for (final t in topics)
            chip(ChoiceChip(label: Text('${t['name']}'), selected: t['conversation_id'] == current, onSelected: (_) => onOpen(t['conversation_id'] as int))),
          chip(ActionChip(avatar: const Icon(Icons.add, size: 16), label: const Text('Topik'), onPressed: onAdd)),
        ]),
      ),
      if (on != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 8, 2),
          child: Row(children: [
            Expanded(
              child: Text((on['note'] ?? '').toString().isEmpty ? 'Belum ada catatan topik' : 'Catatan: ${on['note']}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted, fontSize: 12)),
            ),
            IconButton(tooltip: 'Ubah topik', visualDensity: VisualDensity.compact, onPressed: () => onEdit(on), icon: const Icon(Icons.edit_outlined, size: 18, color: C.muted)),
            IconButton(tooltip: 'Lepas topik', visualDensity: VisualDensity.compact, onPressed: () => onDrop(on), icon: const Icon(Icons.label_off_outlined, size: 18, color: C.muted)),
          ]),
        ),
    ]);
  }
}

/// Isian nama dan catatan topik. Null bila dibatalkan atau nama kosong.
Future<({String name, String note})?> topicDialog(BuildContext context, {String name = '', String note = ''}) async {
  final n = TextEditingController(text: name), c = TextEditingController(text: note);
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      backgroundColor: C.elevated,
      title: Text(name.isEmpty ? 'Topik baru' : 'Ubah topik'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: n, maxLength: 40, autofocus: true, decoration: const InputDecoration(labelText: 'Nama', hintText: 'Toko')),
        TextField(controller: c, maxLength: 600, minLines: 2, maxLines: 5, decoration: const InputDecoration(labelText: 'Catatan pendek (opsional)', hintText: 'Hal yang harus selalu diingat di topik ini')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Simpan')),
      ],
    ),
  );
  if (ok != true || n.text.trim().isEmpty) return null;
  return (name: n.text.trim(), note: c.text.trim());
}
