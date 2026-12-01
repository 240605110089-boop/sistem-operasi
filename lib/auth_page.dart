import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'auth_service.dart';

// Warna tampilan (ubah di sini bila perlu)
const _biru = Color(0xFF123499);
const _abu = Color(0xFFD9DBE3);

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final AuthService _authService = AuthService();

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isRegister = false;
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ===================== LOGIKA (tidak diubah) =====================

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    setState(() => _isLoading = true);

    try {
      if (_isRegister) {
        await _authService.register(
          name: _nameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );

        if (!mounted) return;

        _showMessage(
          'Registrasi berhasil. Akun Pelapor telah dibuat.',
        );
      } else {
        await _authService.login(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );

        // AuthGate di main.dart akan mendeteksi login
        // dan mengarahkan pengguna sesuai role Firebase.
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      _showMessage(_authErrorMessage(e));
    } catch (e) {
      if (!mounted) return;
      _showMessage(_generalErrorMessage(e));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _resetPassword() async {
    final email = _emailController.text.trim();

    if (email.isEmpty || !email.contains('@')) {
      _showMessage(
        'Masukkan alamat email yang valid terlebih dahulu.',
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await _authService.resetPassword(email);

      if (!mounted) return;

      _showMessage(
        'Jika email terdaftar, ikuti petunjuk reset password '
        'yang dikirim ke email tersebut.',
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      _showMessage(_authErrorMessage(e));
    } catch (e) {
      if (!mounted) return;
      _showMessage(_generalErrorMessage(e));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message)),
      );
  }

  String _authErrorMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'user-not-found':
      case 'invalid-credential':
        return 'Email atau password tidak sesuai.';
      case 'wrong-password':
        return 'Password yang dimasukkan salah.';
      case 'email-already-in-use':
        return 'Email sudah digunakan oleh akun lain.';
      case 'weak-password':
        return 'Password terlalu lemah. Gunakan password yang lebih kuat.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Coba kembali nanti.';
      case 'network-request-failed':
        return 'Koneksi internet bermasalah.';
      case 'operation-not-allowed':
        return 'Metode autentikasi email/password belum diaktifkan di Firebase.';
      case 'user-disabled':
        return 'Akun ini telah dinonaktifkan.';
      case 'invalid-verification-code':
        return 'Kode verifikasi tidak valid.';
      default:
        return e.message ?? 'Autentikasi gagal. Silakan coba kembali.';
    }
  }

  String _generalErrorMessage(Object error) {
    return 'Terjadi kesalahan. Periksa koneksi Firebase dan konfigurasi '
        'Firestore, lalu coba kembali.';
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Email wajib diisi.';
    }

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Masukkan format email yang valid.';
    }

    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password wajib diisi.';
    }

    if (_isRegister && value.length < 6) {
      return 'Password minimal 6 karakter.';
    }

    return null;
  }

  // ===================== TAMPILAN =====================

  Widget _lingkaran(double d, Color c) => Container(
        width: d,
        height: d,
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      );

  /// Kolom isian bergaya referensi: putih, sudut membulat, bayangan lembut.
  Widget _kolom({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    Iterable<String>? autofillHints,
    bool obscure = false,
    Widget? suffix,
    TextCapitalization capitalization = TextCapitalization.none,
    ValueChanged<String>? onSubmitted,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(25),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: TextFormField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboardType,
        autofillHints: autofillHints,
        textCapitalization: capitalization,
        enabled: !_isLoading,
        validator: validator,
        onFieldSubmitted: onSubmitted,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 14),
          prefixIcon: Icon(icon, color: Colors.grey.shade700, size: 20),
          suffixIcon: suffix,
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _biru, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.red.shade400),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.red.shade400, width: 1.5),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = m.min(MediaQuery.of(context).size.width, 520.0);

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // Lingkaran dekorasi: kanan atas dan kiri bawah
          Positioned(top: -b * 0.20, right: -b * 0.30, child: _lingkaran(b * 0.62, _abu)),
          Positioned(top: -b * 0.34, right: -b * 0.34, child: _lingkaran(b * 0.62, _biru)),
          Positioned(bottom: -b * 0.34, left: -b * 0.30, child: _lingkaran(b * 0.62, _abu)),
          Positioned(bottom: -b * 0.42, left: -b * 0.42, child: _lingkaran(b * 0.62, _biru)),

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(22, 26, 22, 16),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(235),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(30),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.emergency_rounded, color: Colors.red, size: 18),
                              const SizedBox(width: 6),
                              Text(
                                'AMBULANS TANGGAP DARURAT',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: Colors.grey.shade600,
                                  letterSpacing: 0.8,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            _isRegister ? 'DAFTAR' : 'MASUK',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                            ),
                          ),
                          if (_isRegister)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'Buat akun Pelapor baru',
                                style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey.shade700),
                              ),
                            ),
                          const SizedBox(height: 22),

                          if (_isRegister)
                            _kolom(
                              controller: _nameController,
                              hint: 'Nama lengkap',
                              icon: Icons.person_outline,
                              capitalization: TextCapitalization.words,
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Nama lengkap wajib diisi.';
                                }
                                if (value.trim().length < 2) {
                                  return 'Nama minimal 2 karakter.';
                                }
                                return null;
                              },
                            ),

                          _kolom(
                            controller: _emailController,
                            hint: 'Email',
                            icon: Icons.email_outlined,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            validator: _validateEmail,
                          ),

                          _kolom(
                            controller: _passwordController,
                            hint: 'Password',
                            icon: Icons.lock_outline,
                            obscure: _obscurePassword,
                            autofillHints: _isRegister
                                ? const [AutofillHints.newPassword]
                                : const [AutofillHints.password],
                            validator: _validatePassword,
                            onSubmitted: (_) {
                              if (!_isLoading) _submit();
                            },
                            suffix: IconButton(
                              tooltip: _obscurePassword ? 'Tampilkan password' : 'Sembunyikan password',
                              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 20,
                              ),
                            ),
                          ),

                          const SizedBox(height: 4),

                          SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: ElevatedButton(
                              onPressed: _isLoading ? null : _submit,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _biru,
                                foregroundColor: Colors.white,
                                shape: const StadiumBorder(),
                                elevation: 3,
                              ),
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      _isRegister ? 'DAFTAR SEBAGAI PELAPOR' : 'MASUK',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1,
                                      ),
                                    ),
                            ),
                          ),

                          if (!_isRegister)
                            Center(
                              child: TextButton(
                                onPressed: _isLoading ? null : _resetPassword,
                                child: Text(
                                  'Lupa password?',
                                  style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                                ),
                              ),
                            ),

                          Center(
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  _isRegister ? 'Sudah punya akun?' : 'Belum punya akun?',
                                  style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                                ),
                                TextButton(
                                  onPressed: _isLoading
                                      ? null
                                      : () {
                                          setState(() {
                                            _isRegister = !_isRegister;
                                            _formKey.currentState?.reset();
                                            _passwordController.clear();
                                          });
                                        },
                                  child: Text(
                                    _isRegister ? 'MASUK' : 'DAFTAR',
                                    style: const TextStyle(
                                      color: _biru,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                    ),
                                  ),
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
          ),
        ],
      ),
    );
  }
}