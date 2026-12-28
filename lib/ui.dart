import 'package:material_ui/material_ui.dart';

import 'api.dart';

/// Warna sesuai spesifikasi 13.1 dan mockup v1.
class C {
  static const bg = Color(0xFF0A0E1A);
  static const surface = Color(0xFF111827);
  static const elevated = Color(0xFF1A2236);
  static const border = Color(0xFF25304A);
  static const text = Color(0xFFF4F7FB);
  static const muted = Color(0xFF9AA8B8);
  static const accent = Color(0xFF3B82F6);
  static const accent2 = Color(0xFF8B5CF6);
  static const ok = Color(0xFF22C55E);
  static const warn = Color(0xFFF59E0B);
  static const bad = Color(0xFFEF4444);
  static const gradient = LinearGradient(colors: [accent, accent2]);
}

ThemeData arveTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: C.bg,
    colorScheme: const ColorScheme.dark(
      primary: C.accent,
      secondary: C.accent2,
      surface: C.surface,
      error: C.bad,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: C.bg,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: C.text,
      ),
    ),
    cardTheme: CardThemeData(
      color: C.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: C.border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.elevated,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      hintStyle: const TextStyle(color: C.muted),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: C.surface,
      indicatorColor: Color(0x333B82F6),
      height: 68,
    ),
    dividerColor: C.border,
    textTheme: base.textTheme.apply(bodyColor: C.text, displayColor: C.text),
  );
}

String fmtTs(dynamic ts) {
  if (ts == null) return '-';
  final d = DateTime.fromMillisecondsSinceEpoch(((ts as num) * 1000).round());
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'baru saja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} mnt lalu';
  if (diff.inHours < 24) return '${diff.inHours} jam lalu';
  return '${d.day}/${d.month} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

String fmtNum(dynamic n) {
  final v = (n ?? 0) as num;
  if (v >= 1e6) return '${(v / 1e6).toStringAsFixed(1)}M';
  if (v >= 1e3) return '${(v / 1e3).toStringAsFixed(1)}K';
  return v.toStringAsFixed(0);
}

const statusLabel = {
  'pending': 'Menunggu',
  'planning': 'Merencanakan',
  'running': 'Berjalan',
  'review': 'Ditinjau',
  'completed': 'Selesai',
  'approval_required': 'Butuh izin',
  'failed': 'Gagal',
  'cancelled': 'Dibatalkan',
  'approved': 'Disetujui',
  'rejected': 'Ditolak',
  'expired': 'Kedaluwarsa',
};

Color statusColor(String? s) => switch (s) {
  'completed' || 'approved' => C.ok,
  'failed' || 'rejected' || 'cancelled' => C.bad,
  'running' || 'planning' => C.accent,
  _ => C.warn,
};

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  const Pill(this.text, this.color, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .15),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      text,
      style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );
}

class StatusPill extends StatelessWidget {
  final String? status;
  const StatusPill(this.status, {super.key});
  @override
  Widget build(BuildContext context) =>
      Pill(statusLabel[status] ?? status ?? '-', statusColor(status));
}

class GradientButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  const GradientButton(this.label, {super.key, this.icon, this.onPressed});
  @override
  Widget build(BuildContext context) => Opacity(
    opacity: onPressed == null ? .5 : 1,
    child: Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: C.gradient,
          borderRadius: BorderRadius.circular(14),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onPressed,
          child: SizedBox(
            height: 50,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, color: Colors.white, size: 20),
                  const SizedBox(width: 8),
                ],
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Keadaan layar: loading, kosong, error (offline / izin ditolak / lainnya), selalu dengan tombol coba lagi.
class StateView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? detail;
  final VoidCallback? onRetry;
  const StateView({
    super.key,
    required this.icon,
    required this.title,
    this.detail,
    this.onRetry,
  });

  factory StateView.error(Object e, VoidCallback retry) {
    final a = e is ApiError ? e : ApiError(-1, e.toString());
    if (a.offline) {
      return StateView(
        icon: Icons.wifi_off_rounded,
        title: 'Sedang offline',
        detail: a.message,
        onRetry: retry,
      );
    }
    if (a.forbidden || a.unauthorized) {
      return StateView(
        icon: Icons.lock_outline_rounded,
        title: 'Akses ditolak',
        detail: a.message,
        onRetry: retry,
      );
    }
    return StateView(
      icon: Icons.error_outline_rounded,
      title: 'Terjadi kesalahan',
      detail: a.message,
      onRetry: retry,
    );
  }

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: C.muted),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            textAlign: TextAlign.center,
          ),
          if (detail != null) ...[
            const SizedBox(height: 6),
            Text(
              detail!,
              style: const TextStyle(color: C.muted),
              textAlign: TextAlign.center,
            ),
          ],
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba lagi'),
            ),
          ],
        ],
      ),
    ),
  );
}

