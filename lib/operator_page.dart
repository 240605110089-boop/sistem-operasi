import 'dart:async';
import 'dart:math' as m;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

// ===== Nama koleksi: HARUS sama dengan firestore.rules =====
const kLaporan = 'reports';
const kAmbulans = 'ambulances';
const kRS = 'hospitals';

const agingQ2 = 15, agingQ1 = 10; // menit menunggu sebelum naik level
const warnaLv = [Color(0xFFE53935), Color(0xFFFB8C00), Color(0xFF43A047)];
const namaLv = ['Q0 Kritis', 'Q1 Urgen', 'Q2 Tidak urgen'];

typedef Doc = QueryDocumentSnapshot<Map<String, dynamic>>;

double _n(dynamic v) => v is num ? v.toDouble() : 0;

/// Ambil nilai pertama yang ada dari beberapa kemungkinan nama field.
dynamic _f(Map d, List<String> keys) {
  for (final k in keys) {
    if (d[k] != null) return d[k];
  }
  return null;
}

/// Jarak Haversine (km) antara dua dokumen yang punya lat/lng.
double _km(Map a, Map b) {
  double r(double x) => x * m.pi / 180;
  final la1 = r(_n(_f(a, ['lat', 'latitude']))), la2 = r(_n(_f(b, ['lat', 'latitude'])));
  final lo1 = r(_n(_f(a, ['lng', 'longitude']))), lo2 = r(_n(_f(b, ['lng', 'longitude'])));
  final u = la2 - la1, v = lo2 - lo1;
  final h = m.pow(m.sin(u / 2), 2) + m.cos(la1) * m.cos(la2) * m.pow(m.sin(v / 2), 2);
  return 12742 * m.asin(m.sqrt(h));
}

/// Status dinormalkan ke huruf kecil supaya 'Menunggu' dan 'menunggu' dianggap sama.
String _st(Map d) => '${d['status'] ?? 'menunggu'}'.toLowerCase().trim();

/// Level 0..2. Prioritas dibaca dari field 'priority' ('Q0'/'Q1'/'Q2') atau 'level' (angka).
int _lv(Map d) {
  final p = '${d['priority'] ?? d['prioritas'] ?? ''}'.trim().toLowerCase();
  final q = RegExp(r'^q([0-2])$').firstMatch(p);
  if (q != null) return int.parse(q.group(1)!);
  final v = d['level'];
  if (v is num) {
    final i = v.toInt();
    return i < 0 ? 0 : (i > 2 ? 2 : i);
  }
  if (p.contains('krit') || p.contains('critical') || p.contains('merah') || p.contains('red')) return 0;
  if (p.contains('urgen') || p.contains('urgent') || p.contains('kuning') || p.contains('yellow')) return 1;
  return 2;
}

DateTime _waktu(Map d) {
  for (final k in ['createdAt', 'waktu', 'dibuat', 'timestamp']) {
    final v = d[k];
    if (v is Timestamp) return v.toDate();
  }
  return DateTime.now();
}

DateTime _sejak(Map d) =>
    d['levelSejak'] is Timestamp ? (d['levelSejak'] as Timestamp).toDate() : _waktu(d);

/// Aging sebagai fungsi murni dari waktu: level efektif dan saat laporan masuk
/// ke level itu, dihitung dari levelSejak/createdAt. Urutan MLFQ memakai hasil
/// ini, jadi tidak bergantung pada dasbor operator yang terbuka. Menulis hasilnya
/// ke Firestore (_aging) hanya menyamakan field level/priority untuk tampilan.
({int level, DateTime sejak}) _efektif(Map d, [DateTime? sekarang]) {
  final now = sekarang ?? DateTime.now();
  var lv = _lv(d);
  var sejak = _sejak(d);
  while (lv > 0) {
    final naik = sejak.add(Duration(minutes: lv == 2 ? agingQ2 : agingQ1));
    if (now.isBefore(naik)) break;
    sejak = naik;
    lv--;
  }
  return (level: lv, sejak: sejak);
}

int _lvE(Map d) => _efektif(d).level;

/// MLFQ: level terkecil dahulu, lalu yang paling awal masuk (FCFS).
int _banding(Doc a, Doc b) {
  final x = _lvE(a.data()), y = _lvE(b.data());
  return x != y ? x.compareTo(y) : _waktu(a.data()).compareTo(_waktu(b.data()));
}

