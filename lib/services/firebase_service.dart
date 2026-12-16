import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';

/// Centralized Firebase initialization and instance provider.
class FirebaseService {
  FirebaseService._();

  static final FirebaseService instance = FirebaseService._();

  bool _initialized = false;
  String? _initializationError;

  bool get isInitialized => _initialized;
  String? get initializationError => _initializationError;

  /// Initializes Firebase with platform configuration.
  ///
  /// When Firebase configuration files (e.g. `google-services.json`,
  /// `GoogleService-Info.plist`, or `firebase_options.dart`) are missing,
  /// captures a clear error message instead of crashing at startup.
  Future<void> initialize({FirebaseOptions? options}) async {
    if (_initialized) return;

    try {
      if (Firebase.apps.isEmpty) {
        if (options != null) {
          await Firebase.initializeApp(options: options);
        } else {
          await Firebase.initializeApp();
        }
      }
      _initialized = true;
      _initializationError = null;
    } on FirebaseException catch (e) {
      _initialized = false;
      _initializationError = e.message ??
          'Firebase is not configured for this platform. '
              'Run `flutterfire configure` or add google-services.json.';
    } catch (e) {
      _initialized = false;
      _initializationError =
          'Firebase initialization failed: $e. '
          'Ensure Firebase config files are added to your project.';
    }
  }

  FirebaseAuth get auth {
    _ensureInitialized();
    return FirebaseAuth.instance;
  }

  FirebaseFirestore get firestore {
    _ensureInitialized();
    return FirebaseFirestore.instance;
  }

  FirebaseStorage get storage {
    _ensureInitialized();
    return FirebaseStorage.instance;
  }

  void _ensureInitialized() {
    if (!_initialized && Firebase.apps.isEmpty) {
      throw StateError(
        _initializationError ??
            'Firebase is not initialized. Call FirebaseService.instance.initialize() first.',
      );
    }
  }
}
