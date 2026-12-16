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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<UserViewModel>().fetchUsers(refresh: true);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Text(
              'Users Lists',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryText,
              ),
            ),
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
                  return EmptyStateWidget(
                    title: isSearching ? 'No matching users' : 'No users found',
                    subtitle: isSearching
                        ? 'No users matched "${userVm.searchQuery.trim()}". Try another name or phone number.'
                        : 'Tap the + button below to add your first user.',
                    icon: isSearching
                        ? Icons.search_off_rounded
                        : Icons.people_outline_rounded,
                    actionLabel: isSearching ? 'Clear search' : 'Refresh',
                    onAction: () {
                      if (isSearching) {
                        _searchController.clear();
                        userVm.clearSearch();
                      } else {
                        userVm.fetchUsers(refresh: true);
                      }
                    },
                  );
                }

                return RefreshIndicator(
                  color: AppColors.primaryBlue,
                  onRefresh: () => userVm.fetchUsers(refresh: true),
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                    itemCount: userVm.users.length,
                    itemBuilder: (context, index) {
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
        onPressed: () {
          Navigator.of(context).pushNamed(AppRoutes.addUser);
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
  });

  final TextEditingController searchController;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final String currentQuery =
        context.select<UserViewModel, String>((vm) => vm.searchQuery);

    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: searchController,
            onChanged: onChanged,
            textInputAction: TextInputAction.search,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.primaryText,
            ),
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
      ],
    );
  }
}