String _namaPelapor(Map d) =>
    '${_f(d, ['reporterName', 'reporterEmail', 'nama', 'pelapor']) ?? 'Pelapor'}';
String _detail(Map d) => '${_f(d, ['detail', 'details', 'deskripsi', 'keterangan']) ?? '-'}';
String _lokasi(Map d) => '${_f(d, ['location', 'locationText', 'lokasi']) ?? '-'}';
String _namaDoc(Doc d) => '${_f(d.data(), ['name', 'nama']) ?? d.id}';

bool _tersedia(Map d) {
  final s = _st(d);
  return s == 'tersedia' || s == 'available' || s == 'standby';
}

bool _ditugaskan(Map d) {
  final s = _st(d);
  return s == 'ditugaskan' || s == 'ambulans ditugaskan';
}

/// Kapasitas RS; null jika dokumen tidak punya field kapasitas.
double? _kapasitas(Map d) {
  final v = _f(d, ['kapasitas', 'capacity']);
  return v is num ? v.toDouble() : null;
}

String _kapasitasKey(Map d) => d.containsKey('kapasitas') ? 'kapasitas' : 'capacity';

class OperatorPage extends StatefulWidget {
  /// Opsional: halaman login tujuan setelah keluar. Jika kosong, kembali ke rute pertama.
  final WidgetBuilder? loginBuilder;
  const OperatorPage({super.key, this.loginBuilder});
  @override
  State<OperatorPage> createState() => _OperatorPageState();
}

