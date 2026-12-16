import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';

import '../utils/app_constants.dart';
import 'firebase_service.dart';

/// Exception thrown when uploading files to Firebase Storage fails.
class StorageUploadException implements Exception {
  StorageUploadException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Service handling media uploads to Firebase Storage.
class StorageService {
  StorageService({FirebaseService? firebaseService})
      : _firebaseService = firebaseService ?? FirebaseService.instance;

  final FirebaseService _firebaseService;

  /// Uploads a user profile image [file] to Firebase Storage and returns
  /// its public download URL.
  Future<String> uploadProfileImage(File file) async {
    if (!_firebaseService.isInitialized) {
      throw StorageUploadException(
        _firebaseService.initializationError ??
            'Firebase is not configured. Add google-services.json or firebase_options.dart.',
      );
    }

    if (!await file.exists()) {
      throw StorageUploadException('Selected image file could not be found.');
    }

    try {
      final String extension = _extractExtension(file.path);
      final String fileName =
          'user_${DateTime.now().millisecondsSinceEpoch}.$extension';
      final Reference ref = _firebaseService.storage
          .ref()
          .child(AppConstants.profileImagesPath)
          .child(fileName);

      final SettableMetadata metadata = SettableMetadata(
        contentType: _contentTypeForExtension(extension),
      );

      final TaskSnapshot snapshot = await ref.putFile(file, metadata);
      return await snapshot.ref.getDownloadURL();
    } on FirebaseException catch (e) {
      throw StorageUploadException(_mapStorageError(e));
    } on SocketException {
      throw StorageUploadException(
        'No internet connection while uploading image. Please try again.',
      );
    } catch (e) {
      throw StorageUploadException('Image upload failed: $e');
    }
  }

  String _extractExtension(String path) {
    final int dotIndex = path.lastIndexOf('.');
    if (dotIndex == -1 || dotIndex == path.length - 1) {
      return 'jpg';
    }
    return path.substring(dotIndex + 1).toLowerCase();
  }

  String _contentTypeForExtension(String ext) {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'heic':
        return 'image/heic';
      default:
        return 'image/jpeg';
    }
  }

  String _mapStorageError(FirebaseException e) {
    switch (e.code) {
      case 'unauthorized':
      case 'permission-denied':
        return 'Permission denied by Firebase Storage security rules.';
      case 'canceled':
        return 'Image upload was cancelled.';
      case 'retry-limit-exceeded':
        return 'Network timeout while uploading image. Please try again.';
      default:
        return e.message ?? 'Failed to upload image to Firebase Storage.';
    }
  }
}
