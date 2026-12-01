import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
 
/// Halaman pilih lokasi: geser peta sampai pin merah (di tengah) berada
/// di tempat kejadian, lalu tekan "Pakai lokasi ini".
/// Mengembalikan [LatLng] lewat Navigator.pop.
class MapPickerPage extends StatefulWidget {
  final LatLng? initial;
  const MapPickerPage({super.key, this.initial});
 
  @override
  State<MapPickerPage> createState() => _MapPickerPageState();
}
 
class _MapPickerPageState extends State<MapPickerPage> {
  // Titik awal bila belum ada lokasi: Kota Malang.
  static const _defaultCenter = LatLng(-7.9666, 112.6326);
 
  final _map = MapController();
  final _search = TextEditingController();
 
  late LatLng _picked = widget.initial ?? _defaultCenter;
  bool _searching = false;
 
  @override
  void dispose() {
    _search.dispose();
    _map.dispose();
    super.dispose();
  }
 
  void _msg(String s) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }
 
  /// Cari nama tempat lewat Nominatim (OpenStreetMap).
  Future<void> _cari() async {
    final q = _search.text.trim();
    if (q.isEmpty || _searching) return;
 
    setState(() => _searching = true);
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': q,
        'format': 'jsonv2',
        'limit': '1',
        'countrycodes': 'id',
      });
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      final list = jsonDecode(res.body);
      if (list is List && list.isNotEmpty) {
        final lat = double.parse('${list.first['lat']}');
        final lon = double.parse('${list.first['lon']}');
        _map.move(LatLng(lat, lon), 17);
      } else {
        _msg('Tempat tidak ditemukan. Coba nama yang lebih lengkap.');
      }
    } catch (_) {
      _msg('Pencarian gagal. Geser peta secara manual.');
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }
 
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pilih Lokasi Kejadian'),
        backgroundColor: Colors.red.shade700,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: _picked,
              initialZoom: 16,
              onPositionChanged: (camera, hasGesture) {
                _picked = camera.center;
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.ambulance',
              ),
            ],
          ),
 
          // Pin tetap di tengah layar. Ujung pin menunjuk ke titik yang dipilih.
          IgnorePointer(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 40),
                child: Icon(Icons.location_pin,
                    size: 48, color: Colors.red.shade700),
              ),
            ),
          ),
 
          // Kolom pencarian
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(12),
              child: TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _cari(),
                decoration: InputDecoration(
                  hintText: 'Cari tempat (mis. Alun-Alun Malang)',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searching
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : IconButton(
                          icon: const Icon(Icons.arrow_forward),
                          onPressed: _cari,
                        ),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          ),
 
          // Tombol konfirmasi
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.pop(context, _picked),
                icon: const Icon(Icons.check),
                label: const Text('Pakai lokasi ini'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade700,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
