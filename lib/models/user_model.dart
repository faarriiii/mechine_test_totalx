import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/app_constants.dart';
import '../utils/app_validators.dart';

/// Domain model representing a registered user stored in Cloud Firestore.
class UserModel {
  const UserModel({
    required this.id,
    required this.name,
    required this.phoneNumber,
    required this.dateOfBirth,
    required this.profileImage,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String phoneNumber;
  final String dateOfBirth;
  final String profileImage;
  final DateTime createdAt;

  /// Dynamically calculates the user's age in full years from [dateOfBirth].
  int get age => calculateAge(dateOfBirth);

  /// Lowercase normalized name used for case-insensitive Firestore searches.
  String get nameLowercase => name.trim().toLowerCase();

  /// Returns whether this user belongs to the given [category].
  ///
  /// Users aged exactly 60 are excluded from both [AgeCategory.younger] (< 60)
  /// and [AgeCategory.older] (> 60), per Module 5 requirements.
  bool matchesAgeCategory(AgeCategory category) {
    switch (category) {
      case AgeCategory.all:
        return true;
      case AgeCategory.younger:
        return age < AppConstants.ageThreshold;
      case AgeCategory.older:
        return age > AppConstants.ageThreshold;
    }
  }

  /// Checks whether this user matches [query] on name or phone number.
  bool matchesSearch(String query) {
    final String q = query.trim().toLowerCase();
    if (q.isEmpty) return true;

    final String normalizedPhone =
        AppValidators.normalizePhone(phoneNumber).toLowerCase();
    final String normalizedQueryPhone =
        AppValidators.normalizePhone(query).toLowerCase();

    return nameLowercase.contains(q) ||
        phoneNumber.toLowerCase().contains(q) ||
        (normalizedQueryPhone.isNotEmpty &&
            normalizedPhone.contains(normalizedQueryPhone));
  }

  /// Calculates full years elapsed since [dobString] (`yyyy-MM-dd`).
  static int calculateAge(String dobString, {DateTime? referenceDate}) {
    final DateTime? dob = DateTime.tryParse(dobString);
    if (dob == null) return 0;

    final DateTime now = referenceDate ?? DateTime.now();
    int years = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      years--;
    }
    return years < 0 ? 0 : years;
  }

  /// Formats a [DateTime] into `yyyy-MM-dd`.
  static String formatDateOfBirth(DateTime dob) {
    final String y = dob.year.toString().padLeft(4, '0');
    final String m = dob.month.toString().padLeft(2, '0');
    final String d = dob.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Generates normalized search tokens for partial name and phone matching.
  static List<String> buildSearchKeywords(String name, String phoneNumber) {
    final Set<String> tokens = <String>{};
    final String cleanName = name.trim().toLowerCase();

    if (cleanName.isNotEmpty) {
      // Prefixes of the full name
      for (int i = 1; i <= cleanName.length; i++) {
        tokens.add(cleanName.substring(0, i));
      }
      // Prefixes of each individual word (supports last/middle name matching)
      for (final String word in cleanName.split(RegExp(r'\s+'))) {
        for (int i = 1; i <= word.length; i++) {
          tokens.add(word.substring(0, i));
        }
      }
    }

    final String cleanPhone =
        AppValidators.normalizePhone(phoneNumber).toLowerCase();
    if (cleanPhone.isNotEmpty) {
      // Prefixes of phone number
      for (int i = 1; i <= cleanPhone.length; i++) {
        tokens.add(cleanPhone.substring(0, i));
      }
      // Trailing / substring chunks (length >= 3) for partial phone lookup
      for (int start = 1; start < cleanPhone.length; start++) {
        for (int end = start + 3; end <= cleanPhone.length; end++) {
          tokens.add(cleanPhone.substring(start, end));
        }
      }
    }

    return tokens.toList(growable: false);
  }

  factory UserModel.fromJson(
    Map<String, dynamic> json, {
    String? documentId,
  }) {
    return UserModel(
      id: (json['id'] as String?)?.isNotEmpty == true
          ? json['id'] as String
          : (documentId ?? ''),
      name: (json['name'] as String?) ?? '',
      phoneNumber: (json['phoneNumber'] as String?) ?? '',
      dateOfBirth: (json['dateOfBirth'] as String?) ?? '',
      profileImage: (json['profileImage'] as String?) ?? '',
      createdAt: _parseCreatedAt(json['createdAt']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name.trim(),
      'nameLowercase': nameLowercase,
      'searchKeywords': buildSearchKeywords(name, phoneNumber),
      'phoneNumber': AppValidators.normalizePhone(phoneNumber),
      'dateOfBirth': dateOfBirth,
      'profileImage': profileImage,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  UserModel copyWith({
    String? id,
    String? name,
    String? phoneNumber,
    String? dateOfBirth,
    String? profileImage,
    DateTime? createdAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      profileImage: profileImage ?? this.profileImage,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static DateTime _parseCreatedAt(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is String) {
      return DateTime.tryParse(raw) ?? DateTime.now();
    }
    return DateTime.now();
  }
}
