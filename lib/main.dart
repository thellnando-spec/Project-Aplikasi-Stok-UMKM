// StokIn - Aplikasi Stok UMKM (progres ± 50%)
// Fitur: Login (Admin/Pembeli), Dashboard, Kelola Stok, Barang Masuk,
//        Barang Keluar, dan Mode Pembeli (katalog + keranjang + bayar).
// Persiapan: flutter pub add shared_preferences

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const hijau = Color(0xFFA8D5BA);
const hijauAksen = Color(0xFF6BBF8E);
const hijauTua = Color(0xFF2F5D46);
const latar = Color(0xFFF3FAF5);
const kategoriList = ['Makanan', 'Minuman', 'Kebutuhan', 'Lainnya'];

// =============================================================
// MODEL
// =============================================================
class Barang {
  String nama, kategori;
  int stok, minStok;
  double harga;

  Barang({
    required this.nama,
    required this.stok,
    required this.harga,
    this.kategori = 'Lainnya',
    this.minStok = 5,
  });

  bool get habis => stok <= 0;
  bool get menipis => stok > 0 && stok <= minStok;

  Map<String, dynamic> toJson() => {
        'nama': nama,
        'kategori': kategori,
        'stok': stok,
        'minStok': minStok,
        'harga': harga,
      };

  factory Barang.fromJson(Map<String, dynamic> j) => Barang(
        nama: j['nama'],
        kategori: j['kategori'],
        stok: j['stok'],
        minStok: j['minStok'],
        harga: (j['harga'] as num).toDouble(),
      );
}

class Transaksi {
  String nama, catatan;
  int jumlah, waktu;
  bool masuk;
  Transaksi(this.nama, this.jumlah, this.masuk, this.waktu, [this.catatan = '']);

  Map<String, dynamic> toJson() => {
        'nama': nama,
        'jumlah': jumlah,
        'masuk': masuk,
        'waktu': waktu,
        'catatan': catatan,
      };

  factory Transaksi.fromJson(Map<String, dynamic> j) => Transaksi(
        j['nama'],
        j['jumlah'],
        j['masuk'],
        j['waktu'],
        j['catatan'] ?? '',
      );
}

// =============================================================
// DATA & PENYIMPANAN
// =============================================================
class Gudang extends ChangeNotifier {
  List<Barang> barang = [];
  List<Transaksi> riwayat = [];

  Future<void> muat() async {
    final p = await SharedPreferences.getInstance();
    final b = p.getString('barang');
    final r = p.getString('riwayat');
    barang = b != null
        ? (jsonDecode(b) as List).map((e) => Barang.fromJson(e)).toList()
        : [
            Barang(nama: 'Beras 5kg', kategori: 'Makanan', stok: 20, harga: 65000),
            Barang(nama: 'Minyak Goreng 1L', kategori: 'Makanan', stok: 4, harga: 18000),
            Barang(nama: 'Teh Botol', kategori: 'Minuman', stok: 12, harga: 5000),
            Barang(nama: 'Sabun Mandi', kategori: 'Kebutuhan', stok: 0, harga: 4500),
          ];
    riwayat = r != null
        ? (jsonDecode(r) as List).map((e) => Transaksi.fromJson(e)).toList()
        : [];
    notifyListeners();
  }

  Future<void> simpan() async {
    notifyListeners(); // tampilan diperbarui lebih dulu
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('barang', jsonEncode(barang.map((e) => e.toJson()).toList()));
      await p.setString('riwayat', jsonEncode(riwayat.map((e) => e.toJson()).toList()));
    } catch (e) {
      debugPrint('Gagal menyimpan data: $e');
    }
  }

  void tambah(Barang b) {
    barang.add(b);
    simpan();
  }

  void hapus(Barang b) {
    barang.remove(b);
    simpan();
  }

  /// Mencatat barang masuk / keluar. Mengembalikan false jika tidak valid.
  bool catat(Barang b, int jml, bool masuk, String catatan) {
    if (jml <= 0 || (!masuk && jml > b.stok)) return false;
    b.stok += masuk ? jml : -jml;
    riwayat.insert(
      0,
      Transaksi(b.nama, jml, masuk, DateTime.now().millisecondsSinceEpoch, catatan),
    );
    simpan();
    return true;
  }

  int get menipis => barang.where((b) => b.menipis).length;
  int get habis => barang.where((b) => b.habis).length;
  double get nilai => barang.fold(0, (t, b) => t + b.stok * b.harga);

  int jumlahHariIni(bool masuk) {
    final n = DateTime.now();
    return riwayat.where((t) {
      final w = DateTime.fromMillisecondsSinceEpoch(t.waktu);
      return t.masuk == masuk && w.year == n.year && w.month == n.month && w.day == n.day;
    }).fold(0, (s, t) => s + t.jumlah);
  }
}

