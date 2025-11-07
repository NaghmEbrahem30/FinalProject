import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ReportsMapPage extends StatefulWidget {
  const ReportsMapPage({super.key});

  @override
  State<ReportsMapPage> createState() => _ReportsMapPageState();
}

class _ReportsMapPageState extends State<ReportsMapPage> {
  final SupabaseClient supabase = Supabase.instance.client;
  Set<Marker> _markers = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchReports();
  }

  Future<void> _fetchReports() async {
    final data = await supabase.from('reports').select();
    final List reports = data as List;
    setState(() {
      _markers = reports.map((r) {
        return Marker(
          markerId: MarkerId(r['id'].toString()),
          position: LatLng(r['latitude'], r['longitude']),
          infoWindow: InfoWindow(
            title: r['priority'] ?? 'דיווח',
            snippet: r['description'] ?? '',
          ),
        );
      }).toSet();
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('כל הדיווחים על מפה')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : GoogleMap(
              initialCameraPosition: const CameraPosition(
                  target: LatLng(31.2518, 34.7913), zoom: 13),
              markers: _markers,
            ),
    );
  }
}
