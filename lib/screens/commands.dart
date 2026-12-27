import 'package:material_ui/material_ui.dart';

import '../ui.dart';

/// Perintah yang cocok dengan teks di kolom chat. Hanya selagi yang diketik masih nama perintahnya ("/", "/sta").
List<Map> matchCommands(List<Map> all, String text) {
  if (!text.startsWith('/') || text.contains(RegExp(r'\s'))) return const [];
  final q = text.toLowerCase();
  return [for (final c in all) if ('${c['command']}'.startsWith(q)) c];
}

/// Daftar perintah yang muncul di atas kolom chat saat mengetik "/", seperti di Telegram. Ketuk untuk mengisi.
class CommandMenu extends StatelessWidget {
  final TextEditingController input;
  final List<Map> commands;
  const CommandMenu({super.key, required this.input, required this.commands});

  void pick(Map c) {
    final text = '${c['command']}${'${c['args'] ?? ''}'.isEmpty ? '' : ' '}';
    input.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<TextEditingValue>(
        valueListenable: input,
        builder: (context, value, _) {
          final found = matchCommands(commands, value.text);
          // sudah lengkap tanpa argumen: tinggal kirim, daftarnya tidak perlu menutupi chat
          if (found.isEmpty || (found.length == 1 && value.text == found.first['command'])) return const SizedBox.shrink();
          return ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220),
            child: Card(
              margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(vertical: 4), children: [
                for (final c in found)
                  InkWell(
                    onTap: () => pick(c),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${c['command']} ${c['args'] ?? ''}'.trimRight(), style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text('${c['description'] ?? ''}', style: const TextStyle(color: C.muted, fontSize: 12)),
                      ]),
                    ),
                  ),
              ]),
            ),
          );
        },
      );
}
