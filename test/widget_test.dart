import 'dart:async';

import 'package:arve_agent_app/api.dart';
import 'package:arve_agent_app/files.dart';
import 'package:arve_agent_app/main.dart';
import 'package:arve_agent_app/markdown.dart';
import 'package:arve_agent_app/screens/commands.dart';
import 'package:arve_agent_app/screens/connections.dart';
import 'package:arve_agent_app/screens/more.dart';
import 'package:arve_agent_app/screens/router.dart';
import 'package:arve_agent_app/screens/skill_search.dart';
import 'package:arve_agent_app/screens/skills.dart';
import 'package:arve_agent_app/screens/task_card.dart';
import 'package:arve_agent_app/screens/tasks.dart';
import 'package:arve_agent_app/screens/topics.dart';
import 'package:arve_agent_app/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const commands = [
    {'command': '/status', 'args': '', 'description': 'versi dan model'},
    {'command': '/skills', 'args': '[cari|add]', 'description': 'kelola skill'},
  ];

  test('saran perintah hanya selagi nama perintahnya diketik', () {
    expect(matchCommands(commands, '/').length, 2);
    expect(matchCommands(commands, '/sk').single['command'], '/skills');
    expect(matchCommands(commands, '/skills cari'), isEmpty);
    expect(matchCommands(commands, 'halo /'), isEmpty);
    expect(matchCommands(commands, '/etc/hosts'), isEmpty);
  });

  testWidgets('mengetuk saran mengisi kolom chat', (tester) async {
    final input = TextEditingController();
    await tester.pumpWidget(MaterialApp(theme: arveTheme(), home: Scaffold(body: CommandMenu(input: input, commands: commands))));
    expect(find.text('/status'), findsNothing);
    input.text = '/s';
    await tester.pump();
    await tester.tap(find.text('/skills [cari|add]'));
    await tester.pump();
    expect(input.text, '/skills ');
    expect(find.text('/skills [cari|add]'), findsNothing);
  });

  test('keterangan penyedia di Router', () {
    expect(providerState({'keys': 2, 'ready': true}), '2 key');
    expect(providerState({'login': true, 'keys': 0}), 'login aktif');
    expect(providerState({'keys': 0, 'ready': false, 'login_command': 'arve gemini login'}), 'belum diisi · login di server: arve gemini login');
  });

  testWidgets('urutan model combo bisa dinaikkan dan dilepas', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: arveTheme(), home: const ComboEditScreen(name: 'kerja', members: ['deepseek', 'groq'])));
    await tester.tap(find.byTooltip('Naikkan').last);
    await tester.pump();
    expect(find.text('1. groq'), findsOneWidget);
    await tester.tap(find.byTooltip('Lepas').first);
    await tester.pump();
    expect(find.text('1. deepseek'), findsOneWidget);
    expect(find.text('1. groq'), findsNothing);
  });

  test('alamat server dirapikan', () {
    expect(Api.normalize('agent.contoh.com/'), 'https://agent.contoh.com');
    expect(Api.normalize('http://127.0.0.1:8090/api/v1'), 'http://127.0.0.1:8090');
    expect(Api.insecure('http://agent.contoh.com'), isTrue);
    expect(Api.insecure('http://127.0.0.1:8090'), isFalse);
    expect(Api.insecure('https://agent.contoh.com'), isFalse);
  });

  test('format angka dan status', () {
    expect(fmtNum(12500), '12.5K');
    expect(fmtNum(3), '3');
    expect(statusLabel['approval_required'], 'Butuh izin');
  });

  testWidgets('keadaan error offline punya tombol coba lagi', (tester) async {
    var tried = 0;
    await tester.pumpWidget(MaterialApp(theme: arveTheme(), home: Scaffold(body: StateView.error(ApiError(0, 'offline'), () => tried++))));
    expect(find.text('Sedang offline'), findsOneWidget);
    await tester.tap(find.text('Coba lagi'));
    expect(tried, 1);
  });

  testWidgets('data lama langsung tampil selagi dimuat ulang', (tester) async {
    final server = Completer<List>();
    await tester.pumpWidget(MaterialApp(
        theme: arveTheme(),
        home: Scaffold(
            body: Loader<List>(
                initial: const ['lama'],
                load: () => server.future,
                builder: (_, l, _) => ListView(children: [Text('${l.first}')])))));
    expect(find.text('lama'), findsOneWidget);
    server.complete(['baru']);
    await tester.pumpAndSettle();
    expect(find.text('baru'), findsOneWidget);
  });

  testWidgets('logo tergambar', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: arveTheme(), home: const Scaffold(body: Center(child: ArveLogo(size: 64)))));
    expect(find.byType(ArveLogo), findsOneWidget);
    expect(tester.getSize(find.byType(ArveLogo)), const Size(64, 64));
  });

  testWidgets('tambah koneksi selalu menampilkan pilihan walau server gagal', (tester) async {
    Api.instance.base = 'http://127.0.0.1:1';
    await tester.pumpWidget(MaterialApp(theme: arveTheme(), home: const AddConnectionScreen()));
    await tester.pumpAndSettle();
    for (final n in ['GitHub', 'Server MCP lain']) {
      expect(find.text(n), findsOneWidget);
    }
    for (final n in ['ARVEPoS', 'ARVEMART']) {
      expect(find.text(n), findsNothing);
    }
    await tester.tap(find.text('GitHub'));
    await tester.pump();
    expect(find.text('Sambungkan'), findsOneWidget);
  });

  test('server lama dikenali dari rute yang tidak ada', () {
    expect(serverTooOld(ApiError(404, 'rute tidak ada')), isTrue);
    expect(serverTooOld(ApiError(404, 'koneksi tidak ada')), isFalse);
    expect(serverTooOld(ApiError(0, 'offline')), isFalse);
  });

  testWidgets('login GitHub menampilkan kode untuk disalin', (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: arveTheme(),
        home: const Scaffold(body: GithubLoginDialog({'login_id': 'x', 'user_code': 'ABCD-1234', 'interval': 600}))));
    expect(find.text('ABCD-1234'), findsOneWidget);
    expect(find.text('Buka GitHub'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('lampiran tampil seperti WhatsApp dengan tombol Simpan', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: FileBubble({'id': 1, 'name': 'ARVEPoS-1.5.34.apk', 'kind': 'apk', 'size': 31457280, 'saved': false}))));
    expect(find.text('ARVEPoS-1.5.34.apk'), findsOneWidget);
    expect(find.text('30.0 MB · ketuk untuk buka'), findsOneWidget);
    expect(find.text('Simpan'), findsOneWidget);
    expect(fmtSize(2048), '2 KB');
  });

  testWidgets('tombol Perbarui hanya untuk skill yang punya sumber', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(MaterialApp(
        theme: arveTheme(),
        home: Scaffold(
            body: ListView(children: [
          SkillCard(const {'name': 'poster-sosmed', 'description': 'Poster', 'updatable': true}, busy: false, onUpdate: () => tapped++),
          SkillCard(const {'name': 'riset', 'description': 'Riset', 'updatable': false}, busy: false, onUpdate: () => tapped++),
        ]))));
    expect(find.text('Perbarui'), findsOneWidget);
    await tester.tap(find.text('Perbarui'));
    expect(tapped, 1);
  });

  testWidgets('hasil pencarian: sumber terlihat, yang terpasang tanpa tombol', (tester) async {
    var opened = 0;
    await tester.pumpWidget(MaterialApp(
        theme: arveTheme(),
        home: Scaffold(
            body: ListView(children: [
          SkillResultCard(const {'name': 'pdf', 'description': 'PDF', 'source': 'anthropics/skills/skills/pdf', 'installed': false}, onOpen: () => opened++),
          SkillResultCard(const {'name': 'riset', 'description': 'Riset', 'source': 'o/r', 'installed': true}, onOpen: () => opened++),
        ]))));
    expect(find.text('Sumber: anthropics/skills/skills/pdf'), findsOneWidget);
    expect(find.text('Sudah terpasang'), findsOneWidget);
    await tester.tap(find.text('Lihat & pasang'));
    expect(opened, 1);
  });

  testWidgets('pratinjau skill menampilkan sumber, skrip, peringatan, dan isi mentah', (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: arveTheme(),
        home: const Scaffold(
            body: SkillPreview({
          'name': 'pdf',
          'description': 'Olah PDF',
          'source': 'https://github.com/o/r/pdf',
          'files': [
            {'path': 'SKILL.md', 'size': 2048, 'script': false},
            {'path': 'isi.py', 'size': 1024, 'script': true},
          ],
          'warnings': ['Berisi 1 file skrip.'],
          'text': '**tebal** <!-- tersembunyi -->',
        }))));
    expect(find.text('Sumber: https://github.com/o/r/pdf'), findsOneWidget);
    expect(find.text('isi.py · 1 KB · skrip'), findsOneWidget);
    expect(find.text('Berisi 1 file skrip.'), findsOneWidget);
    expect(find.text('**tebal** <!-- tersembunyi -->'), findsOneWidget);
  });

  testWidgets('kolom cari ada di layar Skill', (tester) async {
    Api.instance.base = 'http://127.0.0.1:1';
    await tester.pumpWidget(MaterialApp(theme: arveTheme(), home: const SkillsScreen()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'laporan');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.byType(SkillResults), findsOneWidget);
    await tester.tap(find.byTooltip('Kembali ke skill terpasang'));
    await tester.pumpAndSettle();
    expect(find.byType(SkillResults), findsNothing);
  });

  test('markdown jadi teks bergaya, tanda bintang hilang', () {
    const base = TextStyle(fontSize: 14);
    final spans = markdownSpans('## Ringkasan\n**Penjualan** naik *10%*\n- pakai `arve update`\n[Panel](https://contoh.com)', base);
    final root = TextSpan(children: spans);
    expect(root.toPlainText(), 'Ringkasan\nPenjualan naik 10%\n•  pakai arve update\nPanel');
    final flat = <TextSpan>[];
    root.visitChildren((s) {
      if (s is TextSpan && s.text != null) flat.add(s);
      return true;
    });
    TextStyle? styleOf(String t) => flat.firstWhere((s) => s.text == t).style;
    expect(styleOf('Penjualan')?.fontWeight, FontWeight.w700);
    expect(styleOf('Ringkasan')?.fontWeight, FontWeight.w700);
    expect(styleOf('10%')?.fontStyle, FontStyle.italic);
    expect(styleOf('arve update')?.fontFamily, 'monospace');
    expect(styleOf('Panel')?.decoration, TextDecoration.underline);
  });

  test('bintang biasa dan nama_file tetap utuh', () {
    final t = TextSpan(children: markdownSpans('2 * 3 = 6, file nama_file_ku.py', const TextStyle())).toPlainText();
    expect(t, '2 * 3 = 6, file nama_file_ku.py');
  });

  testWidgets('jawaban agent tampil tanpa tanda bintang', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: MarkdownText('Halo **dunia**'))));
    expect(find.text('Halo dunia', findRichText: true), findsOneWidget);
    expect(find.textContaining('**', findRichText: true), findsNothing);
  });

  testWidgets('kartu tugas menunggu menampilkan pilihan jawaban', (tester) async {
    final picked = <String>[];
    var opened = 0;
    await tester.pumpWidget(MaterialApp(
        theme: arveTheme(),
        home: Scaffold(
            body: TaskCard(const {
          'id': 7,
          'title': '3 poster',
          'state': 'waiting',
          'question': {'text': 'Pakai gaya apa?', 'options': ['Gelap', 'Terang']},
        }, onOpen: () => opened++, onReply: (t) async {
          picked.add(t);
          return true;
        }, onAllow: (_) {}))));
    expect(find.text('Menunggu kamu'), findsOneWidget);
    await tester.tap(find.text('Gelap'));
    await tester.pump();
    await tester.tap(find.text('Terang'));
    expect(picked, ['Gelap']);
    await tester.tap(find.text('Jawab dengan kalimat sendiri'));
    expect(opened, 1);
  });

  testWidgets('kartu tugas berjalan menampilkan progres langkah', (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: arveTheme(),
        home: Scaffold(
            body: TaskCard(const {'id': 8, 'title': 'Riset', 'state': 'running', 'steps_total': 5, 'steps_done': 2, 'current': 'Menulis'},
                onOpen: () {}, onReply: (_) async => true, onAllow: (_) {}))));
    expect(find.text('Berjalan'), findsOneWidget);
    expect(find.text('2 dari 5 langkah'), findsOneWidget);
    expect(find.text('Buka obrolan tugas'), findsOneWidget);
  });

  test('tugas dikelompokkan: menunggu kamu, dikerjakan, selesai', () {
    expect([for (final s in ['review', 'approval_required', 'running', 'pending', 'completed', 'failed', 'cancelled']) taskGroup({'status': s})],
        [0, 0, 1, 1, 2, 2, 2]);
  });

  testWidgets('hanya dua tab: Chat dan Tugas, Setelan memuat sisanya', (tester) async {
    Api.instance.base = 'http://127.0.0.1:1';
    tester.view.physicalSize = const Size(360, 740); // ukuran HP kecil: luapan tata letak membuat tes gagal
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: arveTheme(), home: Shell(onLogout: () {})));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationDestination), findsNWidgets(2));
    await tester.tap(find.byTooltip('Setelan').first);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsHome), findsOneWidget);
    for (final n in ['Koneksi', 'Izin', 'Skill', 'File', 'Server dan akun']) {
      expect(find.text(n), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('deretan topik: Umum terpilih bila percakapan bukan topik, catatan tampil di topiknya', (tester) async {
    final opened = <int>[];
    var general = 0, added = 0;
    Widget bar(int? current) => MaterialApp(
        theme: arveTheme(),
        home: Scaffold(
            body: TopicBar(
                topics: const [{'conversation_id': 4, 'name': 'Toko', 'note': 'jual kopi'}],
                current: current,
                onGeneral: () => general++,
                onOpen: opened.add,
                onAdd: () => added++,
                onEdit: (_) {},
                onDrop: (_) {})));
    await tester.pumpWidget(bar(9));
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Umum')).selected, isTrue);
    expect(find.textContaining('jual kopi'), findsNothing);
    await tester.tap(find.text('Toko'));
    await tester.tap(find.text('Topik'));
    expect(opened, [4]);
    expect(added, 1);
    await tester.pumpWidget(bar(4));
    await tester.pump();
    expect(find.text('Catatan: jual kopi'), findsOneWidget);
    await tester.tap(find.text('Umum'));
    expect(general, 1);
  });
}
