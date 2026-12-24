import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const bg = Color(0xFF030C18), card = Color(0xFF0A1C33), cyan = Color(0xFF25B9C9);
SupabaseClient get sb => Supabase.instance.client;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: 'https://utwdkozfyljqoewapvmb.supabase.co',
    anonKey: 'sb_publishable_lTuGVRtYTkbM68ucDWbjQQ_fk6ALuYL',
  );
  runApp(MaterialApp(
    title: 'Ini Abadi Play Box',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: cyan, brightness: Brightness.dark, surface: bg),
      scaffoldBackgroundColor: bg,
      cardTheme: const CardThemeData(color: card),
    ),
    home: StreamBuilder<AuthState>(
      stream: sb.auth.onAuthStateChange,
      builder: (_, __) => sb.auth.currentSession == null ? const Login() : const Utama(),
    ),
  ));
}

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final email = TextEditingController(), sandi = TextEditingController();
  String pesan = '';
  bool sibuk = false;

  Future<void> masuk() async {
    setState(() { sibuk = true; pesan = ''; });
    try {
      await sb.auth.signInWithPassword(email: email.text.trim(), password: sandi.text);
    } on AuthException {
      pesan = 'Gagal masuk. Periksa email, password, dan internet.';
    } catch (_) {
      pesan = 'Tidak bisa terhubung. Periksa internet.';
    }
    if (mounted) setState(() => sibuk = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
            ClipOval(child: Image.asset('assets/logo.png', width: 140, height: 140)),
            const SizedBox(height: 24),
            TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
            TextField(controller: sandi, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
            const SizedBox(height: 16),
            FilledButton(onPressed: sibuk ? null : masuk, child: Text(sibuk ? 'Memverifikasi…' : 'Masuk')),
            Text(pesan, textAlign: TextAlign.center),
          ]),
        ),
      );
}

class Utama extends StatefulWidget {
  const Utama({super.key});
  @override
  State<Utama> createState() => _UtamaState();
}

class _UtamaState extends State<Utama> {
  static const menu = ['Home', 'Harian', 'Bulanan', 'Unit', 'Keuangan', 'Pengaturan'];
  int pilih = 0;
  List<Map<String, dynamic>> sewa = [], unit = [];
  String status = 'Memuat data…';
  late final Timer detik, segar;

  @override
  void initState() {
    super.initState();
    muat();
    detik = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
    segar = Timer.periodic(const Duration(seconds: 60), (_) => muat());
  }

  @override
  void dispose() {
    detik.cancel();
    segar.cancel();
    super.dispose();
  }

  // ambil bertahap supaya tidak terpotong di 1.000 baris
  Future<void> muat() async {
    try {
      final semua = <Map<String, dynamic>>[];
      for (var dari = 0;; dari += 1000) {
        final r = await sb.from('kv_store').select('path, isi').order('path').range(dari, dari + 999);
        semua.addAll(r);
        if (r.length < 1000) break;
      }
      List<Map<String, dynamic>> ambil(String p) => [
            for (final r in semua)
              if ((r['path'] as String).startsWith('$p/'))
                {...Map<String, dynamic>.from(r['isi'] as Map), 'id': (r['path'] as String).substring(p.length + 1)}
          ];
      sewa = ambil('sewa');
      unit = ambil('unit').where((u) => u['ada'] == true).toList()
        ..sort((a, b) => '${a['nama']}'.compareTo('${b['nama']}'));
      status = '';
    } catch (_) {
      status = 'Data gagal dimuat. Tarik ke bawah untuk mencoba lagi.';
    }
    if (mounted) setState(() {});
  }

  String rp(num n) => 'Rp${n.round().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.')}';
  num total(Iterable<Map> a) => a.fold<num>(0, (n, r) => n + ((r['total'] as num?) ?? 0));

  String sisa(num akhir) {
    var s = (akhir.toInt() - DateTime.now().millisecondsSinceEpoch) ~/ 1000;
    final label = s > 0 ? 'Sisa' : 'Lewat';
    s = s.abs();
    String d(int v) => v.toString().padLeft(2, '0');
    return '$label ${d(s ~/ 3600)}:${d(s % 3600 ~/ 60)}:${d(s % 60)}';
  }

  Widget judul(String t) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 6),
      child: Text(t, style: Theme.of(context).textTheme.titleMedium));
  Widget baris(String a, String b, [String? c]) => Card(
      child: ListTile(title: Text(a), subtitle: Text(b), trailing: c == null ? null : Text(c)));

  List<Widget> home() {
    final kini = DateTime.now().toIso8601String().substring(0, 10);
    final aktif = sewa.where((r) => r['kembali'] == false).toList()
      ..sort((a, b) => ((a['akhir'] as num?) ?? 0).compareTo((b['akhir'] as num?) ?? 0));
    final dipakai = aktif.map((r) => r['unitId']).toSet();
    final bebas = unit.where((u) => u['servis'] != true && !dipakai.contains(u['id'])).toList();
    final hari = sewa.where((r) => r['tgl'] == kini).toList();
    final bulan = sewa.where((r) => '${r['tgl']}'.startsWith(kini.substring(0, 7))).toList();
    final baru = [...sewa]..sort((a, b) => ((b['mulai'] as num?) ?? 0).compareTo((a['mulai'] as num?) ?? 0));
    return [
      baris('Unit tersedia', 'dari ${unit.length} unit', '${bebas.length}'),
      baris('Sewa hari ini', rp(total(hari)), '${hari.length}'),
      baris('Sewa bulan ini', rp(total(bulan)), '${bulan.length}'),
      judul('Unit tersedia'),
      Text(bebas.isEmpty ? 'Tidak ada unit tersedia.' : bebas.map((u) => '${u['nama']} (${u['konsol']})').join(', ')),
      judul('Sedang disewa atau dipesan'),
      if (aktif.isEmpty) const Text('Tidak ada sewa yang berjalan.'),
      for (final r in aktif)
        baris('${r['unit'] ?? r['paket']}, ${r['nama']}', '${r['tgl']}\n${r['lokasi'] ?? ''}',
            r['akhir'] == null ? null : sisa(r['akhir'] as num)),
      judul('Catatan sewa terbaru'),
      for (final r in baru.take(5))
        baris('${r['nama']}, ${r['paket']}', '${r['tgl']} · ${r['kembali'] == true ? 'Sudah kembali' : 'Belum kembali'}',
            rp((r['total'] as num?) ?? 0)),
    ];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(menu[pilih])),
        endDrawer: Drawer(
          backgroundColor: card,
          child: SafeArea(
            child: ListView(children: [
              for (var i = 0; i < menu.length; i++)
                Builder(
                  builder: (c) => ListTile(
                    title: Text(menu[i]),
                    selected: i == pilih,
                    onTap: () {
                      setState(() => pilih = i);
                      Navigator.pop(c);
                    },
                  ),
                ),
            ]),
          ),
        ),
        body: RefreshIndicator(
          onRefresh: muat,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            if (status.isNotEmpty) Text(status),
            if (pilih == 0) ...home() else Text('Halaman ${menu[pilih]} dibuat di tahap berikutnya.'),
            if (menu[pilih] == 'Pengaturan') ...[
              const SizedBox(height: 16),
              OutlinedButton(onPressed: () => sb.auth.signOut(), child: const Text('Keluar dari akun')),
            ],
          ]),
        ),
      );
}
