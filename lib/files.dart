import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import 'api.dart';
import 'ui.dart';

/// Lampiran chat seperti WhatsApp: gelembung file, pratinjau gambar, buka/unduh, simpan ke Dokumen.
String fmtSize(dynamic n) {
  final b = (n ?? 0) as num;
  if (b < 1024) return '$b B';
  if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(0)} KB';
  return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
}

IconData fileIcon(Map f) => switch (f['kind']) {
      'image' => Icons.image_outlined,
      'pdf' => Icons.picture_as_pdf_outlined,
      'apk' => Icons.android,
      'office' => Icons.description_outlined,
      'text' => Icons.article_outlined,
      'zip' => Icons.folder_zip_outlined,
      _ => Icons.insert_drive_file_outlined,
    };

final _cache = <int, Uint8List>{};

Future<Uint8List> fileBytes(Map f) async {
  final id = f['id'] as int;
  final hit = _cache[id];
  if (hit != null) return hit;
  final b = await Api.instance.bytes('/files/$id/content');
  if (b.length < 8 * 1024 * 1024) {
    if (_cache.length > 40) _cache.remove(_cache.keys.first);
    _cache[id] = b;
  }
  return b;
}

/// Unduh ke folder aplikasi lalu buka dengan aplikasi yang cocok di HP.
Future<void> openFile(BuildContext context, Map f) async {
  try {
    final b = await fileBytes(f);
    final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/lampiran');
    await dir.create(recursive: true);
    final safe = (f['name'] ?? 'file').toString().replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final file = File('${dir.path}/${f['id']}-$safe');
    await file.writeAsBytes(b, flush: true);
    final r = await OpenFilex.open(file.path);
    if (r.type != ResultType.done && context.mounted) {
      toast(context, r.type == ResultType.noAppToOpen ? 'Tidak ada aplikasi untuk membuka file ini.' : r.message);
    }
  } catch (e) {
    if (context.mounted) toast(context, e.toString());
  }
}

Future<bool> setSaved(BuildContext context, Map f, bool saved) async {
  try {
    await Api.instance.patch('/files/${f['id']}', {'saved': saved});
    f['saved'] = saved;
    if (context.mounted) toast(context, saved ? 'Disimpan ke Dokumen. Tidak akan terhapus otomatis.' : 'Dilepas dari Dokumen.');
    return true;
  } catch (e) {
    if (context.mounted) toast(context, e.toString());
    return false;
  }
}

class RemoteImage extends StatelessWidget {
  final Map f;
  final double height;
  const RemoteImage(this.f, {super.key, this.height = 220});
  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
        future: fileBytes(f),
        builder: (context, s) {
          if (s.hasError) {
            return SizedBox(height: 60, child: Center(child: Text('Gambar tidak bisa dimuat', style: TextStyle(color: C.muted, fontSize: 12))));
          }
          if (!s.hasData) return SizedBox(height: height * .6, child: const Center(child: CircularProgressIndicator(strokeWidth: 2)));
          return GestureDetector(
            onTap: () => showDialog(
              context: context,
              builder: (_) => Dialog(
                insetPadding: const EdgeInsets.all(8),
                backgroundColor: Colors.black,
                child: InteractiveViewer(child: Image.memory(s.data!, fit: BoxFit.contain)),
              ),
            ),
            child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(s.data!, height: height, fit: BoxFit.cover)),
          );
        },
      );
}

/// Satu lampiran di dalam gelembung chat.
class FileBubble extends StatefulWidget {
  final Map f;
  final bool mine;
  const FileBubble(this.f, {super.key, this.mine = false});
  @override
  State<FileBubble> createState() => _FileBubbleState();
}

class _FileBubbleState extends State<FileBubble> {
  @override
  Widget build(BuildContext context) {
    final f = widget.f;
    final fg = widget.mine ? Colors.white : C.text;
    final sub = widget.mine ? Colors.white70 : C.muted;
    final saved = f['saved'] == true;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        if (f['kind'] == 'image')
          RemoteImage(f)
        else
          InkWell(
            onTap: () => openFile(context, f),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(fileIcon(f), color: fg, size: 30),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text((f['name'] ?? 'file').toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
                    Text('${fmtSize(f['size'])} · ketuk untuk buka', style: TextStyle(color: sub, fontSize: 12)),
                  ]),
                ),
              ]),
            ),
          ),
        if ((f['caption'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(f['caption'].toString(), style: TextStyle(color: fg))),
        Row(mainAxisSize: MainAxisSize.min, children: [
          if (f['kind'] == 'image')
            TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: sub, visualDensity: VisualDensity.compact),
                onPressed: () => openFile(context, f),
                icon: const Icon(Icons.open_in_new, size: 16),
                label: const Text('Buka')),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: saved ? C.ok : sub, visualDensity: VisualDensity.compact),
            onPressed: () async {
              if (await setSaved(context, f, !saved)) setState(() {});
            },
            icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border, size: 16),
            label: Text(saved ? 'Tersimpan' : 'Simpan'),
          ),
        ]),
      ]),
    );
  }
}

/// Halaman Dokumen: file yang disimpan dari chat. Tidak terhapus otomatis; agent bisa membacanya lagi.
class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({super.key});
  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  final key = GlobalKey<LoaderState<List>>();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Dokumen')),
        body: Loader<List>(
          key: key,
          load: () async => (await Api.instance.get('/files', {'saved': '1'}) as Map)['items'] as List,
          isEmpty: (l) => l.isEmpty,
          emptyText: 'Belum ada dokumen. Tekan Simpan pada lampiran di chat agar tersimpan di sini.',
          builder: (context, l, reload) => ListView(padding: const EdgeInsets.all(16), children: [
            const Text('Dokumen tersimpan tidak terhapus otomatis, dan agent bisa membacanya lagi kapan saja.',
                style: TextStyle(color: C.muted, fontSize: 12)),
            const SizedBox(height: 10),
            for (final f in l)
              Card(
                child: ListTile(
                  leading: f['kind'] == 'image'
                      ? SizedBox(width: 48, height: 48, child: RemoteImage(f as Map, height: 48))
                      : Icon(fileIcon(f as Map), color: C.accent),
                  title: Text((f['name'] ?? '-').toString(), maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text('${fmtSize(f['size'])} · ${fmtTs(f['saved_ts'] ?? f['created_ts'])} · ${f['origin'] == 'agent' ? 'dari agent' : 'kirimanmu'}',
                      style: const TextStyle(color: C.muted, fontSize: 12)),
                  onTap: () => openFile(context, f),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'lepas') {
                        if (await setSaved(context, f, false)) reload();
                      } else if (v == 'hapus') {
                        if (!await confirmDialog(context, 'Hapus dokumen?', '${f['name']} dihapus dari server.', ok: 'Hapus', danger: true)) return;
                        try {
                          await Api.instance.delete('/files/${f['id']}');
                          reload();
                        } catch (e) {
                          if (context.mounted) toast(context, e.toString());
                        }
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'lepas', child: Text('Lepas dari Dokumen')),
                      PopupMenuItem(value: 'hapus', child: Text('Hapus')),
                    ],
                  ),
                ),
              ),
          ]),
        ),
      );
}