final gudang = Gudang();

// =============================================================
// AUTENTIKASI (LOKAL) - peran: admin / pembeli
// =============================================================
class Auth {
  static Future<SharedPreferences> get _p => SharedPreferences.getInstance();

  static Future<bool> adaAdmin() async => (await _p).getString('akun_user') != null;
  static Future<String?> peran() async => (await _p).getString('sesi_peran');
  static Future<String> namaSesi() async => (await _p).getString('sesi_nama') ?? '';

  /// Mengembalikan pesan error, atau null jika berhasil.
  static Future<String?> daftarAdmin(String nama, String user, String pass) async {
    if (nama.trim().isEmpty) return 'Nama toko/pemilik wajib diisi';
    if (user.trim().length < 3) return 'Username minimal 3 karakter';
    if (pass.length < 6) return 'Kata sandi minimal 6 karakter';
    final p = await _p;
    await p.setString('akun_nama', nama.trim());
    await p.setString('akun_user', user.trim().toLowerCase());
    await p.setString('akun_pass', pass);
    await p.setString('sesi_peran', 'admin');
    await p.setString('sesi_nama', nama.trim());
    return null;
  }

  static Future<String?> masukAdmin(String user, String pass) async {
    final p = await _p;
    if (user.trim().toLowerCase() != p.getString('akun_user') ||
        pass != p.getString('akun_pass')) {
      return 'Username atau kata sandi salah';
    }
    await p.setString('sesi_peran', 'admin');
    await p.setString('sesi_nama', p.getString('akun_nama') ?? 'Admin');
    return null;
  }

  static Future<String?> masukPembeli(String nama) async {
    if (nama.trim().isEmpty) return 'Nama wajib diisi';
    final p = await _p;
    await p.setString('sesi_peran', 'pembeli');
    await p.setString('sesi_nama', nama.trim());
    return null;
  }

  static Future<void> keluar() async {
    final p = await _p;
    await p.remove('sesi_peran');
    await p.remove('sesi_nama');
  }
}

// =============================================================
// HELPER
// =============================================================
String rupiah(double n) =>
    'Rp ${n.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.')}';

String waktu(int ms) {
  final t = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${t.day}/${t.month}/${t.year}  ${t.hour}:${t.minute.toString().padLeft(2, '0')}';
}

Color warnaStok(Barang b) => b.habis
    ? Colors.red.shade700
    : b.menipis
        ? Colors.orange.shade800
        : hijauTua;

IconData ikonKategori(String k) => switch (k) {
      'Makanan' => Icons.rice_bowl_rounded,
      'Minuman' => Icons.local_cafe_rounded,
      'Kebutuhan' => Icons.cleaning_services_rounded,
      _ => Icons.category_rounded,
    };

Widget lencanaStok(Barang b) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: warnaStok(b).withOpacity(.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        b.habis ? 'Habis' : '${b.stok}',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: warnaStok(b)),
      ),
    );

Widget kartuInfo(String judul, String nilai, IconData ikon, {Color? warna}) => Expanded(
      child: Container(
        margin: const EdgeInsets.all(4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.85),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(children: [
          Icon(ikon, color: warna ?? hijauAksen, size: 26),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(nilai,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.bold, color: hijauTua)),
              Text(judul, style: const TextStyle(fontSize: 11, color: hijauTua)),
            ]),
          ),
        ]),
      ),
    );

Widget tileTransaksi(Transaksi t) {
  final c = t.masuk ? hijauAksen : Colors.orange.shade800;
  return Container(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
    child: ListTile(
      leading: CircleAvatar(
        backgroundColor: c.withOpacity(.15),
        child: Icon(t.masuk ? Icons.south_west_rounded : Icons.north_east_rounded, color: c),
      ),
      title: Text(t.nama),
      subtitle: Text('${waktu(t.waktu)}${t.catatan.isEmpty ? '' : '\n${t.catatan}'}'),
      isThreeLine: t.catatan.isNotEmpty,
      trailing: Text('${t.masuk ? '+' : '-'}${t.jumlah}',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: c)),
    ),
  );
}

