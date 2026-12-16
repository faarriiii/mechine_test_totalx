import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';
import '../services/firebase_service.dart';
import '../utils/app_constants.dart';
import '../utils/app_validators.dart';

/// Exception thrown by [UserRepository] with human-readable error details.
class RepositoryException implements Exception {
  RepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Result wrapper for paginated Firestore user queries.
class PaginatedUsersResult {
  const PaginatedUsersResult({
    required this.users,
    required this.lastDocument,
    required this.hasMore,
  });

  final List<UserModel> users;
  final DocumentSnapshot<Map<String, dynamic>>? lastDocument;
  final bool hasMore;
}

/// Repository handling Firestore CRUD, searching, age filtering, and pagination.
class UserRepository {
  UserRepository({FirebaseService? firebaseService})
    : _firebaseService = firebaseService ?? FirebaseService.instance;

  final FirebaseService _firebaseService;

  CollectionReference<Map<String, dynamic>> get _usersRef =>
      _firebaseService.firestore.collection(AppConstants.usersCollection);

  /// Checks whether [phoneNumber] already exists in Firestore.
  Future<bool> isPhoneNumberDuplicate(String phoneNumber) async {
    _ensureFirebaseReady();
    final String normalized = AppValidators.normalizePhone(phoneNumber);
    try {
      final QuerySnapshot<Map<String, dynamic>> snapshot = await _usersRef
          .where('phoneNumber', isEqualTo: normalized)
          .limit(1)
          .get();
      return snapshot.docs.isNotEmpty;
    } on FirebaseException catch (e) {
      throw RepositoryException(_mapFirestoreError(e));
    } on SocketException {
      throw RepositoryException(
        'No internet connection. Please check your network and try again.',
      );
    }
  }

