import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _usernameController = TextEditingController();
  File? _imageFile;
  String? _avatarUrl;
  final SupabaseClient supabase = Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  // טוען את פרטי המשתמש מה‑DB
  Future<void> _loadProfile() async {
    final user = supabase.auth.currentUser;
    if (user == null) return;

    final response = await supabase
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle(); // ❌ גרסה חדשה: לא צריך execute()

    if (response != null) {
      final data = response as Map<String, dynamic>;
      _usernameController.text = data['username'] ?? '';
      setState(() {
        _avatarUrl = data['avatar_url'];
      });
    }
  }

  // בחירת תמונה מהמכשיר
  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
        _avatarUrl = null; // מראה שתמונה חדשה נבחרה
      });
    }
  }

  // שמירת פרופיל והעלאת תמונה ל‑Supabase
  Future<void> _saveProfile() async {
    final user = supabase.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No user is currently logged in.')),
      );
      return;
    }

    String? imageUrl = _avatarUrl;

    if (_imageFile != null) {
      final fileExt = _imageFile!.path.split('.').last;
      final filePath = '${user.id}/profile.$fileExt';

      try {
        // מחיקה אם הקובץ כבר קיים
        await supabase.storage.from('avatars').remove([filePath]);
      } catch (_) {}

      try {
        // העלאה
        await supabase.storage.from('avatars').upload(filePath, _imageFile!);
        imageUrl = supabase.storage.from('avatars').getPublicUrl(filePath);
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to upload image: $e')),
        );
        return;
      }
    }

    try {
      await supabase.from('profiles').upsert({
        'id': user.id,
        'username': _usernameController.text,
        'avatar_url': imageUrl,
      });

      setState(() {
        _avatarUrl = imageUrl;
        _imageFile = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully!')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('An error occurred: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            GestureDetector(
              onTap: _pickImage,
              child: CircleAvatar(
                radius: 50,
                backgroundImage: _imageFile != null
                    ? FileImage(_imageFile!)
                    : (_avatarUrl != null
                        ? NetworkImage(_avatarUrl!)
                        : null) as ImageProvider<Object>?,
                child: _imageFile == null && _avatarUrl == null
                    ? const Icon(Icons.person, size: 50)
                    : null,
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _usernameController,
              decoration: const InputDecoration(labelText: 'Username'),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _saveProfile,
              child: const Text('Save Profile'),
            ),
          ],
        ),
      ),
    );
  }
}
