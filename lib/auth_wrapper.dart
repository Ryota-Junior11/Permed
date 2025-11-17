import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart'; // <-- THÊM
import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/create_profile_screen.dart'; // <-- THÊM

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  // --- HÀM MỚI: Kiểm tra Profile ---
  // Hàm này sẽ kiểm tra xem profile có tồn tại trong RTDB không
  Future<bool> _checkProfileExists(String uid) async {
    try {
      final snapshot =
      await FirebaseDatabase.instance.ref('users/$uid/profile').get();
      return snapshot.exists; // Trả về true nếu /profile tồn tại
    } catch (e) {
      // Nếu có lỗi, cứ coi như chưa có profile
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnapshot) {

        // 1. Đang kiểm tra trạng thái đăng nhập...
        if (authSnapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        // 2. Nếu CHƯA đăng nhập -> Mở màn hình Auth
        if (!authSnapshot.hasData || authSnapshot.data == null) {
          return const AuthScreen();
        }

        // 3. Nếu ĐÃ đăng nhập...
        // ... chúng ta phải kiểm tra xem họ đã có profile chưa?
        // Chúng ta dùng một FutureBuilder lồng bên trong
        final uid = authSnapshot.data!.uid;

        return FutureBuilder<bool>(
          future: _checkProfileExists(uid), // Gọi hàm check
          builder: (context, profileSnapshot) {

            // 3a. Đang kiểm tra profile...
            if (profileSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            }

            // 3b. Kiểm tra lỗi (ví dụ: mất mạng)
            if (profileSnapshot.hasError) {
              return const Scaffold(body: Center(child: Text("Lỗi tải hồ sơ.")));
            }

            // 3c. Lấy kết quả
            final bool profileExists = profileSnapshot.data ?? false;

            if (profileExists) {
              // Đã đăng nhập VÀ có profile -> Vào app
              return const HomeScreen();
            } else {
              // Đã đăng nhập NHƯNG chưa có profile (lần đầu) -> Tạo profile
              return const CreateProfileScreen();
            }
          },
        );
      },
    );
  }
}