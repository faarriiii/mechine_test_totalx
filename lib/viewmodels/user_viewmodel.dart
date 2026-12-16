import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/user_model.dart';
import '../repositories/user_repository.dart';
import '../services/storage_service.dart';
import '../utils/app_constants.dart';

/// ViewModel managing user listing, search, age filtering, pagination, and creation.
class UserViewModel extends ChangeNotifier {
  UserViewModel({
    UserRepository? userRepository,
    StorageService? storageService,
  }) : _userRepository = userRepository ?? UserRepository(),
       _storageService = storageService ?? StorageService();

  final UserRepository _userRepository;
  final StorageService _storageService;

  final List<UserModel> _users = <UserModel>[];
  final Set<String> _loadedIds = <String>{};

  DocumentSnapshot<Map<String, dynamic>>? _lastDocument;
  Timer? _searchDebounceTimer;
  int _activeRequestId = 0;

  bool _isLoading = false;
  bool _isAddingUser = false;
  bool _isLoadingMore = false;
  bool _hasMoreData = true;
  String _searchQuery = '';
  AgeCategory _selectedAgeCategory = AgeCategory.all;
  String? _errorMessage;

  bool get isLoading => _isLoading;
  bool get isAddingUser => _isAddingUser;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMoreData => _hasMoreData;
  String get searchQuery => _searchQuery;
  AgeCategory get selectedAgeCategory => _selectedAgeCategory;
  String? get errorMessage => _errorMessage;

  UnmodifiableListView<UserModel> get users =>
      UnmodifiableListView<UserModel>(_users);

  /// Fetches the initial page of users (or refreshes the list).
  Future<void> fetchUsers({bool refresh = true}) async {
    final int requestId = ++_activeRequestId;

    if (refresh) {
      _lastDocument = null;
      _hasMoreData = true;
    }

    _isLoading = true;
    _isLoadingMore = false;
    _errorMessage = null;
    notifyListeners();

    try {
      final PaginatedUsersResult result = await _userRepository.fetchUsers(
        startAfterDocument: null,
        limit: AppConstants.pageSize,
        searchQuery: _searchQuery,
        ageCategory: _selectedAgeCategory,
      );

      if (requestId != _activeRequestId) return;

      _users.clear();
      _loadedIds.clear();
      for (final UserModel user in result.users) {
        if (_loadedIds.add(user.id)) {
          _users.add(user);
        }
      }

      _lastDocument = result.lastDocument;
      _hasMoreData = result.hasMore;
    } catch (e) {
      if (requestId != _activeRequestId) return;
      _errorMessage = e.toString();
    } finally {
      if (requestId == _activeRequestId) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  /// Lazy-loads the next page of 10 users using Firestore [startAfterDocument].
  ///
  /// Prevents duplicate records, concurrent requests, and requests after the
  /// end of available records.
  Future<void> fetchMoreUsers() async {
    if (_isLoading || _isLoadingMore || !_hasMoreData) return;

    final int requestId = _activeRequestId;
    _isLoadingMore = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final PaginatedUsersResult result = await _userRepository.fetchUsers(
        startAfterDocument: _lastDocument,
        limit: AppConstants.pageSize,
        searchQuery: _searchQuery,
        ageCategory: _selectedAgeCategory,
      );

      if (requestId != _activeRequestId) return;

      for (final UserModel user in result.users) {
        if (_loadedIds.add(user.id)) {
          _users.add(user);
        }
      }

      if (result.lastDocument != null) {
        _lastDocument = result.lastDocument;
      }
      _hasMoreData = result.hasMore;
    } catch (e) {
      if (requestId != _activeRequestId) return;
      _errorMessage = e.toString();
    } finally {
      if (requestId == _activeRequestId) {
        _isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  /// Updates the search query with debouncing to avoid redundant Firestore calls.
  void updateSearchQuery(String query) {
    if (query == _searchQuery) return;
    _searchQuery = query;
    notifyListeners();

    _searchDebounceTimer?.cancel();
    _searchDebounceTimer = Timer(AppConstants.searchDebounce, () {
      fetchUsers(refresh: true);
    });
  }

  /// Clears search immediately and reloads the unfiltered list.
  void clearSearch() {
    if (_searchQuery.isEmpty) return;
    _searchDebounceTimer?.cancel();
    _searchQuery = '';
    fetchUsers(refresh: true);
  }

  /// Switches the active age filter category and reloads matching users.
  Future<void> updateAgeCategory(AgeCategory category) async {
    if (_selectedAgeCategory == category) return;
    _selectedAgeCategory = category;
    await fetchUsers(refresh: true);
  }

  /// Validates uniqueness, uploads the profile image, and creates a user record.
  Future<bool> addUser({
    required String name,
    required String phoneNumber,
    required String dateOfBirth,
    required File profileImageFile,
  }) async {
    if (_isAddingUser) return false;

    _isAddingUser = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Check duplicate phone number before uploading media to Storage.
      final bool isDuplicate = await _userRepository.isPhoneNumberDuplicate(
        phoneNumber,
      );
      if (isDuplicate) {
        throw RepositoryException(
          'A user with this phone number is already registered.',
        );
      }

      final String imageUrl = await _storageService.uploadProfileImage(
        profileImageFile,
      );

      final UserModel createdUser = await _userRepository.addUser(
        name: name,
        phoneNumber: phoneNumber,
        dateOfBirth: dateOfBirth,
        profileImage: imageUrl,
      );

      // Keep UI state up-to-date if the newly added user matches active filters.
      if (createdUser.matchesAgeCategory(_selectedAgeCategory) &&
          createdUser.matchesSearch(_searchQuery) &&
          _loadedIds.add(createdUser.id)) {
        _users.insert(0, createdUser);
      }

      _isAddingUser = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isAddingUser = false;
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  /// Resets in-memory state on user logout.
  void reset() {
    _searchDebounceTimer?.cancel();
    _activeRequestId++;
    _users.clear();
    _loadedIds.clear();
    _lastDocument = null;
    _hasMoreData = true;
    _isLoading = false;
    _isAddingUser = false;
    _isLoadingMore = false;
    _searchQuery = '';
    _selectedAgeCategory = AgeCategory.all;
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _searchDebounceTimer?.cancel();
    super.dispose();
  }
}