Future<void> konfirmasiKeluar(BuildContext context) async {
  final yakin = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Keluar?'),
      content: const Text('Anda harus masuk lagi untuk membuka aplikasi.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Keluar')),
      ],
    ),
  );
  if (yakin != true) return;
  await Auth.keluar();
  if (!context.mounted) return;
  Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute(builder: (_) => const LoginPage()),
    (_) => false,
  );
}

// =============================================================
// APLIKASI
// =============================================================
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Widget awal = const LoginPage();
  try {
    await gudang.muat();
    final peran = await Auth.peran();
    final nama = await Auth.namaSesi();
    if (peran == 'admin') awal = AdminShell(nama: nama);
    if (peran == 'pembeli') awal = PembeliPage(nama: nama);
  } catch (e) {
    debugPrint('Gagal memuat data: $e');
  }
  runApp(StokInApp(awal: awal));
}

class StokInApp extends StatelessWidget {
  final Widget awal;
  const StokInApp({super.key, required this.awal});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'StokIn',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: latar,
        colorScheme: ColorScheme.fromSeed(seedColor: hijau, primary: hijauAksen, surface: latar),
        appBarTheme: const AppBarTheme(
          backgroundColor: hijau,
          foregroundColor: hijauTua,
          centerTitle: true,
        ),
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: hijau,
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: hijauAksen,
          foregroundColor: Colors.white,
        ),
      ),
      home: awal,
    );
  }
}

// =============================================================
// LOGIN
// =============================================================
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _nama = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  bool _admin = true; // true = mode admin, false = mode pembeli
  bool _daftar = false; // true jika belum ada akun admin
  bool _lihat = false;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Auth.adaAdmin().then((ada) {
      if (mounted) setState(() => _daftar = !ada);
    });
  }

  @override
  void dispose() {
    _nama.dispose();
    _user.dispose();
    _pass.dispose();
    _pass2.dispose();
    super.dispose();
  }

  Future<void> _kirim() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    String? err;
    if (!_admin) {
      err = await Auth.masukPembeli(_nama.text);
    } else if (_daftar) {
      err = _pass.text != _pass2.text
          ? 'Konfirmasi kata sandi tidak sama'
          : await Auth.daftarAdmin(_nama.text, _user.text, _pass.text);
    } else {
      err = await Auth.masukAdmin(_user.text, _pass.text);
    }

    if (!mounted) return;
    if (err != null) {
      setState(() {
        _loading = false;
        _error = err;
      });
      return;
    }
    final nama = await Auth.namaSesi();
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => _admin ? AdminShell(nama: nama) : PembeliPage(nama: nama),
      ),
    );
  }

  InputDecoration _dekor(String label, IconData ikon) => InputDecoration(
        labelText: label,
        prefixIcon: Icon(ikon),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(children: [
              const CircleAvatar(
                radius: 38,
                backgroundColor: hijau,
                child: Icon(Icons.inventory_2_rounded, size: 38, color: hijauTua),
              ),
              const SizedBox(height: 14),
              const Text('StokIn',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: hijauTua)),
              const Text('Kelola stok usaha dengan mudah'),
              const SizedBox(height: 22),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                      value: true,
                      label: Text('Admin'),
                      icon: Icon(Icons.admin_panel_settings_rounded)),
                  ButtonSegment(
                      value: false,
                      label: Text('Pembeli'),
                      icon: Icon(Icons.shopping_bag_rounded)),
                ],
                selected: {_admin},
                onSelectionChanged: (s) => setState(() {
                  _admin = s.first;
                  _error = null;
                }),
              ),
              const SizedBox(height: 20),
              if (!_admin) ...[
                TextField(controller: _nama, decoration: _dekor('Nama kamu', Icons.person_rounded)),
              ] else ...[
                if (_daftar) ...[
                  TextField(
                      controller: _nama,
                      decoration: _dekor('Nama toko / pemilik', Icons.store_rounded)),
                  const SizedBox(height: 12),
                ],
                TextField(controller: _user, decoration: _dekor('Username', Icons.person_rounded)),
                const SizedBox(height: 12),
                TextField(
                  controller: _pass,
                  obscureText: !_lihat,
                  decoration: _dekor('Kata sandi', Icons.lock_rounded).copyWith(
                    suffixIcon: IconButton(
                      icon: Icon(_lihat ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _lihat = !_lihat),
                    ),
                  ),
                ),
                if (_daftar) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _pass2,
                    obscureText: !_lihat,
                    decoration: _dekor('Ulangi kata sandi', Icons.lock_outline_rounded),
                  ),
                ],
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: Colors.red.shade700)),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _loading ? null : _kirim,
                  style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                  child: _loading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(!_admin ? 'Mulai Belanja' : (_daftar ? 'Daftar Admin' : 'Masuk')),
                ),
              ),
              if (_admin && _daftar)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text('Belum ada akun admin. Buat akun pertama di sini.',
                      style: TextStyle(fontSize: 12)),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

