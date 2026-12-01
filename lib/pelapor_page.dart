import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
 
// Aging (tampilan): prioritas menunggu dihitung dari waktu, dengan aturan yang
// sama seperti _efektif() di operator_page.dart. Dengan begitu pelapor selalu
// melihat level terbaru, walaupun field 'priority' di Firestore belum diperbarui
// (misalnya dasbor operator tertutup dan cron job aging belum berjalan).
const _batasQ2 = 15, _batasQ1 = 10; // menit menunggu sebelum naik satu level

String _priorityTampil(Map<String, dynamic> d, DateTime sekarang) {
  final p = d['priority']?.toString() ?? 'Q2';
  final status = '${d['status'] ?? 'Menunggu'}'.toLowerCase().trim();
  if (status != 'menunggu') return p;

  int lv;
  final m = RegExp(r'^[Qq]([0-2])$').firstMatch(p.trim());
  if (m != null) {
    lv = int.parse(m.group(1)!);
  } else if (d['level'] is num) {
    final v = (d['level'] as num).toInt();
    lv = v < 0 ? 0 : (v > 2 ? 2 : v);
  } else {
    lv = 2;
  }

  final t = d['levelSejak'] is Timestamp ? d['levelSejak'] : d['createdAt'];
  if (t is! Timestamp) return p;
  var sejak = t.toDate();
  while (lv > 0) {
    final naik = sejak.add(Duration(minutes: lv == 2 ? _batasQ2 : _batasQ1));
    if (sekarang.isBefore(naik)) break;
    sejak = naik;
    lv--;
  }
  return 'Q$lv';
}

class PelaporPage extends StatelessWidget {
  const PelaporPage({super.key});
 
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
 
    if (user == null) {
      return const Scaffold(
        body: Center(child: Text('Silakan login terlebih dahulu.')),
      );
    }
 
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard Pelapor'),
        backgroundColor: Colors.red.shade700,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
            },
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .snapshots(),
        builder: (context, snapshot) {
          final userData = snapshot.data?.data();
          final nama =
              userData?['name'] ?? userData?['nama'] ?? user.email ?? 'Pelapor';
 
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 27,
                        backgroundColor: Colors.red.shade100,
                        child: Icon(Icons.person,
                            size: 32, color: Colors.red.shade700),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Selamat datang,',
                                style: TextStyle(color: Colors.grey)),
                            Text('$nama',
                                style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold)),
                            Text(user.email ?? '',
                                style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.add_alert),
                  label: const Text('Buat Laporan Darurat',
                      style: TextStyle(fontSize: 16)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade700,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const CreateReportPage()),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
              const Text('Riwayat Laporan Saya',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('reports')
                    .where('reporterId', isEqualTo: user.uid)
                    .snapshots(),
                builder: (context, reportSnapshot) {
                  if (reportSnapshot.hasError) {
                    return const Text(
                        'Gagal memuat laporan. Periksa koneksi dan aturan Firebase.');
                  }
 
                  if (reportSnapshot.connectionState ==
                      ConnectionState.waiting) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }
 
                  final reports = reportSnapshot.data?.docs ?? [];
 
                  reports.sort((a, b) {
                    final aTime = a.data()['createdAt'];
                    final bTime = b.data()['createdAt'];
                    final aDate =
                        aTime is Timestamp ? aTime.toDate() : DateTime(2000);
                    final bDate =
                        bTime is Timestamp ? bTime.toDate() : DateTime(2000);
                    return bDate.compareTo(aDate);
                  });
 
                  if (reports.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Icon(Icons.assignment_outlined,
                                size: 42, color: Colors.grey),
                            SizedBox(height: 8),
                            Text('Belum ada laporan darurat.'),
                          ],
                        ),
                      ),
                    );
                  }
 
                  // Rebuild tiap 30 detik agar level ikut naik seiring waktu.
                  return StreamBuilder<DateTime>(
                    stream: Stream.periodic(
                        const Duration(seconds: 30), (_) => DateTime.now()),
                    initialData: DateTime.now(),
                    builder: (context, jam) {
                  final sekarang = jam.data ?? DateTime.now();
                  return Column(
                    children: reports.map((doc) {
                      final data = doc.data();
                      final status = data['status']?.toString() ?? 'Menunggu';
                      final priority = _priorityTampil(data, sekarang);
                      final ambulanceName = data['ambulanceName']?.toString();
 
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.location_on,
                                      color: Colors.red.shade700),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      data['location']?.toString() ??
                                          'Lokasi tidak tersedia',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16),
                                    ),
                                  ),
                                  Text(
                                    priority,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: priority == 'Q0'
                                          ? Colors.red
                                          : priority == 'Q1'
                                              ? Colors.orange.shade800
                                              : Colors.blue,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(data['detail']?.toString() ??
                                  'Tidak ada detail laporan'),
                              const SizedBox(height: 10),
                              _StatusChip(status: status),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Icon(Icons.local_hospital, size: 18),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      ambulanceName == null ||
                                              ambulanceName.isEmpty
                                          ? 'Ambulans belum ditugaskan'
                                          : 'Ambulans: $ambulanceName',
                                    ),
                                  ),
                                ],
                              ),
                              if (data['latitude'] != null &&
                                  data['longitude'] != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Koordinat: ${data['latitude']}, ${data['longitude']}',
                                  style: const TextStyle(
                                      color: Colors.grey, fontSize: 12),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                    },
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
 