/// Memuat data dengan keadaan loading/kosong/error dan tarik-untuk-memuat-ulang.
class Loader<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext, T, Future<void> Function()) builder;
  final bool Function(T)? isEmpty;
  final String emptyText;

  /// Data dari pemuatan sebelumnya: langsung tampil selagi diambil ulang.
  final T? initial;
  const Loader({
    super.key,
    this.initial,
    required this.load,
    required this.builder,
    this.isEmpty,
    this.emptyText = 'Belum ada data.',
  });
  @override
  State<Loader<T>> createState() => LoaderState<T>();
}

class LoaderState<T> extends State<Loader<T>> {
  T? data;
  Object? error;
  bool busy = true;

  @override
  void initState() {
    super.initState();
    data = widget.initial;
    reload();
  }

  Future<void> reload() async {
    setState(() => busy = data == null);
    try {
      final d = await widget.load();
      if (mounted) {
        setState(() {
          data = d;
          error = null;
          busy = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e;
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (busy) return const Center(child: CircularProgressIndicator());
    if (error != null && data == null) return StateView.error(error!, reload);
    final d = data as T;
    if (widget.isEmpty?.call(d) ?? false) {
      return RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          children: [
            const SizedBox(height: 120),
            StateView(
              icon: Icons.inbox_outlined,
              title: widget.emptyText,
              onRetry: reload,
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: reload,
      child: widget.builder(context, d, reload),
    );
  }
}

class StatCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;
  const StatCard(
    this.icon,
    this.value,
    this.label, {
    super.key,
    this.color = C.accent,
  });
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          Text(label, style: const TextStyle(color: C.muted, fontSize: 12)),
        ],
      ),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Grafik batang sederhana tanpa paket tambahan.
class Bars extends StatelessWidget {
  final List<num> values;
  final double height;
  const Bars(this.values, {super.key, this.height = 90});
  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(
          child: Text('Belum ada pemakaian.', style: TextStyle(color: C.muted)),
        ),
      );
    }
    final mx = values.reduce((a, b) => a > b ? a : b).toDouble();
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final v in values)
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                height: mx == 0
                    ? 1
                    : (height * v / mx).clamp(1, height).toDouble(),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [C.accent, C.accent2],
                  ),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

void toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
    .showSnackBar(
      // margin bawah: pesan tidak menutupi kolom ketik dan tombol kirim di Chat
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating, margin: const EdgeInsets.fromLTRB(12, 0, 12, 76)),
    );

Future<bool> confirmDialog(
  BuildContext context,
  String title,
  String body, {
  String ok = 'Ya',
  bool danger = false,
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: C.elevated,
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: danger ? C.bad : C.accent,
          ),
          onPressed: () => Navigator.pop(c, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Logo ARVE Agent: huruf A bergradien dengan titik inti (sama dengan ikon aplikasi).
class ArveLogo extends StatelessWidget {
  final double size;
  final bool background;
  const ArveLogo({super.key, this.size = 48, this.background = true});
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _LogoPainter(background)),
  );
}

class _LogoPainter extends CustomPainter {
  final bool background;
  _LogoPainter(this.background);
  @override
  void paint(Canvas canvas, Size s) {
    final u = s.width / 100;
    Offset p(double x, double y) => Offset(x * u, y * u);
    if (background) {
      final r = RRect.fromRectAndRadius(
        Offset.zero & s,
        Radius.circular(22 * u),
      );
      canvas.drawRRect(r, Paint()..color = C.bg);
      canvas.drawRRect(
        r.deflate(0.6 * u),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 * u
          ..color = C.border,
      );
    }
    final path = Path()
      ..moveTo(28 * u, 78 * u)
      ..lineTo(50 * u, 22 * u)
      ..lineTo(72 * u, 78 * u);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9.5 * u
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = const LinearGradient(colors: [C.accent, C.accent2])
            .createShader(Rect.fromPoints(p(28, 78), p(72, 22))),
    );
    // Tanda prompt ">_" menggantikan palang huruf A.
    final prompt = Path()
      ..moveTo(43 * u, 51 * u)
      ..lineTo(51 * u, 57 * u)
      ..lineTo(43 * u, 63 * u)
      ..moveTo(54 * u, 65 * u)
      ..lineTo(59 * u, 65 * u);
    canvas.drawPath(
      prompt,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5 * u
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFF1F5FF),
    );
  }

  @override
  bool shouldRepaint(covariant _LogoPainter old) =>
      old.background != background;
}