// =============================================================
// MODE ADMIN
// =============================================================
class AdminShell extends StatefulWidget {
  final String nama;
  const AdminShell({super.key, required this.nama});
  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _i = 0;
  static const _judul = ['Dashboard', 'Kelola Stok', 'Barang Masuk', 'Barang Keluar'];

  @override
  Widget build(BuildContext context) {
    final halaman = <Widget>[
      DashboardPage(nama: widget.nama),
      const KelolaStokPage(),
      const TransaksiPage(key: ValueKey('masuk'), masuk: true),
      const TransaksiPage(key: ValueKey('keluar'), masuk: false),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(_judul[_i], style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Keluar',
            onPressed: () => konfirmasiKeluar(context),
          ),
        ],
      ),
      body: halaman[_i],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_rounded), label: 'Dashboard'),
          NavigationDestination(icon: Icon(Icons.inventory_2_rounded), label: 'Stok'),
          NavigationDestination(icon: Icon(Icons.south_west_rounded), label: 'Masuk'),
          NavigationDestination(icon: Icon(Icons.north_east_rounded), label: 'Keluar'),
        ],
      ),
    );
  }
}

// ---------- DASHBOARD ----------
class DashboardPage extends StatelessWidget {
  final String nama;
  const DashboardPage({super.key, required this.nama});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: gudang,
      builder: (_, __) {
        final restok = gudang.barang.where((b) => b.habis || b.menipis).toList();
        final terakhir = gudang.riwayat.take(5).toList();
        return ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [hijau, Color(0xFFCDE9D8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Halo, $nama 👋',
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800, color: hijauTua)),
                const Text('Mode Admin', style: TextStyle(color: hijauTua)),
                const SizedBox(height: 12),
                Row(children: [
                  kartuInfo('Total Barang', '${gudang.barang.length}', Icons.inventory_2_rounded),
                  kartuInfo('Nilai Stok', rupiah(gudang.nilai), Icons.payments_rounded),
                ]),
                Row(children: [
                  kartuInfo('Menipis', '${gudang.menipis}', Icons.warning_amber_rounded,
                      warna: gudang.menipis > 0 ? Colors.orange.shade700 : null),
                  kartuInfo('Habis', '${gudang.habis}', Icons.remove_shopping_cart_rounded,
                      warna: gudang.habis > 0 ? Colors.red : null),
                ]),
                Row(children: [
                  kartuInfo('Masuk hari ini', '${gudang.jumlahHariIni(true)}',
                      Icons.south_west_rounded),
                  kartuInfo('Keluar hari ini', '${gudang.jumlahHariIni(false)}',
                      Icons.north_east_rounded,
                      warna: Colors.orange.shade700),
                ]),
              ]),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Text('Perlu Restok',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: hijauTua)),
            ),
            if (restok.isEmpty)
              const Padding(padding: EdgeInsets.all(20), child: Text('Semua stok aman 🎉'))
            else
              ...restok.map((b) => Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    decoration: BoxDecoration(
                        color: Colors.white, borderRadius: BorderRadius.circular(16)),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: hijau.withOpacity(.5),
                        child: Icon(ikonKategori(b.kategori), color: hijauTua),
                      ),
                      title: Text(b.nama),
                      subtitle: Text(b.habis ? 'Stok habis!' : 'Stok menipis!',
                          style: TextStyle(color: warnaStok(b))),
                      trailing: lencanaStok(b),
                    ),
                  )),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Text('Transaksi Terakhir',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: hijauTua)),
            ),
            if (terakhir.isEmpty)
              const Padding(padding: EdgeInsets.all(20), child: Text('Belum ada transaksi'))
            else
              ...terakhir.map(tileTransaksi),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }
}

