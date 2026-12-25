import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  SupabaseClient get _client => Supabase.instance.client;

  Future<AuthResponse> register(String email, String password, String fullName) {
    return _client.auth.signUp(email: email, password: password, data: {'full_name': fullName});
  }

  Future<AuthResponse> login(String email, String password) {
    return _client.auth.signInWithPassword(email: email, password: password);
  }

  Future<void> sendPasswordReset(String email) {
    return _client.auth.resetPasswordForEmail(email);
  }

  Future<void> resendVerification(String email) {
    return _client.auth.resend(type: OtpType.signup, email: email);
  }

  Future<bool> signInWithGoogle() async {
    return _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: kIsWeb ? null : 'io.foodlens.app://login-callback',
    );
  }

  Future<void> logout() => _client.auth.signOut();
}