class _StatusChip extends StatelessWidget {
  final String status;
 
  const _StatusChip({required this.status});
 
  @override
  Widget build(BuildContext context) {
    Color color;
 
    switch (status.toLowerCase()) {
      case 'selesai':
        color = Colors.green;
        break;
      case 'ambulans ditugaskan':
      case 'ditugaskan':
        color = Colors.blue;
        break;
      case 'menuju lokasi':
        color = Colors.orange;
        break;
      case 'dalam penanganan':
        color = Colors.purple;
        break;
      default:
        color = Colors.grey;
    }
 
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: TextStyle(
            color: color, fontWeight: FontWeight.bold, fontSize: 12),
      ),
    );
  }
}
 
class CreateReportPage extends StatefulWidget {
  const CreateReportPage({super.key});
 
  @override
  State<CreateReportPage> createState() => _CreateReportPageState();
}
 
class _CreateReportPageState extends State<CreateReportPage> {
  final _formKey = GlobalKey<FormState>();
  final _locationController = TextEditingController();
  final _detailController = TextEditingController();
  final _latController = TextEditingController();
  final _lngController = TextEditingController();
 
  String _priority = 'Q2';
 
  double? _latitude;
  double? _longitude;
  String _locationSource = 'gps';
 
  bool _loadingLocation = false;
  bool _saving = false;
 
  String _locationMessage = 'Sedang mendeteksi lokasi perangkat...';
 
  @override
  void initState() {
    super.initState();
    // Mendeteksi lokasi secara otomatis saat form dibuka.
    getCurrentLocation();
  }
 
  @override
  void dispose() {
    _locationController.dispose();
    _detailController.dispose();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }
 
  void _setLocationMessage(String msg) {
    if (mounted) setState(() => _locationMessage = msg);
  }
 
  /// Deteksi GPS dengan batas waktu di setiap langkah, supaya tidak menggantung.
  Future<void> getCurrentLocation() async {
    if (_loadingLocation) return;
 
    setState(() {
      _loadingLocation = true;
      _locationMessage = 'Sedang mendeteksi lokasi perangkat...';
    });
 
    try {
      // Di web, status layanan lokasi tidak dapat diperiksa dengan andal.
      if (!kIsWeb) {
        final serviceEnabled = await Geolocator.isLocationServiceEnabled()
            .timeout(const Duration(seconds: 8));
        if (!serviceEnabled) {
          _setLocationMessage(
              'Layanan lokasi tidak aktif. Aktifkan GPS atau lokasi perangkat, atau isi koordinat manual di bawah.');
          return;
        }
      }
 
      LocationPermission permission = await Geolocator.checkPermission()
          .timeout(const Duration(seconds: 8));
 
      if (permission == LocationPermission.denied) {
        _setLocationMessage(
            'Menunggu izin lokasi. Klik Allow pada popup di browser.');
        permission = await Geolocator.requestPermission()
            .timeout(const Duration(seconds: 40));
      }
 
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _setLocationMessage(
            'Izin lokasi ditolak. Klik ikon pin di address bar, pilih Allow, lalu tekan Deteksi Ulang. Atau isi koordinat manual di bawah.');
        return;
      }
 
      _setLocationMessage('Membaca posisi perangkat...');
 
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      ).timeout(const Duration(seconds: 20));
 
