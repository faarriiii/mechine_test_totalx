import 'dart:convert';
import 'dart:io' show SocketException;
import 'dart:math';

import 'package:flutter/foundation.dart' show Uint8List, visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../utils/cloudinary_config.dart';
import 'firebase_service.dart';

/// Exception thrown when uploading an image to Cloudinary fails.
class CloudinaryUploadException implements Exception {
  CloudinaryUploadException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Result returned after a successful Cloudinary image upload.
class CloudinaryUploadResult {
  const CloudinaryUploadResult({
    required this.secureUrl,
    required this.publicId,
  });

  final String secureUrl;
  final String publicId;
}

/// Service handling direct unsigned Cloudinary image uploads for Android & Web.
class CloudinaryService {
  CloudinaryService({
    FirebaseService? firebaseService,
    http.Client? httpClient,
    String? cloudName,
    String? uploadPreset,
    this.requireFirebaseAuth = true,
  }) : _firebaseService = firebaseService ?? FirebaseService.instance,
       _httpClient = httpClient ?? http.Client(),
       _cloudName = cloudName ?? CloudinaryConfig.cloudName,
       _uploadPreset = uploadPreset ?? CloudinaryConfig.uploadPreset;

  final FirebaseService _firebaseService;
  final http.Client _httpClient;
  final String _cloudName;
  final String _uploadPreset;

  @visibleForTesting
  final bool requireFirebaseAuth;

  final Random _random = Random();

  /// Validates whether [url] is a well-formed HTTP/HTTPS image URL.
  static bool isValidImageUrl(String? url) {
    final String trimmed = url?.trim() ?? '';
    if (trimmed.isEmpty) return false;
    final Uri? uri = Uri.tryParse(trimmed);
    return uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
  }

  /// Uploads [file] (using pre-read [bytes] on Web or fallback) directly to
  /// Cloudinary using an unsigned `upload_preset` under `totalx/users`.
  Future<CloudinaryUploadResult> uploadProfileImage(
    XFile file, {
    Uint8List? bytes,
  }) async {
    if (requireFirebaseAuth) {
      if (!_firebaseService.isInitialized) {
        throw CloudinaryUploadException(
          _firebaseService.initializationError ?? 'Firebase is not configured. Add google-services.json or firebase_options.dart.',
        );
      }
      if (_firebaseService.auth.currentUser == null) {
        throw CloudinaryUploadException(
          'Please sign in with Google before uploading a profile image.',
        );
      }
    }

    final String cloudName = _cloudName.trim();
    final String uploadPreset = _uploadPreset.trim();
    if (cloudName.isEmpty) {
      throw CloudinaryUploadException('Cloudinary cloud name is missing.');
    }
    if (uploadPreset.isEmpty) {
      throw CloudinaryUploadException(
        'Cloudinary upload preset is missing. Set CloudinaryConfig.uploadPreset '
        'in lib/utils/cloudinary_config.dart.',
      );
    }

    try {
      // Step 1: Read the image bytes (works identically on Web and Android).
      final Uint8List resolvedBytes = bytes ?? await file.readAsBytes();
      if (resolvedBytes.isEmpty) {
        throw CloudinaryUploadException('Selected image file is empty.');
      }

      // Step 2: Build a unique public ID and Cloudinary upload URL.
      final String extension = _resolveExtension(file);
      final String publicId = _generateUniquePublicId();
      final Uri uploadUri = Uri.parse(
        'https://api.cloudinary.com/v1_1/$cloudName/image/upload',
      );

      // Step 3: Create the unsigned HTTP multipart POST request.
      final http.MultipartRequest request = http.MultipartRequest(
        'POST',
        uploadUri,
      );
      request.fields['upload_preset'] = uploadPreset;
      request.fields['folder'] = CloudinaryConfig.folder;
      request.fields['public_id'] = publicId;
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          resolvedBytes,
          filename: '$publicId.$extension',
        ),
      );

      // Step 4: Send the upload request and read the JSON response.
      final http.StreamedResponse streamedResponse = await _httpClient.send(
        request,
      );
      final http.Response response = await http.Response.fromStream(
        streamedResponse,
      );

      final Map<String, dynamic> decoded = _decodeJsonMap(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final String? secureUrl = decoded['secure_url'] as String?;
        final String? returnedPublicId = decoded['public_id'] as String?;

        if (secureUrl == null || secureUrl.isEmpty) {
          throw CloudinaryUploadException(
            'Cloudinary did not return a secure_url.',
          );
        }

        final String finalPublicId =
            (returnedPublicId != null && returnedPublicId.isNotEmpty)
            ? returnedPublicId
            : '${CloudinaryConfig.folder}/$publicId';

        return CloudinaryUploadResult(
          secureUrl: secureUrl,
          publicId: finalPublicId,
        );
      }

      // Step 5: Show a clear message if Cloudinary rejected the upload.
      final dynamic errorObj = decoded['error'];
      String? serverMessage;
      if (errorObj is Map<String, dynamic>) {
        serverMessage = errorObj['message'] as String?;
      }

      if (serverMessage != null &&
          serverMessage.toLowerCase().contains('preset')) {
        throw CloudinaryUploadException(
          'Cloudinary upload preset "$uploadPreset" was not found for cloud '
          '"$cloudName". Create an Unsigned upload preset named '
          '"$uploadPreset" in Cloudinary Console -> Settings -> Upload -> Upload presets.',
        );
      }

      if (serverMessage != null && serverMessage.isNotEmpty) {
        throw CloudinaryUploadException(
          'Cloudinary upload failed: $serverMessage',
        );
      }
      throw CloudinaryUploadException(
        'Cloudinary upload failed (HTTP ${response.statusCode}).',
      );
    } on CloudinaryUploadException {
      rethrow;
    } on SocketException {
      throw CloudinaryUploadException(
        'No internet connection while uploading image. Please check your network.',
      );
    } on http.ClientException catch (e) {
      throw CloudinaryUploadException(
        'Network error while uploading image to Cloudinary: ${e.message}',
      );
    } catch (e) {
      throw CloudinaryUploadException('Image upload failed: $e');
    }
  }

  String _generateUniquePublicId() {
    final int timestamp = DateTime.now().microsecondsSinceEpoch;
    final String randomPart = _random
        .nextInt(0xFFFFFF)
        .toRadixString(16)
        .padLeft(6, '0');
    return 'user_${timestamp}_$randomPart';
  }

  String _resolveExtension(XFile file) {
    final String? mime = file.mimeType?.trim().toLowerCase();
    switch (mime) {
      case 'image/png':
        return 'png';
      case 'image/webp':
        return 'webp';
      case 'image/gif':
        return 'gif';
      case 'image/heic':
        return 'heic';
      case 'image/jpeg':
      case 'image/jpg':
        return 'jpg';
    }

    final String source = file.name.isNotEmpty ? file.name : file.path;
    final int queryIndex = source.indexOf('?');
    final String clean = queryIndex == -1
        ? source
        : source.substring(0, queryIndex);
    final int dotIndex = clean.lastIndexOf('.');
    if (dotIndex == -1 || dotIndex == clean.length - 1) {
      return 'jpg';
    }
    final String ext = clean.substring(dotIndex + 1).toLowerCase();
    return ext.length <= 5 ? ext : 'jpg';
  }

  Map<String, dynamic> _decodeJsonMap(String body) {
    if (body.trim().isEmpty) return <String, dynamic>{};
    try {
      final dynamic parsed = jsonDecode(body);
      return parsed is Map<String, dynamic> ? parsed : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }
}
