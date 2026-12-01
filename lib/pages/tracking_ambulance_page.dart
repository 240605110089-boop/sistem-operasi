
import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class TrackingAmbulancePage extends StatelessWidget {
  final String reportId;

  const TrackingAmbulancePage({
    super.key,
    required this.reportId,
  });

  double _distance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadius = 6371.0;

    final dLat = (lat2 - lat1) * math.pi / 180;
    final dLon = (lon2 - lon1) * math.pi / 180;

    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(lat1 * math.pi / 180) *
            math.cos(lat2 * math.pi / 180) *
            math.pow(math.sin(dLon / 2), 2);

    final c = 2 * math.atan2(
      math.sqrt(a),
      math.sqrt(1 - a),
    );

    return earthRadius * c;
  }

  double? _number(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tracking Ambulans'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('reports')
            .doc(reportId)
            .snapshots(),
        builder: (context, reportSnapshot) {
          if (reportSnapshot.hasError) {
            return const Center(
              child: Text('Gagal membaca data laporan.'),
            );
          }

          if (!reportSnapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final reportDoc = reportSnapshot.data!;

          if (!reportDoc.exists) {
            return const Center(
              child: Text('Laporan tidak ditemukan.'),
            );
          }

          final report =
              reportDoc.data() as Map<String, dynamic>;

          final ambulanceId =
              report['ambulanceId']?.toString();

          final reporterLat = _number(report['latitude']);
          final reporterLng = _number(report['longitude']);

          if (ambulanceId == null ||
              ambulanceId.isEmpty) {
            return const Center(
              child: Text(
                'Ambulans belum ditugaskan untuk laporan ini.',
              ),
            );
          }

          if (reporterLat == null || reporterLng == null) {
            return const Center(
              child: Text(
                'Koordinat lokasi laporan belum tersedia.',
              ),
            );
          }

          return StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance
                .collection('ambulances')
                .doc(ambulanceId)
                .snapshots(),
            builder: (context, ambulanceSnapshot) {
              if (ambulanceSnapshot.hasError) {
                return const Center(
                  child: Text('Gagal membaca lokasi ambulans.'),
                );
              }

              if (!ambulanceSnapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              final ambulanceDoc =
                  ambulanceSnapshot.data!;

              if (!ambulanceDoc.exists) {
                return const Center(
                  child: Text('Data ambulans tidak ditemukan.'),
                );
              }

              final ambulance =
                  ambulanceDoc.data() as Map<String, dynamic>;

              final ambulanceLat = _number(
                ambulance['lat'] ?? ambulance['latitude'],
              );

              final ambulanceLng = _number(
                ambulance['lng'] ?? ambulance['longitude'],
              );

              if (ambulanceLat == null ||
                  ambulanceLng == null) {
                return const Center(
                  child: Text(
                    'Lokasi GPS ambulans belum tersedia.',
                  ),
                );
              }

              final reporterPosition =
                  LatLng(reporterLat, reporterLng);

              final ambulancePosition =
                  LatLng(ambulanceLat, ambulanceLng);

              final distance = _distance(
                reporterLat,
                reporterLng,
                ambulanceLat,
                ambulanceLng,
              );

              // Estimasi kasar, bukan navigasi jalan.
              final eta = (distance * 1.3 / 30 * 60).ceil();

              final markers = <Marker>{
                Marker(
                  markerId: const MarkerId('pelapor'),
                  position: reporterPosition,
                  infoWindow: const InfoWindow(
                    title: 'Lokasi Pelapor',
                  ),
                ),
                Marker(
                  markerId: const MarkerId('ambulans'),
                  position: ambulancePosition,
                  infoWindow: InfoWindow(
                    title: ambulance['name']?.toString() ??
                        'Ambulans',
                  ),
                ),
              };

              return Column(
                children: [
                  Expanded(
                    child: GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: reporterPosition,
                        zoom: 13,
                      ),
                      markers: markers,
                      myLocationButtonEnabled: false,
                      mapToolbarEnabled: false,
                      onMapCreated: (controller) {
                        controller.animateCamera(
                          CameraUpdate.newLatLngBounds(
                            LatLngBounds(
                              southwest: LatLng(
                                math.min(
                                  reporterLat,
                                  ambulanceLat,
                                ),
                                math.min(
                                  reporterLng,
                                  ambulanceLng,
                                ),
                              ),
                              northeast: LatLng(
                                math.max(
                                  reporterLat,
                                  ambulanceLat,
                                ),
                                math.max(
                                  reporterLng,
                                  ambulanceLng,
                                ),
                              ),
                            ),
                            70,
                          ),
                        );
                      },
                    ),
                  ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Informasi Ambulans',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 15),
                        Text(
                          'Nama: ${ambulance['name'] ?? report['ambulanceName'] ?? 'Ambulans'}',
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Jarak garis lurus: ${distance.toStringAsFixed(2)} km',
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Estimasi kasar: $eta menit',
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Estimasi bukan waktu perjalanan berdasarkan rute jalan.',
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Status: ${report['status'] ?? 'Menunggu'}',
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
