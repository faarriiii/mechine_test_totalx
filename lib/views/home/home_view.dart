import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../routes/app_routes.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_constants.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/user_viewmodel.dart';
import '../../widgets/empty_state_widget.dart';
import '../../widgets/loading_widget.dart';
import '../../widgets/user_card.dart';

/// Home screen displaying registered users matching the Figma layout.
class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<UserViewModel>().fetchUsers(refresh: true);
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final ScrollPosition position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      context.read<UserViewModel>().fetchMoreUsers();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _showAgeFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return Consumer<UserViewModel>(
          builder: (context, userVm, _) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Sort',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryText,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...AgeCategory.values.map((category) {
                      final bool selected =
                          userVm.selectedAgeCategory == category;
                      return _AgeRadioTile(
                        label: category.displayLabel,
                        selected: selected,
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          userVm.updateAgeCategory(category);
                        },
                      );
                    }),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _confirmLogout() async {
    final bool? shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text(
          'Logout',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: AppColors.primaryText,
          ),
        ),
        content: const Text(
          'Are you sure you want to sign out of your account?',
          style: TextStyle(fontSize: 14, color: AppColors.secondaryText),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (shouldLogout != true || !mounted) return;
    context.read<UserViewModel>().reset();
    await context.read<AuthViewModel>().signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.darkHeader,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 16,
        title: const Row(
          children: [
            Icon(Icons.location_on, size: 18, color: Colors.white),
            SizedBox(width: 6),
            Text(
              AppConstants.defaultLocation,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: Colors.white,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _confirmLogout,
            tooltip: 'Logout',
            icon: const Icon(Icons.logout_rounded, size: 20),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: _SearchBarRow(
              searchController: _searchController,
              onChanged: (value) {
                context.read<UserViewModel>().updateSearchQuery(value);
              },
              onClear: () {
                _searchController.clear();
                context.read<UserViewModel>().clearSearch();
              },
              onFilterTap: _showAgeFilterSheet,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Row(
              children: [
                const Text(
                  'Users Lists',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryText,
                  ),
                ),
                const Spacer(),
                Selector<UserViewModel, AgeCategory>(
                  selector: (_, vm) => vm.selectedAgeCategory,
                  builder: (context, selectedCategory, _) {
                    if (selectedCategory == AgeCategory.all) {
                      return const SizedBox.shrink();
                    }
                    final String shortLabel =
                        selectedCategory == AgeCategory.younger
                        ? 'Younger (<60)'
                        : 'Older (>60)';
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            shortLabel,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryBlue,
                            ),
                          ),
                          const SizedBox(width: 4),
                          GestureDetector(
                            onTap: () => context
                                .read<UserViewModel>()
                                .updateAgeCategory(AgeCategory.all),
                            child: const Icon(
                              Icons.close_rounded,
                              size: 14,
                              color: AppColors.primaryBlue,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          Selector<UserViewModel, bool>(
            selector: (_, vm) => vm.isLoading && vm.users.isNotEmpty,
            builder: (context, isRefreshing, _) {
              if (!isRefreshing) return const SizedBox.shrink();
              return const LinearProgressIndicator(
                minHeight: 2.5,
                color: AppColors.primaryBlue,
                backgroundColor: AppColors.divider,
              );
            },
          ),
          Expanded(
            child: Consumer<UserViewModel>(
              builder: (context, userVm, _) {
                if (userVm.isLoading && userVm.users.isEmpty) {
                  return const LoadingWidget(message: 'Loading users...');
                }

                if (userVm.errorMessage != null && userVm.users.isEmpty) {
                  return EmptyStateWidget(
                    title: 'Unable to load users',
                    subtitle: userVm.errorMessage,
                    icon: Icons.cloud_off_rounded,
                    actionLabel: 'Retry',
                    onAction: () => userVm.fetchUsers(refresh: true),
                  );
                }

                if (userVm.users.isEmpty) {
                  final bool isSearching = userVm.searchQuery.trim().isNotEmpty;
                  final bool isFiltered =
                      userVm.selectedAgeCategory != AgeCategory.all;
                  return EmptyStateWidget(
                    title: isSearching
                        ? 'No matching users'
                        : isFiltered
                        ? 'No users in this age category'
                        : 'No users found',
                    subtitle: isSearching
                        ? 'No users matched "${userVm.searchQuery.trim()}". Try another name or phone number.'
                        : isFiltered
                        ? 'No users match "${userVm.selectedAgeCategory.displayLabel}".'
                        : 'Tap the + button below to add your first user.',
                    icon: isSearching
                        ? Icons.search_off_rounded
                        : Icons.people_outline_rounded,
                    actionLabel: isSearching
                        ? 'Clear search'
                        : isFiltered
                        ? 'Show all ages'
                        : 'Refresh',
                    onAction: () {
                      if (isSearching) {
                        _searchController.clear();
                        userVm.clearSearch();
                      } else if (isFiltered) {
                        userVm.updateAgeCategory(AgeCategory.all);
                      } else {
                        userVm.fetchUsers(refresh: true);
                      }
                    },
                  );
                }

                final bool showBottomItem =
                    userVm.isLoadingMore || userVm.errorMessage != null;

                return RefreshIndicator(
                  color: AppColors.primaryBlue,
                  onRefresh: () => userVm.fetchUsers(refresh: true),
                  child: ListView.builder(
                    controller: _scrollController,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                    itemCount: userVm.users.length + (showBottomItem ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index >= userVm.users.length) {
                        if (userVm.isLoadingMore) {
                          return const LoadingWidget(
                            size: 24,
                            message: 'Loading more users...',
                          );
                        }
                        return _PaginationErrorBanner(
                          message: userVm.errorMessage ?? 'Load failed',
                          onRetry: userVm.fetchMoreUsers,
                        );
                      }
                      final user = userVm.users[index];
                      return UserCard(user: user);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final dynamic added = await Navigator.of(context)
              .pushNamed(AppRoutes.addUser);
          if (added == true && _scrollController.hasClients) {
            _scrollController.animateTo(
              0,
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
            );
          }
        },
        backgroundColor: AppColors.darkHeader,
        foregroundColor: Colors.white,
        shape: const CircleBorder(),
        elevation: 4,
        child: const Icon(Icons.add, size: 28),
      ),
    );
  }
}

class _SearchBarRow extends StatelessWidget {
  const _SearchBarRow({
    required this.searchController,
    required this.onChanged,
    required this.onClear,
    required this.onFilterTap,
  });

  final TextEditingController searchController;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback onFilterTap;

  @override
  Widget build(BuildContext context) {
    final String currentQuery = context.select<UserViewModel, String>(
      (vm) => vm.searchQuery,
    );
    final bool hasActiveFilter = context.select<UserViewModel, bool>(
      (vm) => vm.selectedAgeCategory != AgeCategory.all,
    );

    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: searchController,
            onChanged: onChanged,
            textInputAction: TextInputAction.search,
            style: const TextStyle(fontSize: 14, color: AppColors.primaryText),
            decoration: InputDecoration(
              hintText: 'Search by name or phone',
              hintStyle: const TextStyle(
                fontSize: 13.5,
                color: AppColors.hintText,
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppColors.secondaryText,
                size: 21,
              ),
              suffixIcon: currentQuery.isNotEmpty
                  ? IconButton(
                      onPressed: onClear,
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppColors.mutedText,
                      ),
                    )
                  : null,
              filled: true,
              fillColor: AppColors.surface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 11,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: const BorderSide(
                  color: AppColors.primaryText,
                  width: 1.2,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Material(
          color: AppColors.darkHeader,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: onFilterTap,
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 44,
              height: 44,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(
                    Icons.filter_list_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                  if (hasActiveFilter)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.primaryBlue,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AgeRadioTile extends StatelessWidget {
  const _AgeRadioTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? AppColors.primaryBlue : AppColors.border,
                  width: selected ? 6 : 1.8,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: AppColors.primaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaginationErrorBanner extends StatelessWidget {
  const _PaginationErrorBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, size: 18, color: AppColors.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, color: AppColors.error),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}
