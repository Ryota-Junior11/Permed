import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  // Lấy instance của Firebase Auth
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final _formKey = GlobalKey<FormState>();

  // Biến state
  bool _isLoginMode = true; // True = Đăng nhập, False = Đăng ký
  bool _isLoading = false;

  // Controllers
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  // --- THÊM CONTROLLER MỚI ---
  final TextEditingController _confirmPasswordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose(); // <-- THÊM VÀO DISPOSE
    super.dispose();
  }

  // Hàm xử lý chính khi nhấn nút
  Future<void> _submitAuthForm() async {
    // 1. Validate form
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) {
      return; // Dừng nếu form không hợp lệ
    }

    // Đóng bàn phím
    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
    });

    try {
      if (_isLoginMode) {
        // --- CHẾ ĐỘ ĐĂNG NHẬP ---
        await _auth.signInWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );
      } else {
        // --- CHẾ ĐỘ ĐĂNG KÝ ---
        // (Logic validator đã kiểm tra 2 mật khẩu khớp nhau)
        await _auth.createUserWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );
      }

    } on FirebaseAuthException catch (err) {
      String message = "Đã xảy ra lỗi. Vui lòng thử lại.";
      if (err.message != null) {
        message = err.message!;
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }

      setState(() {
        _isLoading = false;
      });
    } catch (err) {
      // Xử lý các lỗi khác
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(err.toString()),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Hàm chuyển đổi chế độ
  void _toggleAuthMode() {
    setState(() {
      _isLoginMode = !_isLoginMode;
      _formKey.currentState?.reset(); // Xóa lỗi validation cũ
      _confirmPasswordController.clear(); // Xóa text trong ô confirm
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blueAccent,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Card(
            elevation: 8,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min, // Cho Card co lại
                  children: [
                    // Tiêu đề
                    Text(
                      _isLoginMode ? "Đăng nhập" : "Đăng ký tài khoản",
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 20),

                    // Ô nhập Email
                    TextFormField(
                      controller: _emailController,
                      key: const ValueKey('email'),
                      autocorrect: false,
                      enableSuggestions: false,
                      textCapitalization: TextCapitalization.none,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: "Địa chỉ Email",
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.email),
                      ),
                      validator: (value) {
                        if (value == null || !value.contains('@')) {
                          return "Vui lòng nhập email hợp lệ.";
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Ô nhập Mật khẩu
                    TextFormField(
                      controller: _passwordController,
                      key: const ValueKey('password'),
                      obscureText: true, // Ẩn mật khẩu
                      decoration: const InputDecoration(
                        labelText: "Mật khẩu",
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.lock),
                      ),
                      validator: (value) {
                        if (value == null || value.length < 6) {
                          return "Mật khẩu phải có ít nhất 6 ký tự.";
                        }
                        return null;
                      },
                    ),

                    // --- BẮT ĐẦU THÊM MỚI ---
                    // Chỉ hiển thị ô này khi ở chế độ Đăng ký
                    if (!_isLoginMode)
                      Padding(
                        padding: const EdgeInsets.only(top: 16.0), // Thêm khoảng cách
                        child: TextFormField(
                          controller: _confirmPasswordController,
                          key: const ValueKey('confirm_password'),
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: "Xác nhận Mật khẩu",
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.lock_outline),
                          ),
                          validator: (value) {
                            // Validator này chỉ chạy khi !_isLoginMode
                            if (value != _passwordController.text) {
                              return "Mật khẩu không khớp.";
                            }
                            return null;
                          },
                        ),
                      ),
                    // --- KẾT THÚC THÊM MỚI ---

                    const SizedBox(height: 24),

                    // Nút bấm chính
                    if (_isLoading)
                      const CircularProgressIndicator()
                    else
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 50),
                          backgroundColor: Colors.blueAccent,
                          foregroundColor: Theme.of(context).colorScheme.onPrimary,
                        ),
                        onPressed: _submitAuthForm,
                        child: Text(_isLoginMode ? "Đăng nhập" : "Đăng ký"),
                      ),

                    const SizedBox(height: 12),

                    // Nút chuyển đổi (Giữ nguyên RichText của bạn)
                    if (!_isLoading)
                      RichText(
                        text: TextSpan(
                          style: TextStyle(color: Theme.of(context).textTheme.bodyLarge?.color),
                          children: [
                            TextSpan(
                              text: _isLoginMode ? 'Chưa có tài khoản? ' : 'Đã có tài khoản? ',
                            ),
                            TextSpan(
                              text: _isLoginMode ? 'Đăng ký ngay' : 'Đăng nhập',
                              style: TextStyle(
                                  color: Colors.blue.shade900,
                                  fontWeight: FontWeight.bold),
                              recognizer: TapGestureRecognizer()
                                ..onTap = _toggleAuthMode,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}