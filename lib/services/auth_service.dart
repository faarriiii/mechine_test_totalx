import 'dart:async';
import 'dart:io' show SocketException;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

import 'firebase_service.dart';

/// Custom exception for authentication failures with user-friendly messages.
class AppAuthException implements Exception {
  AppAuthException(this.message, {this.isCanceled = false});

  final String message;
  final bool isCanceled;

  @override
  String toString() => message;
}

/// Service handling Firebase Authentication and Google Sign-In.
class AuthService {
  AuthService({FirebaseService? firebaseService, GoogleSignIn? googleSignIn})
    : _firebaseService = firebaseService ?? FirebaseService.instance,
      _googleSignIn = googleSignIn ?? GoogleSignIn.instance;

  final FirebaseService _firebaseService;
  final GoogleSignIn _googleSignIn;

  Future<void>? _googleInitFuture;

  /// Returns the currently signed-in Firebase user, or `null` if signed out
  /// or Firebase has not been configured yet.
  User? get currentUser {
    if (!_firebaseService.isInitialized) return null;
    return _firebaseService.auth.currentUser;
  }

  /// Emits authentication state changes from Firebase Auth.
  Stream<User?> get authStateChanges {
    if (!_firebaseService.isInitialized) {
      return Stream<User?>.value(null);
    }
    return _firebaseService.auth.authStateChanges();
  }

  Future<void> _ensureGoogleSignInInitialized() {
    return _googleInitFuture ??= _googleSignIn.initialize();
  }

  /// Signs in using Google Sign-In v7 and authenticates with Firebase Auth.
  Future<User?> signInWithGoogle() async {
    if (!_firebaseService.isInitialized) {
      throw AppAuthException(
        _firebaseService.initializationError ?? 'Firebase is not configured. Add google-services.json or firebase_options.dart.',
      );
    }

    try {
      if (kIsWeb) {
        final GoogleAuthProvider provider = GoogleAuthProvider()
          ..addScope('email');
        final UserCredential userCredential = await _firebaseService.auth
            .signInWithPopup(provider);
        return userCredential.user;
      }

      await _ensureGoogleSignInInitialized();

      final GoogleSignInAccount account = await _googleSignIn.authenticate();
      final String? idToken = account.authentication.idToken;

      if (idToken == null || idToken.isEmpty) {
        throw AppAuthException(
          'Unable to retrieve Google ID token. Check your Firebase SHA-1 and OAuth configuration.',
        );
      }

      // Request optional access token for email scope if available silently.
      String? accessToken;
      try {
        final authorization = await account.authorizationClient
            .authorizationForScopes(const <String>['email']);
        accessToken = authorization?.accessToken;
      } catch (_) {
        // Firebase Auth accepts idToken alone on Android/iOS.
      }

      final OAuthCredential credential = GoogleAuthProvider.credential(
        idToken: idToken,
        accessToken: accessToken,
      );

      final UserCredential userCredential = await _firebaseService.auth
          .signInWithCredential(credential);
      return userCredential.user;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        throw AppAuthException(
          'Google sign-in was cancelled.',
          isCanceled: true,
        );
      }
      throw AppAuthException(
        e.description ?? 'Google sign-in failed (${e.code.name}).',
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'popup-closed-by-user' ||
          e.code == 'cancelled-popup-request') {
        throw AppAuthException(
          'Google sign-in was cancelled.',
          isCanceled: true,
        );
      }
      throw AppAuthException(_mapFirebaseAuthError(e));
    } on SocketException {
      throw AppAuthException(
        'No internet connection. Please check your network and try again.',
      );
    } on AppAuthException {
      rethrow;
    } catch (e) {
      throw AppAuthException('Authentication failed: $e');
    }
  }

  /// Signs the user out of both Google Sign-In and Firebase Auth.
  Future<void> signOut() async {
    if (!kIsWeb) {
      try {
        await _ensureGoogleSignInInitialized();
        await _googleSignIn.signOut();
      } catch (_) {
        // Proceed to sign out of Firebase even if GoogleSignIn signOut fails.
      }
    }

    if (_firebaseService.isInitialized) {
      await _firebaseService.auth.signOut();
    }
  }

  String _mapFirebaseAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'network-request-failed':
        return 'Network error occurred. Please check your internet connection.';
      case 'account-exists-with-different-credential':
        return 'An account already exists with a different sign-in method.';
      case 'invalid-credential':
        return 'The Google sign-in credential is invalid or expired.';
      case 'user-disabled':
        return 'This user account has been disabled.';
      case 'operation-not-allowed':
        return 'Google Sign-In is not enabled in Firebase Authentication.';
      default:
        return e.message ?? 'Authentication failed. Please try again.';
    }
  }
}