      if (!mounted) return;
 
      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
        _locationSource = 'gps';
        _locationMessage = 'Lokasi berhasil terdeteksi.';
      });
    } on TimeoutException {
      _setLocationMessage(
          'Waktu habis saat mendeteksi lokasi. Coba Deteksi Ulang, atau isi koordinat manual di bawah.');
    } catch (e) {
      _setLocationMessage(
          'Lokasi gagal dideteksi ($e). Coba lagi, atau isi koordinat manual di bawah.');
    } finally {
      if (mounted) setState(() => _loadingLocation = false);
    }
  }
 
  /// Cadangan: pakai koordinat yang diketik manual.
  void _useManualCoordinates() {
    final lat = double.tryParse(_latController.text.trim().replaceAll(',', '.'));
    final lng = double.tryParse(_lngController.text.trim().replaceAll(',', '.'));
 
    if (lat == null || lng == null) {
      _showMessage('Latitude dan longitude harus berupa angka.');
      return;
    }
    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) {
      _showMessage('Latitude harus -90 sampai 90, longitude -180 sampai 180.');
      return;
    }
 
    setState(() {
      _latitude = lat;
      _longitude = lng;
      _locationSource = 'manual';
      _locationMessage = 'Memakai koordinat manual.';
    });
  }
 
  Future<void> submitReport() async {
    if (!_formKey.currentState!.validate()) return;
 
    if (_latitude == null || _longitude == null) {
      _showMessage(
          'Lokasi belum ada. Tekan Deteksi Ulang Lokasi atau isi koordinat manual.');
      return;
    }
 
    final user = FirebaseAuth.instance.currentUser;
 
    if (user == null) {
      _showMessage('Sesi login tidak ditemukan. Silakan login kembali.');
      return;
    }
 
    setState(() => _saving = true);
 
    try {
      // Nama pelapor diambil dari dokumen users agar tampil di halaman operator.
      String reporterName = user.email ?? 'Pelapor';
      try {
        final u = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        final d = u.data();
        reporterName = '${d?['name'] ?? d?['nama'] ?? reporterName}';
      } catch (_) {}
 
      await FirebaseFirestore.instance.collection('reports').add({
        'reporterId': user.uid,
        'reporterEmail': user.email ?? '',
        'reporterName': reporterName,
        'location': _locationController.text.trim(),
        'detail': _detailController.text.trim(),
        'latitude': _latitude,
        'longitude': _longitude,
        'locationSource': _locationSource,
        'priority': _priority,
        'level': int.parse(_priority.substring(1)),
        'status': 'Menunggu',
        'ambulanceId': null,
        'ambulanceName': null,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
 
      if (!mounted) return;
 
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Laporan berhasil dikirim.'),
          backgroundColor: Colors.green,
        ),
      );
 
      Navigator.pop(context);
    } catch (e) {
      _showMessage('Gagal mengirim laporan: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
 
  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
 
  @override
  Widget build(BuildContext context) {
    final locationReady = _latitude != null && _longitude != null;
 
    return Scaffold(
      appBar: AppBar(
        title: const Text('Buat Laporan Darurat'),
        backgroundColor: Colors.red.shade700,
        foregroundColor: Colors.white,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Informasi Kejadian',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text(
              'Isi lokasi kejadian dan jelaskan kondisi darurat '
              'agar operator dapat menindaklanjuti laporan.',
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _locationController,
              decoration: const InputDecoration(
                labelText: 'Alamat atau patokan lokasi',
                hintText: 'Contoh: dekat gerbang utama kampus',
                prefixIcon: Icon(Icons.place),
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Alamat atau patokan lokasi harus diisi';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _detailController,
              minLines: 3,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Detail keadaan darurat',
                hintText: 'Jelaskan kondisi dan bantuan yang dibutuhkan',
                alignLabelWithHint: true,
                prefixIcon: Icon(Icons.description),
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Detail keadaan darurat harus diisi';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _priority,
              decoration: const InputDecoration(
                labelText: 'Prioritas laporan',
                prefixIcon: Icon(Icons.priority_high),
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(
                    value: 'Q0', child: Text('Q0 - Darurat tertinggi')),
                DropdownMenuItem(
                    value: 'Q1', child: Text('Q1 - Darurat sedang')),
                DropdownMenuItem(
                    value: 'Q2', child: Text('Q2 - Prioritas normal')),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _priority = value);
              },
            ),
            const SizedBox(height: 18),
            Card(
              color:
                  locationReady ? Colors.green.shade50 : Colors.orange.shade50,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          locationReady
                              ? Icons.location_on
                              : Icons.location_searching,
                          color: locationReady
                              ? Colors.green.shade700
                              : Colors.orange.shade800,
                          size: 28,
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text('Lokasi GPS Pelapor',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 16)),
                        ),
                        if (_loadingLocation)
                          const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(_locationMessage),
                    if (locationReady) ...[
                      const SizedBox(height: 8),
                      Text('Latitude: ${_latitude!.toStringAsFixed(6)}'),
                      Text('Longitude: ${_longitude!.toStringAsFixed(6)}'),
                      Text(
                          'Sumber: ${_locationSource == 'gps' ? 'GPS perangkat' : 'koordinat manual'}',
                          style: const TextStyle(
                              color: Colors.grey, fontSize: 12)),
                    ],
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _loadingLocation ? null : getCurrentLocation,
                      icon: const Icon(Icons.my_location),
                      label: const Text('Deteksi Ulang Lokasi'),
                    ),
                    const SizedBox(height: 6),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text('Isi koordinat manual'),
                      subtitle: const Text(
                          'Gunakan jika GPS gagal (contoh: -7.9666, 112.6326)'),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _latController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true, signed: true),
                                decoration: const InputDecoration(
                                  labelText: 'Latitude',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _lngController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true, signed: true),
                                decoration: const InputDecoration(
                                  labelText: 'Longitude',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FilledButton.tonalIcon(
                            onPressed: _useManualCoordinates,
                            icon: const Icon(Icons.check),
                            label: const Text('Pakai koordinat ini'),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _saving ? null : submitReport,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.send),
                label: Text(_saving ? 'Mengirim laporan...' : 'Kirim Laporan'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade700,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}