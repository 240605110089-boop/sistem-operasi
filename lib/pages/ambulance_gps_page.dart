
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/ambulance_location_service.dart';

class AmbulanceGpsPage extends StatefulWidget {
  const AmbulanceGpsPage({super.key});

  @override
  State<AmbulanceGpsPage> createState() =>
      _AmbulanceGpsPageState();
}

class _AmbulanceGpsPageState
    extends State<AmbulanceGpsPage> {
  final AmbulanceLocationService _gpsService =
      AmbulanceLocationService();

  bool _tracking = false;
  bool _loading = false;

  Future<void> _startTracking() async {
    if (_loading) return;

    setState(() => _loading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Silakan login terlebih dahulu.');
      }

      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (!userDoc.exists) {
        throw Exception('Data pengguna tidak ditemukan.');
      }

      final data = userDoc.data()!;
      final ambulanceId = data['ambulanceId'];

      if (ambulanceId == null ||
          ambulanceId.toString().isEmpty) {
        throw Exception(
          'Akun ini belum terhubung dengan data ambulans.',
        );
      }

      await _gpsService.startTracking(
        ambulanceId.toString(),
      );

      if (!mounted) return;

      setState(() {
        _tracking = true;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('GPS ambulans berhasil diaktifkan.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _stopTracking() async {
    await _gpsService.stopTracking();

    if (!mounted) return;

    setState(() {
      _tracking = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Pelacakan GPS dihentikan.'),
      ),
    );
  }

  @override
  void dispose() {
    _gpsService.stopTracking();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('GPS Ambulans'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                _tracking
                    ? Icons.location_on
                    : Icons.location_off,
                size: 90,
                color: _tracking
                    ? Colors.green
                    : Colors.grey,
              ),
              const SizedBox(height: 20),
              Text(
                _tracking
                    ? 'GPS Sedang Aktif'
                    : 'GPS Belum Aktif',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _tracking
                    ? 'Lokasi ambulans sedang dikirim ke sistem.'
                    : 'Aktifkan GPS untuk membagikan lokasi ambulans.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _loading
                      ? null
                      : (_tracking
                          ? _stopTracking
                          : _startTracking),
                  icon: Icon(
                    _tracking
                        ? Icons.stop
                        : Icons.play_arrow,
                  ),
                  label: Text(
                    _loading
                        ? 'Memproses...'
                        : (_tracking
                            ? 'Hentikan GPS'
                            : 'Aktifkan GPS'),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _tracking
                        ? Colors.red
                        : Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.all(16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
