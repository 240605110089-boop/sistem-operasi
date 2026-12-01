import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Peran yang boleh diperoleh lewat pendaftaran mandiri.
  /// Peran operator dan admin hanya boleh diberikan lewat Firebase Console atau oleh admin.
  static const String defaultRole = 'pelapor';

  DocumentReference<Map<String, dynamic>> _userRef(String uid) =>
      _db.collection('users').doc(uid);

  // ===================== LOGIN =====================

  Future<UserCredential> login({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    // Akun yang dibuat lewat Console bisa belum punya profil di Firestore.
    // Buat profil dasar (peran pelapor) agar aplikasi tidak menemukan data kosong.
    final user = credential.user;
    if (user != null) {
      await ensureProfile(user);
    }

    return credential;
  }

  // ===================== REGISTRASI =====================

  Future<UserCredential> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = credential.user;

    if (user == null) {
      throw Exception('User gagal dibuat.');
    }

    try {
      // Simpan nama di Firebase Authentication
      await user.updateDisplayName(name.trim());

      // Buat profil pengguna di Firestore (selalu berperan pelapor)
      await _userRef(user.uid).set({
        'name': name.trim(),
        'email': email.trim(),
        'role': defaultRole,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      // Batalkan akun agar tidak ada akun tanpa profil dan bisa mendaftar ulang.
      try {
        await user.delete();
      } catch (_) {
        await _auth.signOut();
      }
      rethrow;
    }

    return credential;
  }

  // ===================== PROFIL DAN PERAN =====================

  /// Membuat dokumen users/{uid} (peran pelapor) bila belum ada.
  Future<void> ensureProfile(User user) async {
    final ref = _userRef(user.uid);
    final snap = await ref.get();

    if (!snap.exists) {
      await ref.set({
        'name': user.displayName ?? '',
        'email': user.email ?? '',
        'role': defaultRole,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  /// Peran pengguna saat ini (null jika belum ada profil).
  Future<String?> getRole([String? uid]) async {
    final id = uid ?? _auth.currentUser?.uid;
    if (id == null) return null;

    final snap = await _userRef(id).get();
    final role = snap.data()?['role'];
    return role is String ? role : null;
  }

  /// Memantau peran secara langsung. Berguna untuk AuthGate agar menunggu
  /// profil selesai ditulis setelah registrasi.
  Stream<String?> roleStream(String uid) {
    return _userRef(uid).snapshots().map((snap) {
      final role = snap.data()?['role'];
      return role is String ? role : null;
    });
  }

  // ===================== LAINNYA =====================

  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(
      email: email.trim(),
    );
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  User? get currentUser => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();
}