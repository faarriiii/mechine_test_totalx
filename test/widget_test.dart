import 'package:flutter_test/flutter_test.dart';
import 'package:total_x_task_1/models/user_model.dart';
import 'package:total_x_task_1/utils/app_constants.dart';
import 'package:total_x_task_1/utils/app_validators.dart';

void main() {
  group('UserModel age calculation and category filtering', () {
    test('calculates age accurately before and after birthday', () {
      final DateTime ref = DateTime(2026, 12, 16);
      expect(
        UserModel.calculateAge('1990-01-01', referenceDate: ref),
        equals(36),
      );
      expect(
        UserModel.calculateAge('1990-12-17', referenceDate: ref),
        equals(35),
      );
      expect(
        UserModel.calculateAge('1966-12-16', referenceDate: ref),
        equals(60),
      );
    });

    test('excludes users aged exactly 60 from both Younger and Older', () {
      final DateTime now = DateTime.now();
      final String exact60Dob = UserModel.formatDateOfBirth(
        DateTime(now.year - 60, now.month, now.day),
      );
      final String youngerDob = UserModel.formatDateOfBirth(
        DateTime(now.year - 59, now.month, now.day),
      );
      final String olderDob = UserModel.formatDateOfBirth(
        DateTime(now.year - 61, now.month, now.day),
      );

      final UserModel exact60 = UserModel(
        id: '1',
        name: 'Exact Sixty',
        phoneNumber: '9876543210',
        dateOfBirth: exact60Dob,
        profileImage: '',
        createdAt: now,
      );
      final UserModel younger = exact60.copyWith(id: '2', dateOfBirth: youngerDob);
      final UserModel older = exact60.copyWith(id: '3', dateOfBirth: olderDob);

      expect(exact60.age, equals(60));
      expect(exact60.matchesAgeCategory(AgeCategory.all), isTrue);
      expect(exact60.matchesAgeCategory(AgeCategory.younger), isFalse);
      expect(exact60.matchesAgeCategory(AgeCategory.older), isFalse);

      expect(younger.matchesAgeCategory(AgeCategory.younger), isTrue);
      expect(younger.matchesAgeCategory(AgeCategory.older), isFalse);

      expect(older.matchesAgeCategory(AgeCategory.older), isTrue);
      expect(older.matchesAgeCategory(AgeCategory.younger), isFalse);
    });

    test('supports case-insensitive partial name and phone search', () {
      final UserModel user = UserModel(
        id: 'u1',
        name: 'John Doe',
        phoneNumber: '9876543210',
        dateOfBirth: '1992-05-10',
        profileImage: 'https://example.com/avatar.png',
        createdAt: DateTime(2026, 1, 1),
      );

      expect(user.matchesSearch('john'), isTrue);
      expect(user.matchesSearch('DOE'), isTrue);
      expect(user.matchesSearch('9876'), isTrue);
      expect(user.matchesSearch('3210'), isTrue);
      expect(user.matchesSearch('alice'), isFalse);
    });

    test('serializes toJson and deserializes fromJson cleanly', () {
      final DateTime created = DateTime(2026, 10, 5, 12, 30);
      final UserModel original = UserModel(
        id: 'doc_123',
        name: 'Martin Dokidis',
        phoneNumber: '98765 43210',
        dateOfBirth: '1992-03-14',
        profileImage: 'https://example.com/photo.jpg',
        createdAt: created,
      );

      final Map<String, dynamic> json = original.toJson();
      expect(json['id'], equals('doc_123'));
      expect(json['name'], equals('Martin Dokidis'));
      expect(json['nameLowercase'], equals('martin dokidis'));
      expect(json['phoneNumber'], equals('9876543210'));
      expect(json['dateOfBirth'], equals('1992-03-14'));
      expect(json['profileImage'], equals('https://example.com/photo.jpg'));
      expect(json['searchKeywords'], contains('martin'));
      expect(json['searchKeywords'], contains('dokidis'));
      expect(json['searchKeywords'], contains('9876'));

      final UserModel restored = UserModel.fromJson(json);
      expect(restored.id, equals(original.id));
      expect(restored.name, equals(original.name));
      expect(restored.phoneNumber, equals('9876543210'));
      expect(restored.dateOfBirth, equals(original.dateOfBirth));
    });
  });

  group('AppValidators', () {
    test('validates name, phone number, and date of birth', () {
      expect(AppValidators.validateName(''), isNotNull);
      expect(AppValidators.validateName('A'), isNotNull);
      expect(AppValidators.validateName('John'), isNull);

      expect(AppValidators.validatePhoneNumber(''), isNotNull);
      expect(AppValidators.validatePhoneNumber('12345'), isNotNull);
      expect(AppValidators.validatePhoneNumber('9876543210'), isNull);
      expect(AppValidators.validatePhoneNumber('+91 98765-43210'), isNull);

      expect(AppValidators.validateDateOfBirth(null), isNotNull);
      expect(
        AppValidators.validateDateOfBirth(
          DateTime.now().add(const Duration(days: 2)),
        ),
        isNotNull,
      );
      expect(AppValidators.validateDateOfBirth(DateTime(1995, 6, 15)), isNull);
    });
  });
}
