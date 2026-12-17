import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'routes/app_routes.dart';
import 'services/firebase_service.dart';
import 'utils/app_colors.dart';
import 'viewmodels/auth_viewmodel.dart';
import 'viewmodels/user_viewmodel.dart';
import 'views/auth/login_view.dart';
import 'views/home/home_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseService.instance.initialize(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const TotalXApp());
}

/// Root application widget configuring Provider state management and routing.
class TotalXApp extends StatelessWidget {
  const TotalXApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthViewModel>(create: (_) => AuthViewModel()),
        ChangeNotifierProvider<UserViewModel>(create: (_) => UserViewModel()),
      ],
      child: MaterialApp(
        title: 'TOTAL-X User Management',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: AppColors.background,
          colorScheme: ColorScheme.fromSeed(
            seedColor: AppColors.primaryBlue,
            surface: AppColors.surface,
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: AppColors.darkHeader,
            foregroundColor: Colors.white,
            elevation: 0,
          ),
        ),
        onGenerateRoute: AppRoutes.onGenerateRoute,
        home: const _AuthGate(),
      ),
    );
  }
}

/// Automatically routes authenticated users to Home and signed-out users to Login.
class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    return Selector<AuthViewModel, bool>(
      selector: (_, authVm) => authVm.isLoggedIn,
      builder: (context, isLoggedIn, _) {
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: isLoggedIn
              ? const HomeView(key: ValueKey<String>('home'))
              : const LoginView(key: ValueKey<String>('login')),
        );
      },
    );
  }
}
