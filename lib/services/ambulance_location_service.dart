
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';

class AmbulanceLocationService {
  final FirebaseFirestore _db =
      FirebaseFirestore.instance;

  StreamSubscription<Position>? _subscription;

  Future<void> startTracking(String ambulanceId) async {
    if (_subscription != null) return;

    final enabled =
        await Geolocator.isLocationServiceEnabled();

    if (!enabled) {
      throw Exception('GPS perangkat belum aktif.');
    }

    LocationPermission permission =
        await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Izin lokasi tidak diberikan.');
    }

    const settings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10,
    );

    _subscription = Geolocator.getPositionStream(
      locationSettings: settings,
    ).listen((position) async {
      try {
        await _db
            .collection('ambulances')
            .doc(ambulanceId)
            .update({
          'lat': position.latitude,
          'lng': position.longitude,
          'latitude': position.latitude,
          'longitude': position.longitude,
          'locationUpdatedAt':
              FieldValue.serverTimestamp(),
        });

        print('Lokasi ambulans berhasil diperbarui.');
      } catch (e) {
        print('Gagal memperbarui GPS: $e');
      }
    });
  }

  Future<void> stopTracking() async {
    await _subscription?.cancel();
    _subscription = null;
  }
}
