import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthException, PostgrestException, SupabaseClient, User;

import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  AuthCubit(this._client) : super(const AuthInitial()) {
    final user = _client.auth.currentUser;
    if (user != null) {
      _emitAuthenticatedUser(user);
    }
  }

  final SupabaseClient _client;

  Future<void> login(String email, String password) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty || password.isEmpty) {
      emit(const AuthError('Please enter your email and password'));
      return;
    }

    emit(const AuthLoading());

    try {
      final response = await _client.auth.signInWithPassword(
        email: trimmedEmail,
        password: password,
      );
      final user = response.user;
      if (user == null) {
        emit(const AuthError('Sign in succeeded without a user session.'));
        return;
      }
      await _emitAuthenticatedUser(user);
    } on AuthException catch (error) {
      emit(AuthError(error.message));
    } on PostgrestException catch (error) {
      emit(AuthError(error.message));
    }
  }

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim();
    if (fullName.trim().isEmpty || trimmedEmail.isEmpty || password.isEmpty) {
      emit(const AuthError('Please complete all required fields.'));
      return;
    }

    emit(const AuthLoading());
    try {
      final response = await _client.auth.signUp(
        email: trimmedEmail,
        password: password,
        data: {'full_name': fullName.trim()},
      );
      final user = response.user;
      if (user == null) {
        emit(const AuthError('Account creation did not return a user.'));
        return;
      }
      if (response.session == null) {
        emit(AuthRegistrationNeedsConfirmation(trimmedEmail));
        return;
      }
      await _emitAuthenticatedUser(user);
    } on AuthException catch (error) {
      emit(AuthError(error.message));
    } on PostgrestException catch (error) {
      emit(AuthError(error.message));
    }
  }

  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
      emit(const AuthInitial());
    } on AuthException catch (error) {
      emit(AuthError(error.message));
    }
  }

  Future<void> _emitAuthenticatedUser(User user) async {
    try {
      final profile = await _client
          .from('profiles')
          .select('role')
          .eq('id', user.id)
          .maybeSingle();
      emit(
        AuthSuccess(
          username:
              user.userMetadata?['full_name'] as String? ??
              user.email?.split('@').first ??
              'Athlete',
          email: user.email ?? '',
          isAdmin: profile?['role'] == 'admin',
        ),
      );
    } on PostgrestException catch (error) {
      emit(AuthError(error.message));
    }
  }
}
