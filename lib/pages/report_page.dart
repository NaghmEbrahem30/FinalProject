import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import 'reports_map_page.dart'; // דף להצגת דיווחים על מפה

class ReportPage extends StatefulWidget {
  const ReportPage({super.key});

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  final _descriptionController = TextEditingController();
  String? _priority;
  File? _imageFile;
  LatLng? _selectedLocation;
  String? _address;

  final SupabaseClient supabase = Supabase.instance.client;
  final ImagePicker _picker = ImagePicker();
  final LatLng _beershebaCenter = const LatLng(31.2518, 34.7913);

  GoogleMapController? _mapController;

  // בחירת תמונה
  Future<void> _pickImage() async {
    final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() => _imageFile = File(pickedFile.path));
    }
  }

  // הפיכת קואורדינטות לכתובת
  Future<void> _getAddressFromLatLng(LatLng latLng) async {
    try {
      final placemarks =
          await placemarkFromCoordinates(latLng.latitude, latLng.longitude);
    final place = placemarks.first;
      setState(() {
        _address =
            "${place.street ?? ''}, ${place.locality ?? ''}, ${place.country ?? ''}";
      });
    } catch (e) {
      setState(() => _address = "כתובת לא זמינה");
    }
  }

  // שליחת הדיווח
  Future<void> _submitReport() async {
    final user = supabase.auth.currentUser;
    if (user == null || _selectedLocation == null || _priority == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('אנא מלא את כל השדות')),
      );
      return;
    }

    String? imageUrl;
    if (_imageFile != null) {
      final fileExt = _imageFile!.path.split('.').last;
      final filePath =
          'reports/${user.id}/${DateTime.now().millisecondsSinceEpoch}.$fileExt';

      try {
        await supabase.storage.from('reports').upload(filePath, _imageFile!);
        imageUrl = supabase.storage.from('reports').getPublicUrl(filePath);
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('שגיאה בהעלאת תמונה: $e')),
        );
        return;
      }
    }

    await supabase.from('reports').insert({
      'user_id': user.id,
      'description': _descriptionController.text,
      'priority': _priority,
      'image_url': imageUrl,
      'latitude': _selectedLocation!.latitude,
      'longitude': _selectedLocation!.longitude,
     
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('הדיווח נשלח בהצלחה!')),
    );

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('דיווח מפגע בבאר שבע'),
        actions: [
          IconButton(
            icon: const Icon(Icons.map_rounded),
            tooltip: 'הצג דיווחים על מפה',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ReportsMapPage()),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // מפה
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                height: 300,
                child: GoogleMap(
                  initialCameraPosition:
                      CameraPosition(target: _beershebaCenter, zoom: 14),
                  onMapCreated: (controller) => _mapController = controller,
                  onTap: (latLng) {
                    setState(() => _selectedLocation = latLng);
                    _getAddressFromLatLng(latLng);
                  },
                  markers: _selectedLocation != null
                      ? {
                          Marker(
                            markerId: const MarkerId('selected'),
                            position: _selectedLocation!,
                          )
                        }
                      : {},
                ),
              ),
            ),
            const SizedBox(height: 16),

            // הצגת כתובת
            if (_address != null)
              Card(
                color: Colors.grey[100],
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Icon(Icons.location_on, color: Colors.red),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(_address!,
                              style: const TextStyle(fontSize: 15))),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 16),

            // תיאור המפגע
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(
                  controller: _descriptionController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'תיאור המפגע',
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // בחירת רמת דחיפות
            DropdownButtonFormField<String>(
              value: _priority,
              hint: const Text('בחר רמת דחיפות'),
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.grey[100],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              items: const [
                DropdownMenuItem(value: 'Low', child: Text('נמוכה')),
                DropdownMenuItem(value: 'Medium', child: Text('בינונית')),
                DropdownMenuItem(value: 'High', child: Text('גבוהה')),
              ],
              onChanged: (val) => setState(() => _priority = val),
            ),
            const SizedBox(height: 16),

            // העלאת תמונה
            ElevatedButton.icon(
              onPressed: _pickImage,
              icon: const Icon(Icons.camera_alt_rounded),
              label: const Text('בחר תמונה'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                padding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
              ),
            ),
            if (_imageFile != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(_imageFile!, height: 160),
                ),
              ),
            const SizedBox(height: 20),

            // כפתור שליחה
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _submitReport,
                icon: const Icon(Icons.send_rounded),
                label: const Text('שלח דיווח'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orangeAccent,
                  padding:
                      const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  textStyle: const TextStyle(fontSize: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
