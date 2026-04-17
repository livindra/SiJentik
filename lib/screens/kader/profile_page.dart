import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sijentik/component/app_theme.dart';
import 'package:sijentik/screens/auth/login.dart';
import 'package:sijentik/api/api.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Map<String, dynamic>? user;
  Uint8List? _imageBytes;
  bool _isProfileImageError = false;
  final ImagePicker _picker = ImagePicker();

  bool isLoading = true;

  String? get _profileImageUrl {
    final photo = user?['profile_photo'];

    if (photo == null) return null;
    print("Profile photo path: $baseImageurl$photo");
    return baseImageurl + photo;
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // ==========================
  // GET PROFILE
  // ==========================
  Future<void> getProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getInt('id');

      if (userId == null || userId <= 0) {
        if (!mounted) return;

        setState(() {
          isLoading = false;
        });
        print("User ID tidak valid di local storage");
        return;
      }

      final response = await http.get(
        Uri.parse(
          "$baseUrl/profile",
        ).replace(queryParameters: {'user_id': userId.toString()}),
        headers: {"Accept": "application/json"},
      );

      print(response.statusCode);
      print(response.body);
      print("Users id: ${user?['id']}");

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (!mounted) return;

        setState(() {
          user = data['user'];
          isLoading = false;
          _isProfileImageError = false;
        });
      } else {
        print("Error API");

        if (!mounted) return;

        setState(() {
          isLoading = false;
        });
      }
    } catch (error) {
      print('Gagal mengambil profile: $error');

      if (!mounted) return;

      setState(() {
        isLoading = false;
      });
    }
  }

  // ==========================
  // PICK IMAGE
  // ==========================
  Future<void> _pickImage() async {
    final XFile? picked = await _picker.pickImage(source: ImageSource.gallery);

    if (picked != null) {
      final bytes = await picked.readAsBytes();

      if (!mounted) return;

      setState(() {
        _imageBytes = bytes;
        _isProfileImageError = false;
      });

      await uploadPhoto(picked, bytes);
    }
  }

  // ==========================
  // UPLOAD PHOTO
  // ==========================
  Future<void> uploadPhoto(XFile pickedFile, Uint8List bytes) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId =
          prefs.getInt('id') ?? int.tryParse(user?['id'].toString() ?? '');

      if (userId == null || userId <= 0) {
        debugPrint('Upload foto gagal: user_id tidak valid ($userId)');
        _showMessage('User ID tidak valid, silakan login ulang');
        return;
      }

      var request = http.MultipartRequest(
        "POST",
        Uri.parse("$baseUrl/upload-photo"),
      );
      print("upload image base url: $baseUrl/upload-photo");
      request.headers['Accept'] = 'application/json';

      request.fields['user_id'] = userId.toString();

      request.files.add(
        http.MultipartFile.fromBytes(
          'profile_photo',
          bytes,
          filename: pickedFile.name,
        ),
      );

      final response = await request.send();
      final responseBody = await response.stream.bytesToString();

      if (response.statusCode == 200 || response.statusCode == 201) {
        if (!mounted) return;

        setState(() {
          _imageBytes = null;
          _isProfileImageError = false;
        });
        await getProfile();
        _showMessage('Foto profil berhasil diperbarui');
      } else {
        debugPrint(
          'Upload foto gagal: status=${response.statusCode}, body=$responseBody',
        );
        _showMessage(
          responseBody.isNotEmpty ? responseBody : 'Gagal upload foto profil',
        );
      }
    } catch (error, stackTrace) {
      debugPrint('Upload foto exception: $error');
      debugPrintStack(stackTrace: stackTrace);
      _showMessage('Upload foto gagal: $error');
    }
  }

  @override
  void initState() {
    super.initState();
    getProfile();
  }

  // 🔥 Tambahan supaya refresh saat balik ke halaman ini
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    getProfile();
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // ======================
          // HEADER PROFILE
          // ======================
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.button, AppColors.button],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                // PHOTO
                CircleAvatar(
                  radius: 60,
                  backgroundColor: Colors.white,
                  backgroundImage: _imageBytes != null
                      ? MemoryImage(_imageBytes!)
                      : (_profileImageUrl != null && !_isProfileImageError)
                      ? NetworkImage('$_profileImageUrl')
                      : null,
                  onBackgroundImageError: (exception, stackTrace) {
                    debugPrint(
                      'Gagal load foto profil: url=$_profileImageUrl, error=$exception',
                    );
                    if (!_isProfileImageError && mounted) {
                      setState(() {
                        _isProfileImageError = true;
                      });
                    }
                  },
                  child:
                      (_profileImageUrl == null || _isProfileImageError) &&
                          _imageBytes == null
                      ? const Icon(Icons.person, size: 60)
                      : null,
                ),

                const SizedBox(height: 12),

                Text(
                  user!['name'],
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  user!['role'],
                  style: const TextStyle(color: Colors.white70),
                ),

                const SizedBox(height: 16),

                ElevatedButton.icon(
                  onPressed: _pickImage,
                  icon: const Icon(Icons.camera_alt),
                  label: const Text("Ubah Foto"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF206E97),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ======================
          // DETAIL PROFILE
          // ======================
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.email),
                  title: const Text("Email"),
                  subtitle: Text(user!['email']),
                ),

                const Divider(),

                ListTile(
                  leading: const Icon(Icons.home),
                  title: const Text("Alamat"),
                  subtitle: Text(user!['address'] ?? "-"),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ======================
          // LOGOUT
          // ======================
          Card(
            child: ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text("Logout", style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (context) => const LoginPage()),
                  (route) => false,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