class _OperatorPageState extends State<OperatorPage> {
  final db = FirebaseFirestore.instance;
  Timer? _timer;
  bool _sibuk = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _aging());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _pesan(String s) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  Future<void> _keluar() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Keluar?'),
        content: const Text('Anda akan kembali ke halaman login.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Keluar')),
        ],
      ),
    );
    if (ok != true) return;
    _timer?.cancel();
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    final nav = Navigator.of(context);
    if (widget.loginBuilder != null) {
      nav.pushAndRemoveUntil(MaterialPageRoute(builder: widget.loginBuilder!), (r) => false);
    } else {
      nav.popUntil((r) => r.isFirst);
    }
  }

  /// Ambil semua laporan, lalu saring status 'menunggu' di sisi aplikasi (tidak peka huruf besar/kecil).
  Future<List<Doc>> _ambilLaporan(String status) async {
    final snap = await db.collection(kLaporan).get();
    return snap.docs.where((d) => _st(d.data()) == status).toList();
  }

  /// Menyimpan hasil aging ke Firestore (sinkronisasi tampilan). Urutan antrean
  /// sudah memakai level efektif, jadi tidak menunggu fungsi ini berjalan.
  Future<void> _aging() async {
    try {
      final docs = await _ambilLaporan('menunggu');
      final b = db.batch();
      var n = 0;
      for (final d in docs) {
        final data = d.data(), e = _efektif(data);
        if (e.level != _lv(data)) {
          b.update(d.reference, {
            'level': e.level,
            'priority': 'Q${e.level}',
            'levelSejak': Timestamp.fromDate(e.sejak),
          });
          n++;
        }
      }
      if (n > 0) {
        await b.commit();
        _pesan('Aging: $n kasus naik level.');
      } else {
        _pesan('Aging selesai: tidak ada kasus yang perlu dinaikkan.');
      }
    } catch (e) {
      _pesan('Aging gagal: $e');
    }
  }

  /// MLFQ memilih kasus berikutnya, SSTF memilih ambulans dan rumah sakit terdekat.
  Future<void> _tugaskan() async {
    setState(() => _sibuk = true);
    try {
      final menunggu = await _ambilLaporan('menunggu');
      if (menunggu.isEmpty) {
        _pesan('Tidak ada laporan menunggu.');
        return;
      }
      final kasus = (menunggu..sort(_banding)).first;
      final kd = kasus.data();

      final a = await db.collection(kAmbulans).get();
      final bebas = a.docs.where((d) => _tersedia(d.data())).toList();
      if (bebas.isEmpty) {
        _pesan('Tidak ada ambulans tersedia.');
        return;
      }
      final amb = (bebas..sort((x, y) => _km(x.data(), kd).compareTo(_km(y.data(), kd)))).first;

      final r = await db.collection(kRS).get();
      final rs = r.docs.where((d) {
        final c = _kapasitas(d.data());
        return c == null || c > 0;
      }).toList()
        ..sort((x, y) => _km(x.data(), kd).compareTo(_km(y.data(), kd)));

      final jarak = _km(amb.data(), kd);
      final b = db.batch();
      b.update(kasus.reference, {
        'status': 'Ambulans Ditugaskan',
        'ambulanceId': amb.id,
        'ambulanceName': _namaDoc(amb),
        'updatedAt': FieldValue.serverTimestamp(),
        'jarakKm': double.parse(jarak.toStringAsFixed(2)),
        'ditugaskanPada': FieldValue.serverTimestamp(),
        if (rs.isNotEmpty) ...{
          'rumahSakitId': rs.first.id,
          'rumahSakitNama': _namaDoc(rs.first),
        },
      });
      b.update(amb.reference, {'status': 'bertugas', 'laporanId': kasus.id});
      await b.commit();
      _pesan('${_namaDoc(amb)} ditugaskan (${jarak.toStringAsFixed(1)} km).');
    } catch (e) {
      _pesan('Gagal menugaskan: $e');
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  Future<void> _selesai(Doc d) async {
    try {
      final x = d.data(), b = db.batch();
      b.update(d.reference, {
        'status': 'Selesai',
        'selesaiPada': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (x['ambulanceId'] != null) {
        b.update(db.collection(kAmbulans).doc('${x['ambulanceId']}'),
            {'status': 'tersedia', 'laporanId': FieldValue.delete()});
      }
      if (x['rumahSakitId'] != null) {
        final ref = db.collection(kRS).doc('${x['rumahSakitId']}');
        final snap = await ref.get();
        final data = snap.data();
        if (data != null && _kapasitas(data) != null) {
          b.update(ref, {_kapasitasKey(data): FieldValue.increment(-1)});
        }
      }
      await b.commit();
    } catch (e) {
      _pesan('Gagal menyelesaikan: $e');
    }
  }

  Future<void> _ubahLevel(Doc d, int lv) async {
    try {
      await d.reference.update({
        'level': lv,
        'priority': 'Q$lv',
        'levelSejak': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      _pesan('Gagal mengubah level: $e');
    }
  }


  // ===================== CRUD AMBULANS & RUMAH SAKIT =====================

  Future<bool> _konfirmasiHapus(String judul, String pesan) async {
    return await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(judul),
            content: Text(pesan),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Hapus'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _formAmbulans({Doc? dokumen}) async {
    final data = dokumen?.data() ?? <String, dynamic>{};
    final nama = TextEditingController(
      text: '${_f(data, ['name', 'nama']) ?? ''}',
    );
    final lat = TextEditingController(
      text: '${_f(data, ['lat', 'latitude']) ?? ''}',
    );
    final lng = TextEditingController(
      text: '${_f(data, ['lng', 'longitude']) ?? ''}',
    );
    String status = _st(data);
    if (!['tersedia', 'bertugas', 'perawatan'].contains(status)) {
      status = 'tersedia';
    }
    final formKey = GlobalKey<FormState>();
    final sedangDitugaskan = dokumen != null && _ditugaskan(data);

    final hasil = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, ubahDialog) => AlertDialog(
          title: Text(dokumen == null ? 'Tambah ambulans' : 'Edit ambulans'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nama,
                      decoration: const InputDecoration(
                        labelText: 'Nama ambulans',
                        prefixIcon: Icon(Icons.local_taxi_rounded),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Nama wajib diisi' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: lat,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Latitude',
                        hintText: '-7.956',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        final n = double.tryParse((v ?? '').trim());
                        if (n == null || n < -90 || n > 90) {
                          return 'Latitude harus antara -90 sampai 90';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: lng,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Longitude',
                        hintText: '112.615',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        final n = double.tryParse((v ?? '').trim());
                        if (n == null || n < -180 || n > 180) {
                          return 'Longitude harus antara -180 sampai 180';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: status,
                      decoration: const InputDecoration(
                        labelText: 'Status ambulans',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'tersedia',
                          child: Text('Tersedia'),
                        ),
                        DropdownMenuItem(
                          value: 'bertugas',
                          child: Text('Bertugas'),
                        ),
                        DropdownMenuItem(
                          value: 'perawatan',
                          child: Text('Perawatan'),
                        ),
                      ],
                      onChanged: sedangDitugaskan
                          ? null
                          : (v) {
                              if (v != null) ubahDialog(() => status = v);
                            },
                    ),
                    if (sedangDitugaskan)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Status tidak dapat diubah saat ambulans masih memiliki penugasan aktif.',
                          style: TextStyle(
                            color: Colors.orange.shade800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _navy),
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(c, true);
                }
              },
              child: Text(dokumen == null ? 'Simpan' : 'Simpan perubahan'),
            ),
          ],
        ),
      ),
    );

    if (hasil == true) {
      try {
        final payload = <String, dynamic>{
          'name': nama.text.trim(),
          'lat': double.parse(lat.text.trim()),
          'lng': double.parse(lng.text.trim()),
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (dokumen == null) {
          payload.addAll({
            'status': status,
            'createdAt': FieldValue.serverTimestamp(),
          });
          await db.collection(kAmbulans).add(payload);
        } else {
          if (!sedangDitugaskan) payload['status'] = status;
          await dokumen.reference.update(payload);
        }
        _pesan(dokumen == null
            ? 'Ambulans berhasil ditambahkan.'
            : 'Data ambulans berhasil diperbarui.');
      } catch (e) {
        _pesan('Gagal menyimpan ambulans: $e');
      }
    }
    nama.dispose();
    lat.dispose();
    lng.dispose();
  }

  Future<void> _hapusAmbulans(Doc d) async {
    if (_ditugaskan(d.data())) {
      _pesan('Ambulans sedang bertugas. Selesaikan penugasannya sebelum menghapus.');
      return;
    }
    final ok = await _konfirmasiHapus(
      'Hapus ambulans?',
      'Data "${_namaDoc(d)}" akan dihapus permanen dari Firestore.',
    );
    if (!ok) return;
    try {
      await d.reference.delete();
      _pesan('Data ambulans berhasil dihapus.');
    } catch (e) {
      _pesan('Gagal menghapus ambulans: $e');
    }
  }

  Future<void> _formRumahSakit({Doc? dokumen}) async {
    final data = dokumen?.data() ?? <String, dynamic>{};
    final nama = TextEditingController(
      text: '${_f(data, ['name', 'nama']) ?? ''}',
    );
    final alamat = TextEditingController(
      text: '${_f(data, ['alamat', 'address']) ?? ''}',
    );
    final telepon = TextEditingController(
      text: '${_f(data, ['telepon', 'phone', 'nomorTelepon']) ?? ''}',
    );
    final lat = TextEditingController(
      text: '${_f(data, ['lat', 'latitude']) ?? ''}',
    );
    final lng = TextEditingController(
      text: '${_f(data, ['lng', 'longitude']) ?? ''}',
    );
    final kapasitas = TextEditingController(
      text: '${_kapasitas(data) ?? 0}',
    );
    final formKey = GlobalKey<FormState>();

    final hasil = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(dokumen == null ? 'Tambah rumah sakit' : 'Edit rumah sakit'),
        content: SizedBox(
          width: 440,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nama,
                    decoration: const InputDecoration(
                      labelText: 'Nama rumah sakit',
                      prefixIcon: Icon(Icons.local_hospital_rounded),
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Nama wajib diisi' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: alamat,
                    decoration: const InputDecoration(
                      labelText: 'Alamat',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: telepon,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Nomor telepon',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: lat,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Latitude',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      final n = double.tryParse((v ?? '').trim());
                      if (n == null || n < -90 || n > 90) {
                        return 'Latitude harus antara -90 sampai 90';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: lng,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Longitude',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      final n = double.tryParse((v ?? '').trim());
                      if (n == null || n < -180 || n > 180) {
                        return 'Longitude harus antara -180 sampai 180';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: kapasitas,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Kapasitas IGD tersedia',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      final n = int.tryParse((v ?? '').trim());
                      if (n == null || n < 0) {
                        return 'Kapasitas harus berupa angka 0 atau lebih';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _navy),
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(c, true);
              }
            },
            child: Text(dokumen == null ? 'Simpan' : 'Simpan perubahan'),
          ),
        ],
      ),
    );

    if (hasil == true) {
      try {
        final payload = <String, dynamic>{
          'name': nama.text.trim(),
          'alamat': alamat.text.trim(),
          'telepon': telepon.text.trim(),
          'lat': double.parse(lat.text.trim()),
          'lng': double.parse(lng.text.trim()),
          (dokumen == null ? 'kapasitas' : _kapasitasKey(data)):
              int.parse(kapasitas.text.trim()),
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (dokumen == null) {
          payload['createdAt'] = FieldValue.serverTimestamp();
          await db.collection(kRS).add(payload);
        } else {
          await dokumen.reference.update(payload);
        }
        _pesan(dokumen == null
            ? 'Rumah sakit berhasil ditambahkan.'
            : 'Data rumah sakit berhasil diperbarui.');
      } catch (e) {
        _pesan('Gagal menyimpan rumah sakit: $e');
      }
    }
    nama.dispose();
    alamat.dispose();
    telepon.dispose();
    lat.dispose();
    lng.dispose();
    kapasitas.dispose();
  }

  Future<void> _hapusRumahSakit(Doc d) async {
    final ok = await _konfirmasiHapus(
      'Hapus rumah sakit?',
      'Data "${_namaDoc(d)}" akan dihapus permanen dari Firestore. Riwayat laporan yang sudah tersimpan tidak ikut dihapus.',
    );
    if (!ok) return;
    try {
      await d.reference.delete();
      _pesan('Data rumah sakit berhasil dihapus.');
    } catch (e) {
      _pesan('Gagal menghapus rumah sakit: $e');
    }
  }

  // ===================== TAMPILAN (dashboard) =====================
  static const _navy = Color(0xFF123499);
  static const _bg = Color(0xFFF4F6FB);

  BoxDecoration _kartu() => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE6E9F2)),
        boxShadow: [BoxShadow(color: Colors.black.withAlpha(12), blurRadius: 12, offset: const Offset(0, 4))],
      );

  Widget _lencana(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: c.withAlpha(30), borderRadius: BorderRadius.circular(20)),
        child: Text(t, style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w700)),
      );

  Widget _kosong(IconData ikon, String judul, String sub) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Column(children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: _navy.withAlpha(18), shape: BoxShape.circle),
            child: Icon(ikon, size: 40, color: _navy),
          ),
          const SizedBox(height: 16),
          Text(judul, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(sub, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
        ]),
      );

  /// Pesan galat yang jelas, terutama untuk permission-denied (aturan Firestore / belum login).
  Widget _galat(Object? e) {
    final tolak = '$e'.contains('permission-denied');
    final u = FirebaseAuth.instance.currentUser;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tolak ? 'Akses ditolak oleh aturan Firestore.' : 'Terjadi kesalahan: $e',
            style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.red)),
        if (tolak) ...[
          const SizedBox(height: 8),
          Text(u == null
              ? 'Anda belum login lewat Firebase Auth. Keluar, lalu login dengan akun terdaftar.'
              : 'Login sebagai ${u.email ?? u.uid}.\nPastikan dokumen users/${u.uid} punya field role = operator (atau admin), dan firestore.rules sudah dipublikasikan.'),
        ],
      ]),
    );
  }

  Widget _stream(Query<Map<String, dynamic>> q, Widget Function(List<Doc>) f) =>
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: q.snapshots(),
        builder: (c, s) {
          if (s.hasError) return _galat(s.error);
          if (!s.hasData) return const Padding(padding: EdgeInsets.all(24), child: LinearProgressIndicator());
          return f(s.data!.docs);
        },
      );

  Widget _jam() => StreamBuilder<DateTime>(
        stream: Stream.periodic(const Duration(seconds: 20), (_) => DateTime.now()),
        initialData: DateTime.now(),
        builder: (c, s) {
          final t = s.data!;
          return Text('${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}',
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 1));
        },
      );

  Widget _header(bool lebar) {
    final u = FirebaseAuth.instance.currentUser;
    return Container(
      padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 14, 12, 18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [Color(0xFF0B1F6B), Color(0xFF1E4BD8)], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: Colors.white.withAlpha(30), borderRadius: BorderRadius.circular(14)),
          child: const Icon(Icons.emergency_rounded, color: Colors.white, size: 26),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Pusat Komando Operator', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
            Text('Dispatch ambulans  |  MLFQ + SSTF', style: TextStyle(color: Colors.white.withAlpha(200), fontSize: 12)),
          ]),
        ),
        if (lebar) ...[
          if (u != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: Colors.white.withAlpha(30), borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.account_circle_outlined, color: Colors.white, size: 18),
                const SizedBox(width: 6),
                Text(u.email ?? u.uid, style: const TextStyle(color: Colors.white, fontSize: 12)),
              ]),
            ),
          const SizedBox(width: 14),
          _jam(),
          const SizedBox(width: 8),
        ],
        IconButton(icon: const Icon(Icons.update_rounded, color: Colors.white), tooltip: 'Jalankan aging', onPressed: _aging),
        IconButton(icon: const Icon(Icons.logout_rounded, color: Colors.white), tooltip: 'Keluar', onPressed: _keluar),
      ]),
    );
  }

  Widget _kpiKartu(String label, String nilai, IconData ikon, Color warna) => Container(
        padding: const EdgeInsets.all(14),
        decoration: _kartu(),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: warna.withAlpha(30), borderRadius: BorderRadius.circular(12)),
            child: Icon(ikon, color: warna, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(nilai, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade600), overflow: TextOverflow.ellipsis),
            ]),
          ),
        ]),
      );

  Widget _kpi(bool lebar) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: db.collection(kLaporan).snapshots(),
        builder: (c, r) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: db.collection(kAmbulans).snapshots(),
          builder: (c, a) {
            final lap = r.data?.docs ?? <Doc>[], amb = a.data?.docs ?? <Doc>[];
            final tunggu = lap.where((d) => _st(d.data()) == 'menunggu').toList();
            final kritis = tunggu.where((d) => _lvE(d.data()) == 0).length;
            final tugas = lap.where((d) => _ditugaskan(d.data())).length;
            final bebas = amb.where((d) => _tersedia(d.data())).length;
            final k = [
              _kpiKartu('Laporan menunggu', '${tunggu.length}', Icons.hourglass_top_rounded, Colors.orange),
              _kpiKartu('Kasus kritis (Q0)', '$kritis', Icons.priority_high_rounded, warnaLv[0]),
              _kpiKartu('Sedang ditugaskan', '$tugas', Icons.route_rounded, _navy),
              _kpiKartu('Ambulans tersedia', '$bebas/${amb.length}', Icons.local_taxi_rounded, Colors.green),
            ];
            Widget baris(List<Widget> w) => Row(children: [
                  for (var i = 0; i < w.length; i++) ...[if (i > 0) const SizedBox(width: 12), Expanded(child: w[i])],
                ]);
            return lebar ? baris(k) : Column(children: [baris(k.sublist(0, 2)), const SizedBox(height: 12), baris(k.sublist(2))]);
          },
        ),
      );

  Widget _kartuKasus(Doc d, int l) {
    final x = d.data();
    final mnt = DateTime.now().difference(_waktu(x)).inMinutes;
    final lim = l == 2 ? agingQ2 : (l == 1 ? agingQ1 : 0);
    final dilevel = DateTime.now().difference(_efektif(x).sejak).inMinutes;
    final prog = lim == 0 ? 1.0 : (dilevel / lim).clamp(0.0, 1.0).toDouble();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: _kartu(),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(width: 6, decoration: BoxDecoration(color: warnaLv[l], borderRadius: const BorderRadius.horizontal(left: Radius.circular(16)))),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(_namaPelapor(x), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                  _lencana(namaLv[l], warnaLv[l]),
                ]),
                const SizedBox(height: 6),
                Text(_detail(x), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
                const SizedBox(height: 6),
                Row(children: [
                  Icon(Icons.place_outlined, size: 16, color: Colors.grey.shade600),
                  const SizedBox(width: 4),
                  Expanded(child: Text(_lokasi(x), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Colors.grey.shade700))),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Icon(Icons.timer_outlined, size: 16, color: Colors.grey.shade600),
                  const SizedBox(width: 4),
                  Text('Menunggu $mnt menit', style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
                  const Spacer(),
                  if (lim > 0) Text('Aging $lim mnt', style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                ]),
                if (lim > 0) ...[
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(value: prog, minHeight: 6, color: warnaLv[l], backgroundColor: warnaLv[l].withAlpha(30)),
                  ),
                ],
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  if (l > 0) TextButton.icon(onPressed: () => _ubahLevel(d, 0), icon: const Icon(Icons.keyboard_double_arrow_up_rounded, size: 18), label: const Text('Eskalasi')),
                  if (l < 2) TextButton.icon(onPressed: () => _ubahLevel(d, l + 1), icon: const Icon(Icons.arrow_downward_rounded, size: 18), label: const Text('Turunkan')),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _antrean() => _stream(db.collection(kLaporan), (semua) {
        final urut = semua.where((d) => _st(d.data()) == 'menunggu').toList()..sort(_banding);
        if (urut.isEmpty) return _kosong(Icons.check_circle_outline_rounded, 'Tidak ada laporan menunggu', 'Semua laporan sudah ditangani. Laporan baru muncul di sini secara otomatis.');
        return Column(children: [
          for (var l = 0; l < 3; l++)
            if (urut.any((d) => _lvE(d.data()) == l)) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
                child: Row(children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: warnaLv[l], shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Text(namaLv[l], style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                  const SizedBox(width: 8),
                  _lencana('${urut.where((d) => _lvE(d.data()) == l).length} kasus', warnaLv[l]),
                ]),
              ),
              for (final d in urut.where((d) => _lvE(d.data()) == l)) _kartuKasus(d, l),
            ],
        ]);
      });

  Widget _titik(IconData ikon, String t, Color c) => Row(children: [
        Icon(ikon, color: c, size: 20),
        const SizedBox(width: 6),
        Flexible(child: Text(t, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
      ]);

  Widget _kartuTugas(Doc d) {
    final x = d.data();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: _kartu(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(_namaPelapor(x), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
          _lencana('${x['jarakKm'] ?? '-'} km', _navy),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _titik(Icons.local_taxi_rounded, '${x['ambulanceName'] ?? '-'}', Colors.orange)),
          Icon(Icons.arrow_forward_rounded, size: 18, color: Colors.grey.shade500),
          const SizedBox(width: 6),
          Expanded(child: _titik(Icons.local_hospital_rounded, '${x['rumahSakitNama'] ?? 'Belum ditentukan'}', Colors.green)),
        ]),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _navy),
            onPressed: () => _selesai(d),
            icon: const Icon(Icons.check_rounded, size: 18),
            label: const Text('Selesai'),
          ),
        ),
      ]),
    );
  }

  Widget _penugasan() => _stream(db.collection(kLaporan), (semua) {
        final docs = semua.where((d) => _ditugaskan(d.data())).toList();
        if (docs.isEmpty) return _kosong(Icons.route_rounded, 'Belum ada penugasan aktif', 'Tekan "Tugaskan berikutnya" untuk mengirim ambulans ke kasus prioritas tertinggi.');
        return Column(children: [for (final d in docs) _kartuTugas(d)]);
      });

  Widget _judulBagian(String t, IconData ikon) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
        child: Row(children: [
          Icon(ikon, size: 18, color: _navy),
          const SizedBox(width: 8),
          Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        ]),
      );

  Widget _tombolTambah(String label, VoidCallback aksi) => OutlinedButton.icon(
        onPressed: aksi,
        icon: const Icon(Icons.add_rounded, size: 18),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: _navy,
          side: BorderSide(color: _navy.withAlpha(70)),
          visualDensity: VisualDensity.compact,
        ),
      );

  Widget _aksiData({
    required VoidCallback edit,
    required VoidCallback hapus,
  }) =>
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Edit',
            visualDensity: VisualDensity.compact,
            onPressed: edit,
            icon: const Icon(Icons.edit_outlined, color: Color(0xFF2454B8), size: 20),
          ),
          IconButton(
            tooltip: 'Hapus',
            visualDensity: VisualDensity.compact,
            onPressed: hapus,
            icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
          ),
        ],
      );

  Widget _armada() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(
          children: [
            Expanded(child: _judulBagian('Ambulans', Icons.local_taxi_rounded)),
            _tombolTambah('Tambah', () => _formAmbulans()),
          ],
        ),
        _stream(db.collection(kAmbulans), (docs) {
          if (docs.isEmpty) {
            return _kosong(Icons.local_taxi_outlined, 'Belum ada ambulans',
                'Tekan tombol Tambah untuk memasukkan data ambulans.');
          }
          return Column(children: [
            for (final d in docs)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                decoration: _kartu(),
                child: Row(children: [
                  Icon(
                    Icons.local_taxi_rounded,
                    color: _tersedia(d.data())
                        ? Colors.green
                        : (_ditugaskan(d.data()) ? Colors.orange : Colors.redAccent),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_namaDoc(d),
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(
                          'Status: ${_tersedia(d.data()) ? 'Tersedia' : (_ditugaskan(d.data()) ? 'Bertugas' : '${d.data()['status'] ?? 'Perawatan'}')}',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                  if (_tersedia(d.data()))
                    _lencana('Tersedia', Colors.green)
                  else if (_ditugaskan(d.data()))
                    _lencana('Bertugas', Colors.orange)
                  else
                    _lencana('${d.data()['status'] ?? 'Perawatan'}', Colors.redAccent),
                  _aksiData(
                    edit: () => _formAmbulans(dokumen: d),
                    hapus: () => _hapusAmbulans(d),
                  ),
                  if (_ditugaskan(d.data()))
                    TextButton(
                      onPressed: () async {
                        try {
                          await d.reference.update({
                            'status': 'tersedia',
                            'laporanId': FieldValue.delete(),
                          });
                          _pesan('${_namaDoc(d)} sekarang tersedia.');
                        } catch (e) {
                          _pesan('Gagal mengubah status: $e');
                        }
                      },
                      child: const Text('Set tersedia'),
                    ),
                ]),
              ),
          ]);
        }),
        Row(
          children: [
            Expanded(child: _judulBagian('Rumah sakit', Icons.local_hospital_rounded)),
            _tombolTambah('Tambah', () => _formRumahSakit()),
          ],
        ),
        _stream(db.collection(kRS), (docs) {
          if (docs.isEmpty) {
            return _kosong(Icons.local_hospital_outlined, 'Belum ada rumah sakit',
                'Tekan tombol Tambah untuk memasukkan data rumah sakit.');
          }
          return Column(children: [
            for (final d in docs)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                decoration: _kartu(),
                child: Row(children: [
                  const Icon(Icons.local_hospital_rounded, color: Colors.redAccent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_namaDoc(d),
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(
                          'Kapasitas IGD: ${(_kapasitas(d.data()) ?? 0).round()}',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                        ),
                        if ('${_f(d.data(), ['alamat', 'address']) ?? ''}'.isNotEmpty)
                          Text(
                            '${_f(d.data(), ['alamat', 'address'])}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Kurangi kapasitas',
                    onPressed: (_kapasitas(d.data()) ?? 0) <= 0
                        ? null
                        : () async {
                            try {
                              await d.reference.update({
                                _kapasitasKey(d.data()): FieldValue.increment(-1),
                              });
                            } catch (e) {
                              _pesan('Gagal mengubah kapasitas: $e');
                            }
                          },
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  IconButton(
                    tooltip: 'Tambah kapasitas',
                    onPressed: () async {
                      try {
                        await d.reference.update({
                          _kapasitasKey(d.data()): FieldValue.increment(1),
                        });
                      } catch (e) {
                        _pesan('Gagal mengubah kapasitas: $e');
                      }
                    },
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                  _aksiData(
                    edit: () => _formRumahSakit(dokumen: d),
                    hapus: () => _hapusRumahSakit(d),
                  ),
                ]),
              ),
          ]);
        }),
      ]);

  Widget _panelTab(List<String> label, List<Widget> isi) => Column(children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: _kartu(),
          child: TabBar(
            dividerColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.tab,
            indicator: BoxDecoration(color: _navy, borderRadius: BorderRadius.circular(12)),
            labelColor: Colors.white,
            unselectedLabelColor: Colors.grey.shade700,
            labelStyle: const TextStyle(fontWeight: FontWeight.w700),
            tabs: [for (final t in label) Tab(height: 40, text: t)],
          ),
        ),
        Expanded(
          child: TabBarView(children: [
            for (final v in isi) ListView(padding: const EdgeInsets.only(top: 14, bottom: 96), children: [v]),
          ]),
        ),
      ]);

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final lebar = c.maxWidth >= 900;
        final label = lebar ? ['Antrean MLFQ', 'Penugasan'] : ['Antrean MLFQ', 'Penugasan', 'Armada'];
        return DefaultTabController(
          length: label.length,
          child: Scaffold(
            backgroundColor: _bg,
            body: Column(children: [
              _header(lebar),
              Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 12), child: _kpi(lebar)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: lebar
                      ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(flex: 3, child: _panelTab(label, [_antrean(), _penugasan()])),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 2,
                            child: Container(
                              decoration: _kartu(),
                              child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 96), children: [_armada()]),
                            ),
                          ),
                        ])
                      : _panelTab(label, [_antrean(), _penugasan(), _armada()]),
                ),
              ),
            ]),
            floatingActionButton: FloatingActionButton.extended(
              backgroundColor: _navy,
              foregroundColor: Colors.white,
              onPressed: _sibuk ? null : _tugaskan,
              icon: _sibuk
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send_rounded),
              label: const Text('Tugaskan berikutnya', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        );
      });
}