
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class PenugasanSstfPage extends StatelessWidget {
  const PenugasanSstfPage({super.key});

  static const Color primaryColor = Color(0xFF1565C0);

  /// Menghitung jarak geografis menggunakan rumus Haversine.
  double hitungJarak(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const radiusBumiKm = 6371.0;

    final dLat = (lat2 - lat1) * math.pi / 180;
    final dLon = (lon2 - lon1) * math.pi / 180;

    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(lat1 * math.pi / 180) *
            math.cos(lat2 * math.pi / 180) *
            math.pow(math.sin(dLon / 2), 2);

    // Membatasi nilai agar tetap berada dalam rentang valid.
    final nilaiA = a.clamp(0.0, 1.0);
    final c = 2 * math.atan2(
      math.sqrt(nilaiA),
      math.sqrt(1 - nilaiA),
    );

    return radiusBumiKm * c;
  }

  String ambilTeks(
    Map<String, dynamic> data,
    String fieldUtama,
    String fieldAlternatif, {
    String fallback = '-',
  }) {
    final nilai = data[fieldUtama] ?? data[fieldAlternatif];

    if (nilai == null || nilai.toString().trim().isEmpty) {
      return fallback;
    }

    return nilai.toString();
  }

  void tampilkanPesan(BuildContext context, String pesan) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(pesan)),
    );
  }

  /// Memilih ambulans tersedia dengan jarak terpendek
  /// dari koordinat laporan.
  Future<void> tugaskanAmbulans(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>> laporan,
  ) async {
    final db = FirebaseFirestore.instance;
    final reportRef = db.collection('reports').doc(laporan.id);
    final dataLaporan = laporan.data();

    final latitude = dataLaporan['latitude'];
    final longitude = dataLaporan['longitude'];

    if (latitude is! num || longitude is! num) {
      tampilkanPesan(
        context,
        'Koordinat laporan tidak tersedia. '
        'Pastikan pelapor mengirim lokasi GPS.',
      );
      return;
    }

    if (dataLaporan['status'] == 'Selesai') {
      tampilkanPesan(context, 'Laporan ini sudah selesai.');
      return;
    }

    try {
      // Ambil ambulans yang tersedia.
      final ambulanceSnapshot = await db
          .collection('ambulances')
          .where('status', isEqualTo: 'Tersedia')
          .get();

      if (ambulanceSnapshot.docs.isEmpty) {
        if (context.mounted) {
          tampilkanPesan(
            context,
            'Tidak ada ambulans yang tersedia.',
          );
        }
        return;
      }

      // Hitung jarak setiap ambulans terhadap laporan.
      final List<Map<String, dynamic>> kandidat = [];

      for (final ambulance in ambulanceSnapshot.docs) {
        final dataAmbulans = ambulance.data();
        final lat = dataAmbulans['latitude'];
        final lon = dataAmbulans['longitude'];

        if (lat is! num || lon is! num) {
          continue;
        }

        final jarak = hitungJarak(
          latitude.toDouble(),
          longitude.toDouble(),
          lat.toDouble(),
          lon.toDouble(),
        );

        kandidat.add({
          'id': ambulance.id,
          'name': dataAmbulans['name'] ??
              dataAmbulans['nama'] ??
              'Ambulans tanpa nama',
          'jarak': jarak,
        });
      }

      if (kandidat.isEmpty) {
        if (context.mounted) {
          tampilkanPesan(
            context,
            'Koordinat ambulans belum tersedia di Firestore.',
          );
        }
        return;
      }

      // Urutkan dari jarak terpendek ke terjauh.
      kandidat.sort(
        (a, b) => (a['jarak'] as double)
            .compareTo(b['jarak'] as double),
      );

      final terpilih = kandidat.first;
      final ambulanceId = terpilih['id'] as String;
      final ambulanceName = terpilih['name'].toString();
      final jarak = terpilih['jarak'] as double;

      final ambulanceRef =
          db.collection('ambulances').doc(ambulanceId);

      // Verifikasi ulang sebelum menyimpan penugasan.
      await db.runTransaction((transaction) async {
        final reportSnapshot = await transaction.get(reportRef);
        final ambulanceSnapshot =
            await transaction.get(ambulanceRef);

        if (!reportSnapshot.exists || !ambulanceSnapshot.exists) {
          throw Exception(
            'Data laporan atau ambulans tidak ditemukan.',
          );
        }

        final dataTerbaru = reportSnapshot.data()!;
        final dataAmbulansTerbaru = ambulanceSnapshot.data()!;

        final statusLaporan =
            dataTerbaru['status'] ?? 'Menunggu';
        final ambulanceLama = dataTerbaru['ambulanceId'];
        final statusAmbulans =
            dataAmbulansTerbaru['status'] ?? '';

        if (statusLaporan == 'Selesai') {
          throw Exception('Laporan sudah selesai.');
        }

        if (ambulanceLama != null &&
            ambulanceLama.toString().isNotEmpty) {
          throw Exception(
            'Laporan sudah memiliki penugasan ambulans.',
          );
        }

        if (statusAmbulans != 'Tersedia') {
          throw Exception(
            'Ambulans sudah ditugaskan ke laporan lain. '
            'Silakan coba lagi.',
          );
        }

        transaction.update(reportRef, {
          'ambulanceId': ambulanceId,
          'ambulanceName': ambulanceName,
          'status': 'Ambulans ditugaskan',
          'distanceKm': jarak,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        transaction.update(ambulanceRef, {
          'status': 'Ditugaskan',
          'reportId': laporan.id,
        });
      });

      if (context.mounted) {
        tampilkanPesan(
          context,
          'Berhasil menugaskan $ambulanceName '
          'dengan jarak ${jarak.toStringAsFixed(2)} km.',
        );
      }
    } catch (e) {
      if (context.mounted) {
        tampilkanPesan(
          context,
          'Penugasan gagal: ${e.toString().replaceFirst('Exception: ', '')}',
        );
      }
    }
  }

  Color warnaPrioritas(String priority) {
    switch (priority) {
      case 'Q0':
        return Colors.red;
      case 'Q1':
        return Colors.orange;
      default:
        return Colors.blue;
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Penugasan Ambulans SSTF'),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: db.collection('reports').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Gagal memuat laporan. '
                  'Periksa koneksi dan aturan keamanan Firestore.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          // Hanya laporan yang belum selesai dan belum
          // memiliki ambulans yang ditampilkan.
          final reports = (snapshot.data?.docs ?? [])
              .where((report) {
            final data = report.data();
            final status = data['status'] ?? 'Menunggu';
            final ambulanceId = data['ambulanceId'];

            final belumDitugaskan = ambulanceId == null ||
                ambulanceId.toString().isEmpty;

            return status != 'Selesai' && belumDitugaskan;
          }).toList();

          // Laporan paling lama ditampilkan terlebih dahulu.
          reports.sort((a, b) {
            final aTime = a.data()['createdAt'];
            final bTime = b.data()['createdAt'];

            final aMillis = aTime is Timestamp
                ? aTime.millisecondsSinceEpoch
                : 0;
            final bMillis = bTime is Timestamp
                ? bTime.millisecondsSinceEpoch
                : 0;

            return aMillis.compareTo(bMillis);
          });

          if (reports.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      size: 52,
                      color: Colors.green,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Tidak ada laporan yang menunggu penugasan.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: reports.length,
            itemBuilder: (context, index) {
              final report = reports[index];
              final data = report.data();

              final priority =
                  data['priority']?.toString() ?? 'Q2';
              final status =
                  data['status']?.toString() ?? 'Menunggu';

              final location = ambilTeks(
                data,
                'location',
                'locationText',
                fallback: 'Lokasi tidak tersedia',
              );

              final detail = ambilTeks(
                data,
                'detail',
                'details',
                fallback: 'Tidak ada detail laporan',
              );

              final reporter = data['reporterName'] ??
                  data['reporterEmail'] ??
                  'Tidak diketahui';

              final latitude = data['latitude'];
              final longitude = data['longitude'];

              return Card(
                margin: const EdgeInsets.only(bottom: 14),
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.emergency,
                            color: warnaPrioritas(priority),
                            size: 30,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              location,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text('Pelapor: $reporter'),
                      const SizedBox(height: 6),
                      Text('Detail: $detail'),
                      const SizedBox(height: 8),
                      Text('Prioritas: $priority'),
                      const SizedBox(height: 6),
                      Text('Status: $status'),
                      if (latitude is num && longitude is num) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Koordinat: '
                          '${latitude.toStringAsFixed(6)}, '
                          '${longitude.toStringAsFixed(6)}',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () =>
                              tugaskanAmbulans(context, report),
                          icon: const Icon(Icons.local_shipping),
                          label: const Text(
                            'Pilih Ambulans Terdekat',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              vertical: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
