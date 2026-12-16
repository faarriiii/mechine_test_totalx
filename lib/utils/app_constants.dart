/// Age filter categories required by Module 5.
///
/// Users aged exactly 60 are excluded from both [younger] (< 60) and
/// [older] (> 60), and are visible when [all] is selected.
enum AgeCategory {
  all,
  younger,
  older,
}

extension AgeCategoryLabel on AgeCategory {
  String get displayLabel {
    switch (this) {
      case AgeCategory.all:
        return 'All';
      case AgeCategory.younger:
        return 'Age: Below 60 (Younger)';
      case AgeCategory.older:
        return 'Age: Above 60 (Older)';
    }
  }
}

/// Centralized application constants.
class AppConstants {
  AppConstants._();

  static const String appName = 'TOTAL-X';
  static const String defaultLocation = 'Nilambur';

  // Firestore & Storage
  static const String usersCollection = 'users';
  static const String profileImagesPath = 'profile_images';

  // Pagination & Age Thresholds
  static const int pageSize = 10;
  static const int ageThreshold = 60;

  // Debounce for search queries to avoid redundant Firestore requests
  static const Duration searchDebounce = Duration(milliseconds: 350);
}

