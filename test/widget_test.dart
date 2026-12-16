import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:total_x_task_1/models/user_model.dart';
import 'package:total_x_task_1/repositories/user_repository.dart';
import 'package:total_x_task_1/services/auth_service.dart';
import 'package:total_x_task_1/services/storage_service.dart';
import 'package:total_x_task_1/utils/app_constants.dart';
import 'package:total_x_task_1/utils/app_validators.dart';
import 'package:total_x_task_1/viewmodels/auth_viewmodel.dart';
import 'package:total_x_task_1/viewmodels/user_viewmodel.dart';
import 'package:total_x_task_1/views/auth/login_view.dart';

class _FakeUserRepository extends UserRepository {
  int fetchCalls = 0;
  bool shouldFailNextFetch = false;
  bool duplicatePhone = false;
  List<PaginatedUsersResult> scriptedPages = <PaginatedUsersResult>[];

  @override
  Future<PaginatedUsersResult> fetchUsers({
    DocumentSnapshot<Map<String, dynamic>>? startAfterDocument,
    int limit = AppConstants.pageSize,
    String searchQuery = '',
    AgeCategory ageCategory = AgeCategory.all,
  }) async {
    fetchCalls++;
    if (shouldFailNextFetch) {
      shouldFailNextFetch = false;
      throw RepositoryException('Simulated network failure');
    }
    if (fetchCalls - 1 < scriptedPages.length) {
      return scriptedPages[fetchCalls - 1];
    }
    return const PaginatedUsersResult(
      users: <UserModel>[],
      lastDocument: null,
      hasMore: false,
    );
  }

  @override
  Future<bool> isPhoneNumberDuplicate(String phoneNumber) async {
    return duplicatePhone;
  }

  @override
  Future<UserModel> addUser({
    required String name,
    required String phoneNumber,
    required String dateOfBirth,
    required String profileImage,
  }) async {
    return UserModel(
      id: 'new_id',
      name: name,
      phoneNumber: phoneNumber,
      dateOfBirth: dateOfBirth,
      profileImage: profileImage,
      createdAt: DateTime.now(),
    );
  }
}

class _FakeStorageService extends StorageService {
  @override
  Future<String> uploadProfileImage(File file) async {
    return 'https://example.com/uploaded.jpg';
  }
}

UserModel _makeUser(String id, {String dob = '1992-01-01'}) {
  return UserModel(
    id: id,
    name: 'User $id',
    phoneNumber: '98765432$id'.padRight(10, '0').substring(0, 10),
    dateOfBirth: dob,
    profileImage: '',
    createdAt: DateTime(2026, 1, 1),
  );
}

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

      final UserModel exact60 = _makeUser('1', dob: exact60Dob);
      final UserModel younger = _makeUser('2', dob: youngerDob);
      final UserModel older = _makeUser('3', dob: olderDob);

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

  group('UserViewModel pagination and error handling', () {
    test(
      'paginates without duplicates and stops when hasMoreData is false',
      () async {
        final repo = _FakeUserRepository()
          ..scriptedPages = <PaginatedUsersResult>[
            PaginatedUsersResult(
              users: List<UserModel>.generate(10, (i) => _makeUser('u$i')),
              lastDocument: null,
              hasMore: true,
            ),
            PaginatedUsersResult(
              users: <UserModel>[
                // Duplicate u9 should be skipped; u10 and u11 appended.
                _makeUser('u9'),
                _makeUser('u10'),
                _makeUser('u11'),
              ],
              lastDocument: null,
              hasMore: false,
            ),
          ];

        final vm = UserViewModel(
          userRepository: repo,
          storageService: _FakeStorageService(),
        );

        await vm.fetchUsers();
        expect(vm.users.length, equals(10));
        expect(vm.hasMoreData, isTrue);

        await vm.fetchMoreUsers();
        expect(vm.users.length, equals(12));
        expect(vm.hasMoreData, isFalse);

        // Subsequent fetchMoreUsers must be ignored when hasMoreData is false.
        await vm.fetchMoreUsers();
        expect(repo.fetchCalls, equals(2));
        vm.dispose();
      },
    );

    test(
      'preserves existing users and exposes errorMessage when fetch fails',
      () async {
        final repo = _FakeUserRepository()
          ..scriptedPages = <PaginatedUsersResult>[
            PaginatedUsersResult(
              users: <UserModel>[_makeUser('u1'), _makeUser('u2')],
              lastDocument: null,
              hasMore: true,
            ),
          ];

        final vm = UserViewModel(
          userRepository: repo,
          storageService: _FakeStorageService(),
        );

        await vm.fetchUsers();
        expect(vm.users.length, equals(2));

        repo.shouldFailNextFetch = true;
        await vm.fetchMoreUsers();

        expect(vm.users.length, equals(2));
        expect(vm.errorMessage, contains('Simulated network failure'));
        expect(vm.isLoadingMore, isFalse);
        vm.dispose();
      },
    );

    test('rejects duplicate phone numbers before uploading image', () async {
      final repo = _FakeUserRepository()..duplicatePhone = true;
      final vm = UserViewModel(
        userRepository: repo,
        storageService: _FakeStorageService(),
      );

      final bool result = await vm.addUser(
        name: 'Duplicate User',
        phoneNumber: '9876543210',
        dateOfBirth: '1990-01-01',
        profileImageFile: File('nonexistent.jpg'),
      );

      expect(result, isFalse);
      expect(vm.errorMessage, contains('already registered'));
      expect(vm.isAddingUser, isFalse);
      vm.dispose();
    });
  });

  group('LoginView UI', () {
    testWidgets('renders TotalX login branding and Google button', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthViewModel>(
          create: (_) => AuthViewModel(authService: AuthService()),
          child: const MaterialApp(home: LoginView()),
        ),
      );

      expect(find.text('Login or create an Account'), findsOneWidget);
      expect(find.text('Welcome'), findsOneWidget);
      expect(find.text('TOTAL-X'), findsOneWidget);
      expect(find.text('Continue With Google'), findsOneWidget);
    });
  });
}