// ---------- KELOLA STOK ----------
class KelolaStokPage extends StatefulWidget {
  const KelolaStokPage({super.key});
  @override
  State<KelolaStokPage> createState() => _KelolaStokPageState();
}

class _KelolaStokPageState extends State<KelolaStokPage> {
  String _cari = '';
  String _kat = 'Semua';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: gudang,
      builder: (_, __) {
        final data = gudang.barang
            .where((b) =>
                b.nama.toLowerCase().contains(_cari.toLowerCase()) &&
                (_kat == 'Semua' || b.kategori == _kat))
            .toList();
        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => formBarang(context),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Barang'),
          ),
          body: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                onChanged: (v) => setState(() => _cari = v),
                decoration: InputDecoration(
                  hintText: 'Cari barang...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
              ),
            ),
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: ['Semua', ...kategoriList]
                    .map((k) => Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                          child: ChoiceChip(
                            label: Text(k),
                            selected: _kat == k,
                            selectedColor: hijau,
                            onSelected: (_) => setState(() => _kat = k),
                          ),
                        ))
                    .toList(),
              ),
            ),
            Expanded(
              child: data.isEmpty
                  ? const Center(child: Text('Barang tidak ditemukan'))
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 90),
                      itemCount: data.length,
                      itemBuilder: (_, i) => _item(context, data[i]),
                    ),
            ),
          ]),
        );
      },
    );
  }

  Widget _item(BuildContext context, Barang b) {
    return Dismissible(
      key: ObjectKey(b),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async =>
          await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Hapus barang?'),
              content: Text('${b.nama} akan dihapus dari daftar.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
                FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
              ],
            ),
          ) ??
          false,
      onDismissed: (_) => gudang.hapus(b),
      background: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        decoration: BoxDecoration(
            color: Colors.red.shade300, borderRadius: BorderRadius.circular(18)),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: const Icon(Icons.delete_rounded, color: Colors.white),
      ),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(color: hijau.withOpacity(.3), blurRadius: 10, offset: const Offset(0, 4)),
          ],
        ),
        child: ListTile(
          onTap: () => formBarang(context, edit: b),
          leading: CircleAvatar(
            backgroundColor: hijau.withOpacity(.5),
            child: Icon(ikonKategori(b.kategori), color: hijauTua),
          ),
          title: Text(b.nama, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(
            '${b.kategori} • ${rupiah(b.harga)}'
            '${b.habis ? ' • Stok habis!' : b.menipis ? ' • Stok menipis!' : ''}',
            style: TextStyle(color: b.habis || b.menipis ? warnaStok(b) : null),
          ),
          trailing: lencanaStok(b),
        ),
      ),
    );
  }
}

