import 'package:arve_agent_app/api.dart';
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
}
