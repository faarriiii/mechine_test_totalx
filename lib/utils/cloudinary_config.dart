/// Cloudinary configuration for direct unsigned client-side uploads.
///
/// Only non-secret values belong here. Never place Cloudinary API Secret
/// in Flutter source code, assets, or client build arguments.
class CloudinaryConfig {
  CloudinaryConfig._();

  static const String cloudName = 'xzps26vf';
  static const String uploadPreset = 'totalx_unsigned';
  static const String folder = 'totalx/users';

  static const String uploadUrl =
      'https://api.cloudinary.com/v1_1/$cloudName/image/upload';

  static bool get isConfigured =>
      cloudName.trim().isNotEmpty && uploadPreset.trim().isNotEmpty;
}