void formBarang(BuildContext context, {Barang? edit}) {
  final nama = TextEditingController(text: edit?.nama ?? '');
  final stok = TextEditingController();
  final harga = TextEditingController(text: edit == null ? '' : edit.harga.toStringAsFixed(0));
  final minStok = TextEditingController(text: '${edit?.minStok ?? 5}');
  String kat = edit?.kategori ?? kategoriList.first;

  showDialog(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title: Text(edit == null ? 'Tambah Barang' : 'Edit Barang'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nama, decoration: const InputDecoration(labelText: 'Nama barang')),
            DropdownButtonFormField<String>(
              value: kat,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: kategoriList.map((k) => DropdownMenuItem(value: k, child: Text(k))).toList(),
              onChanged: (v) => setS(() => kat = v!),
            ),
            if (edit == null)
              TextField(
                  controller: stok,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Stok awal')),
            TextField(
                controller: harga,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Harga jual (Rp)')),
            TextField(
                controller: minStok,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Batas stok menipis')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () {
              if (nama.text.trim().isEmpty) return;
              if (edit == null) {
                gudang.tambah(Barang(
                  nama: nama.text.trim(),
                  kategori: kat,
                  stok: int.tryParse(stok.text) ?? 0,
                  harga: double.tryParse(harga.text) ?? 0,
                  minStok: int.tryParse(minStok.text) ?? 5,
                ));
              } else {
                edit.nama = nama.text.trim();
                edit.kategori = kat;
                edit.harga = double.tryParse(harga.text) ?? edit.harga;
                edit.minStok = int.tryParse(minStok.text) ?? edit.minStok;
                gudang.simpan();
              }
              Navigator.pop(ctx);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    ),
  );
}

// ---------- BARANG MASUK / KELUAR ----------
class TransaksiPage extends StatefulWidget {
  final bool masuk;
  const TransaksiPage({super.key, required this.masuk});
  @override
  State<TransaksiPage> createState() => _TransaksiPageState();
}

class _TransaksiPageState extends State<TransaksiPage> {
  final _jml = TextEditingController(text: '1');
  final _cat = TextEditingController();
  Barang? _pilih;

  @override
  void dispose() {
    _jml.dispose();
    _cat.dispose();
    super.dispose();
  }

  void _pesan(String teks) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(teks)));
  }

  void _simpan() {
    final b = _pilih;
    if (b == null) {
      _pesan('Pilih barang terlebih dahulu');
      return;
    }
    final jml = int.tryParse(_jml.text) ?? 0;
    if (!widget.masuk && b.habis) {
      _pesan('Stok habis, tidak bisa dikurangi');
      return;
    }
    if (!gudang.catat(b, jml, widget.masuk, _cat.text.trim())) {
      _pesan(widget.masuk ? 'Jumlah tidak valid' : 'Jumlah melebihi stok / tidak valid');
      return;
    }
    _jml.text = '1';
    _cat.clear();
    _pesan(widget.masuk ? 'Barang masuk dicatat' : 'Barang keluar dicatat');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: gudang,
      builder: (_, __) {
        if (_pilih != null && !gudang.barang.contains(_pilih)) _pilih = null;
        final data = gudang.riwayat.where((t) => t.masuk == widget.masuk).take(30).toList();
        final warna = widget.masuk ? hijauAksen : Colors.orange.shade800;
        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(color: hijau.withOpacity(.3), blurRadius: 10, offset: const Offset(0, 4)),
                ],
              ),
              child: Column(children: [
                DropdownButtonFormField<Barang>(
                  value: _pilih,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Pilih barang'),
                  items: gudang.barang
                      .map((b) => DropdownMenuItem(
                            value: b,
                            child: Text('${b.nama} (stok ${b.stok})'),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => _pilih = v),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _jml,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Jumlah'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _cat,
                  decoration: InputDecoration(
                    labelText: widget.masuk
                        ? 'Catatan / nama supplier (opsional)'
                        : 'Alasan (penjualan, rusak, dll)',
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: warna,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: _simpan,
                    icon: Icon(widget.masuk ? Icons.south_west_rounded : Icons.north_east_rounded),
                    label: Text(widget.masuk ? 'Simpan Barang Masuk' : 'Simpan Barang Keluar'),
                  ),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text(
                widget.masuk ? 'Riwayat Barang Masuk' : 'Riwayat Barang Keluar',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: hijauTua),
              ),
            ),
            if (data.isEmpty)
              const Padding(padding: EdgeInsets.all(20), child: Text('Belum ada data'))
            else
              ...data.map(tileTransaksi),
          ],
        );
      },
    );
  }
}

// =============================================================
// MODE PEMBELI
// =============================================================
class PembeliPage extends StatefulWidget {
  final String nama;
  const PembeliPage({super.key, required this.nama});
  @override
  State<PembeliPage> createState() => _PembeliPageState();
}

class _PembeliPageState extends State<PembeliPage> {
  final Map<Barang, int> _keranjang = {};
  String _cari = '';
  String _kat = 'Semua';

  double get _total =>
      _keranjang.entries.fold<double>(0, (s, e) => s + e.key.harga * e.value);
  int get _jumlahItem => _keranjang.values.fold(0, (s, v) => s + v);

  void _ubah(Barang b, int d) {
    final baru = (_keranjang[b] ?? 0) + d;
    setState(() {
      if (baru <= 0) {
        _keranjang.remove(b);
      } else if (baru <= b.stok) {
        _keranjang[b] = baru;
      }
    });
  }

