import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';

class LoginScreen extends StatefulWidget {
  final VoidCallback onDone;
  const LoginScreen({super.key, required this.onDone});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final server = TextEditingController(text: Api.instance.base);
  final pw = TextEditingController();
  bool busy = false, hide = true;
  String? err;

  Future<void> submit() async {
    if (server.text.trim().isEmpty || pw.text.isEmpty) {
      setState(() => err = 'Isi alamat server dan password panel.');
      return;
    }
    setState(() {
      busy = true;
      err = null;
    });
    try {
      await Api.instance.login(server.text, pw.text, 'Aplikasi Android');
      widget.onDone();
    } catch (e) {
      setState(() => err = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final warn = Api.insecure(Api.normalize(server.text));
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(24), children: [
          const SizedBox(height: 48),
          Center(
            child: ShaderMask(
              shaderCallback: (r) => C.gradient.createShader(r),
              child: const Icon(Icons.change_history_rounded, size: 84, color: Colors.white),
            ),
          ),
          const SizedBox(height: 12),
          const Center(child: Text('ARVE AGENT', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: 1))),
          const Center(child: Text('Masuk ke agent milikmu', style: TextStyle(color: C.muted))),
          const SizedBox(height: 36),
          TextField(
            controller: server,
            keyboardType: TextInputType.url,
            autocorrect: false,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Alamat server', hintText: 'https://agent.domainmu.com', prefixIcon: Icon(Icons.dns_outlined)),
          ),
          if (warn)
            const Padding(
              padding: EdgeInsets.only(top: 6, left: 4),
              child: Text('Alamat ini tidak memakai HTTPS. Password dan token bisa disadap di jaringan.', style: TextStyle(color: C.warn, fontSize: 12)),
            ),
          const SizedBox(height: 14),
          TextField(
            controller: pw,
            obscureText: hide,
            onSubmitted: (_) => submit(),
            decoration: InputDecoration(
              labelText: 'Password panel',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(icon: Icon(hide ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => hide = !hide)),
            ),
          ),
          if (err != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(err!, style: const TextStyle(color: C.bad))),
          const SizedBox(height: 24),
          GradientButton(busy ? 'Masuk…' : 'Masuk', icon: Icons.login, onPressed: busy ? null : submit),
          const SizedBox(height: 18),
          const Text('Server adalah alamat admin panel ARVE Agent (ARVE_PANEL_PASSWORD harus diisi). Token disimpan terenkripsi di HP ini dan berlaku 30 hari.',
              style: TextStyle(color: C.muted, fontSize: 12), textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}
