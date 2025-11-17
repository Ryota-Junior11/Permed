import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'home_screen.dart';

class CreateProfileScreen extends StatefulWidget {
  const CreateProfileScreen({super.key});

  @override
  State<CreateProfileScreen> createState() => _CreateProfileScreenState();
}

class _CreateProfileScreenState extends State<CreateProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  // Controllers
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _illnessController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _illnessController.dispose();
    super.dispose();
  }

  // Hàm lưu Profile
  Future<void> _saveProfile() async {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    setState(() { _isLoading = true; });

    try {
      // 1. Lấy UID của người dùng hiện tại
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception("Không tìm thấy người dùng. Vui lòng đăng nhập lại.");
      }
      final uid = user.uid;

      // 2. Chuẩn bị dữ liệu
      final profileData = {
        'name': _nameController.text.trim(),
        'age': int.parse(_ageController.text.trim()),
        'currentIllness': _illnessController.text.trim(),
        'createdAt': DateTime.now().toIso8601String(),
      };

      // 3. Ghi vào Realtime Database
      // Tạo một "node" (nhánh) mới trong "users" với uid của họ
      DatabaseReference profileRef =
      FirebaseDatabase.instance.ref('users/$uid/profile');

      await profileRef.set(profileData);

      // 4. Khi thành công, điều hướng đến HomeScreen
      // và XÓA TẤT CẢ màn hình trước đó (Auth, Profile) khỏi stack
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const HomeScreen()),
              (route) => false, // Xóa tất cả route
        );
      }

    } catch (err) {
      setState(() { _isLoading = false; });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Lỗi khi lưu: ${err.toString()}"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Tạo Hồ Sơ Của Bạn"),
        automaticallyImplyLeading: false, // Ẩn nút back
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  "Hãy cho chúng tôi biết về bạn",
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: "Tên của bạn"),
                  validator: (val) => val!.isEmpty ? "Vui lòng nhập tên" : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _ageController,
                  decoration: const InputDecoration(labelText: "Tuổi"),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (val) {
                    if (val == null || val.isEmpty) return "Vui lòng nhập tuổi";
                    if (int.tryParse(val) == null || int.parse(val) <= 0) {
                      return "Tuổi không hợp lệ";
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _illnessController,
                  decoration: const InputDecoration(labelText: "Bệnh hiện tại (nếu có)"),
                ),
                const SizedBox(height: 30),
                if (_isLoading)
                  const CircularProgressIndicator()
                else
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50),
                      backgroundColor: Colors.blueAccent,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _saveProfile,
                    child: const Text("Lưu và Bắt đầu"),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}