  void _bayar() {
    for (final e in _keranjang.entries) {
      if (!gudang.barang.contains(e.key) || e.value > e.key.stok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Stok ${e.key.nama} tidak mencukupi')),
        );
        return;
      }
    }
    final total = _total;
    final item = _jumlahItem;
    for (final e in _keranjang.entries) {
      gudang.catat(e.key, e.value, false, 'Pembelian oleh ${widget.nama}');
    }
    setState(() => _keranjang.clear());
    Navigator.pop(context); // tutup keranjang
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.check_circle_rounded, color: hijauAksen, size: 48),
        title: const Text('Pembelian berhasil'),
        content: Text('$item barang\nTotal ${rupiah(total)}\n\nTerima kasih, ${widget.nama}!'),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ),
    );
  }

  void _bukaKeranjang() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final items = _keranjang.entries.toList();
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Keranjang',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: hijauTua)),
              const SizedBox(height: 8),
              if (items.isEmpty)
                const Padding(padding: EdgeInsets.all(20), child: Text('Keranjang kosong')),
              ...items.map((e) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(e.key.nama),
                    subtitle: Text(rupiah(e.key.harga * e.value)),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () {
                          _ubah(e.key, -1);
                          setS(() {});
                        },
                      ),
                      Text('${e.value}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () {
                          _ubah(e.key, 1);
                          setS(() {});
                        },
                      ),
                    ]),
                  )),
              const Divider(),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Total', style: TextStyle(fontSize: 16)),
                Text(rupiah(_total),
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800, color: hijauTua)),
              ]),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                  onPressed: items.isEmpty ? null : _bayar,
                  child: const Text('Bayar Sekarang'),
                ),
              ),
            ]),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: gudang,
      builder: (_, __) {
        final data = gudang.barang
            .where((b) =>
                b.nama.toLowerCase().contains(_cari.toLowerCase()) &&
                (_kat == 'Semua' || b.kategori == _kat))
            .toList();
        return Scaffold(
          appBar: AppBar(
            title: const Text('StokIn • Belanja', style: TextStyle(fontWeight: FontWeight.w800)),
            actions: [
              IconButton(
                tooltip: 'Keranjang',
                onPressed: _bukaKeranjang,
                icon: Badge(
                  label: Text('$_jumlahItem'),
                  isLabelVisible: _keranjang.isNotEmpty,
                  child: const Icon(Icons.shopping_cart_rounded),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.logout_rounded),
                tooltip: 'Keluar',
                onPressed: () => konfirmasiKeluar(context),
              ),
            ],
          ),
          bottomNavigationBar: _keranjang.isEmpty
              ? null
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14)),
                      onPressed: _bukaKeranjang,
                      icon: const Icon(Icons.shopping_cart_checkout_rounded),
                      label: Text('Lihat Keranjang • ${rupiah(_total)}'),
                    ),
                  ),
                ),
          body: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Halo, ${widget.nama} 👋',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800, color: hijauTua)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: TextField(
                onChanged: (v) => setState(() => _cari = v),
                decoration: InputDecoration(
                  hintText: 'Cari produk...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
              ),
            ),
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: ['Semua', ...kategoriList]
                    .map((k) => Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                          child: ChoiceChip(
                            label: Text(k),
                            selected: _kat == k,
                            selectedColor: hijau,
                            onSelected: (_) => setState(() => _kat = k),
                          ),
                        ))
                    .toList(),
              ),
            ),
            Expanded(
              child: data.isEmpty
                  ? const Center(child: Text('Produk tidak ditemukan'))
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 16),
                      itemCount: data.length,
                      itemBuilder: (_, i) => _produk(data[i]),
                    ),
            ),
          ]),
        );
      },
    );
  }

  Widget _produk(Barang b) {
    final dikeranjang = _keranjang[b] ?? 0;
    final penuh = dikeranjang >= b.stok;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      decoration: BoxDecoration(
        color: b.habis ? Colors.grey.shade200 : Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(color: hijau.withOpacity(.3), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: hijau.withOpacity(.5),
          child: Icon(ikonKategori(b.kategori), color: hijauTua),
        ),
        title: Text(b.nama, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(
          '${rupiah(b.harga)}\n${b.habis ? 'Stok habis' : 'Tersisa ${b.stok}'}'
          '${dikeranjang > 0 ? ' • di keranjang: $dikeranjang' : ''}',
          style: TextStyle(color: b.habis ? Colors.red.shade700 : null),
        ),
        isThreeLine: true,
        trailing: b.habis
            ? const Text('Habis', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold))
            : FilledButton.tonal(
                onPressed: penuh ? null : () => _ubah(b, 1),
                child: const Text('Tambah'),
              ),
      ),
    );
  }
}