import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../services/auth_service.dart';

/// ViewModel managing authentication state and Google Sign-In flow.
class AuthViewModel extends ChangeNotifier {
  AuthViewModel({AuthService? authService})
      : _authService = authService ?? AuthService() {
    _currentUser = _authService.currentUser;
    _isLoggedIn = _currentUser != null;
    _authSubscription = _authService.authStateChanges.listen(_onAuthChanged);
  }

  final AuthService _authService;
  StreamSubscription<User?>? _authSubscription;

  bool _isLoading = false;
  bool _isLoggedIn = false;
  String? _errorMessage;
  User? _currentUser;

  bool get isLoading => _isLoading;
  bool get isLoggedIn => _isLoggedIn;
  String? get errorMessage => _errorMessage;
  User? get currentUser => _currentUser;

  void _onAuthChanged(User? user) {
    final bool loggedInNow = user != null;
    if (_currentUser?.uid == user?.uid && _isLoggedIn == loggedInNow) {
      return;
    }
    _currentUser = user;
    _isLoggedIn = loggedInNow;
    notifyListeners();
  }

  /// Triggers Google Sign-In and updates loading/error states.
  Future<bool> signInWithGoogle() async {
    if (_isLoading) return false;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final User? user = await _authService.signInWithGoogle();
      _currentUser = user;
      _isLoggedIn = user != null;
      _isLoading = false;
      notifyListeners();
      return _isLoggedIn;
    } on AppAuthException catch (e) {
      _isLoading = false;
      _errorMessage = e.isCanceled ? null : e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Unexpected authentication error: $e';
      notifyListeners();
      return false;
    }
  }

  /// Signs out the current user and clears session state.
  Future<void> signOut() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authService.signOut();
      _currentUser = null;
      _isLoggedIn = false;
    } catch (e) {
      _errorMessage = 'Failed to sign out: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}

