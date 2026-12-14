import 'package:arve_agent_app/api.dart';
import 'package:arve_agent_app/files.dart';
import 'package:arve_agent_app/screens/connections.dart';
import 'package:arve_agent_app/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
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
}