  /// Creates and persists a new user document in Cloud Firestore.
  Future<UserModel> addUser({
    required String name,
    required String phoneNumber,
    required String dateOfBirth,
    required String profileImage,
  }) async {
    _ensureFirebaseReady();
    try {
      final String normalizedPhone = AppValidators.normalizePhone(phoneNumber);
      final bool duplicate = await isPhoneNumberDuplicate(normalizedPhone);
      if (duplicate) {
        throw RepositoryException(
          'A user with this phone number already exists.',
        );
      }

      final DocumentReference<Map<String, dynamic>> docRef = _usersRef.doc();
      final UserModel user = UserModel(
        id: docRef.id,
        name: name.trim(),
        phoneNumber: normalizedPhone,
        dateOfBirth: dateOfBirth,
        profileImage: profileImage,
        createdAt: DateTime.now(),
      );

      await docRef.set(user.toJson());
      return user;
    } on RepositoryException {
      rethrow;
    } on FirebaseException catch (e) {
      throw RepositoryException(_mapFirestoreError(e));
    } on SocketException {
      throw RepositoryException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (e) {
      throw RepositoryException('Failed to save user: $e');
    }
  }

  /// Fetches a paginated batch of users using Firestore [limit] and
  /// [startAfterDocument], applying optional search and age-category filtering.
  Future<PaginatedUsersResult> fetchUsers({
    DocumentSnapshot<Map<String, dynamic>>? startAfterDocument,
    int limit = AppConstants.pageSize,
    String searchQuery = '',
    AgeCategory ageCategory = AgeCategory.all,
  }) async {
    _ensureFirebaseReady();

    final String trimmedQuery = searchQuery.trim().toLowerCase();

    try {
      if (trimmedQuery.isEmpty) {
        return await _fetchWithoutSearch(
          startAfterDocument: startAfterDocument,
          limit: limit,
          ageCategory: ageCategory,
        );
      }

      return await _fetchWithSearch(
        startAfterDocument: startAfterDocument,
        limit: limit,
        queryText: trimmedQuery,
        ageCategory: ageCategory,
      );
    } on FirebaseException catch (e) {
      throw RepositoryException(_mapFirestoreError(e));
    } on SocketException {
      throw RepositoryException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (e) {
      throw RepositoryException('Failed to fetch users: $e');
    }
  }

  Future<PaginatedUsersResult> _fetchWithoutSearch({
    required DocumentSnapshot<Map<String, dynamic>>? startAfterDocument,
    required int limit,
    required AgeCategory ageCategory,
  }) async {
    final DateTime now = DateTime.now();
    Query<Map<String, dynamic>> query;

    switch (ageCategory) {
      case AgeCategory.all:
        query = _usersRef.orderBy('createdAt', descending: true);
      case AgeCategory.younger:
        // Born strictly after (today - 60 years) => age < 60
        final String youngerCutoff = UserModel.formatDateOfBirth(
          DateTime(now.year - AppConstants.ageThreshold, now.month, now.day),
        );
        query = _usersRef
            .where('dateOfBirth', isGreaterThan: youngerCutoff)
            .orderBy('dateOfBirth', descending: true);
      case AgeCategory.older:
        // Born on or before (today - 61 years) => age > 60 (excludes exact 60)
        final String olderCutoff = UserModel.formatDateOfBirth(
          DateTime(
            now.year - (AppConstants.ageThreshold + 1),
            now.month,
            now.day,
          ),
        );
        query = _usersRef
            .where('dateOfBirth', isLessThanOrEqualTo: olderCutoff)
            .orderBy('dateOfBirth', descending: true);
    }

    if (startAfterDocument != null) {
      query = query.startAfterDocument(startAfterDocument);
    }
    query = query.limit(limit);

    final QuerySnapshot<Map<String, dynamic>> snapshot = await query.get();
    final List<UserModel> users = snapshot.docs
        .map((doc) => UserModel.fromJson(doc.data(), documentId: doc.id))
        .where((user) => user.matchesAgeCategory(ageCategory))
        .toList();

    return PaginatedUsersResult(
      users: users,
      lastDocument: snapshot.docs.isNotEmpty ? snapshot.docs.last : null,
      hasMore: snapshot.docs.length == limit,
    );
  }

  Future<PaginatedUsersResult> _fetchWithSearch({
    required DocumentSnapshot<Map<String, dynamic>>? startAfterDocument,
    required int limit,
    required String queryText,
    required AgeCategory ageCategory,
  }) async {
    final List<UserModel> collected = <UserModel>[];
    DocumentSnapshot<Map<String, dynamic>>? cursor = startAfterDocument;
    bool hasMore = false;

    final String normalizedKeyword = queryText.contains(' ')
        ? queryText
        : AppValidators.normalizePhone(queryText).isNotEmpty &&
              RegExp(r'^[\d\s\-\(\)\+]+$').hasMatch(queryText)
        ? AppValidators.normalizePhone(queryText)
        : queryText;

    // Fetch paginated Firestore chunks until we gather [limit] matching users
    // or exhaust matching records (handles combined search + age filter).
    while (collected.length < limit) {
      Query<Map<String, dynamic>> query;

      if (queryText.contains(' ')) {
        query = _usersRef
            .orderBy('nameLowercase')
            .startAt(<Object>[queryText])
            .endAt(<Object>['$queryText\uf8ff']);
      } else {
        query = _usersRef.where(
          'searchKeywords',
          arrayContains: normalizedKeyword,
        );
      }

      if (cursor != null) {
        query = query.startAfterDocument(cursor);
      }
      query = query.limit(limit);

      final QuerySnapshot<Map<String, dynamic>> snapshot = await query.get();
      if (snapshot.docs.isEmpty) {
        hasMore = false;
        break;
      }

      cursor = snapshot.docs.last;
      hasMore = snapshot.docs.length == limit;

      for (final doc in snapshot.docs) {
        final UserModel user = UserModel.fromJson(
          doc.data(),
          documentId: doc.id,
        );
        if (user.matchesAgeCategory(ageCategory) &&
            user.matchesSearch(queryText)) {
          collected.add(user);
        }
      }

      if (!hasMore || ageCategory == AgeCategory.all) {
        break;
      }
    }

    return PaginatedUsersResult(
      users: collected,
      lastDocument: cursor,
      hasMore: hasMore,
    );
  }

  void _ensureFirebaseReady() {
    if (!_firebaseService.isInitialized) {
      throw RepositoryException(
        _firebaseService.initializationError ?? 'Firebase is not configured. Add google-services.json or firebase_options.dart.',
      );
    }
  }

  String _mapFirestoreError(FirebaseException e) {
    switch (e.code) {
      case 'unavailable':
        return 'Unable to reach Firestore. Check your internet connection.';
      case 'permission-denied':
        return 'Permission denied by Firestore security rules.';
      case 'not-found':
        return 'Requested Firestore record was not found.';
      default:
        return e.message ?? 'A Firestore error occurred. Please try again.';
    }
  }
}
