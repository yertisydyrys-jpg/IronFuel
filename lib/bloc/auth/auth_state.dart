import 'package:equatable/equatable.dart';

abstract class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {
  const AuthInitial();
}

class AuthLoading extends AuthState {
  const AuthLoading();
}

class AuthRegistrationNeedsConfirmation extends AuthState {
  const AuthRegistrationNeedsConfirmation(this.email);

  final String email;

  @override
  List<Object?> get props => [email];
}

class AuthSuccess extends AuthState {
  const AuthSuccess({
    required this.username,
    required this.email,
    this.isAdmin = false,
  });

  final String username;
  final String email;
  final bool isAdmin;

  @override
  List<Object?> get props => [username, email, isAdmin];
}

class AuthError extends AuthState {
  const AuthError(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
