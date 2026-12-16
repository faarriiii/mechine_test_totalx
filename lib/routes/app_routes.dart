import 'package:flutter/material.dart';

import '../views/add_user/add_user_view.dart';
import '../views/auth/login_view.dart';
import '../views/home/home_view.dart';

/// Centralized route names and smooth transitions.
class AppRoutes {
  AppRoutes._();

  static const String login = '/login';
  static const String home = '/home';
  static const String addUser = '/add-user';

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case login:
        return _buildSmoothRoute(const LoginView(), settings);
      case home:
        return _buildSmoothRoute(const HomeView(), settings);
      case addUser:
        return _buildSmoothRoute(const AddUserView(), settings);
      default:
        return _buildSmoothRoute(const LoginView(), settings);
    }
  }

  static PageRoute<dynamic> _buildSmoothRoute(
    Widget child,
    RouteSettings settings,
  ) {
    return PageRouteBuilder<dynamic>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (context, animation, secondaryAnimation) => child,
      transitionsBuilder: (context, animation, secondaryAnimation, page) {
        final Animation<Offset> slideAnimation = Tween<Offset>(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        );

        return FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: SlideTransition(
            position: slideAnimation,
            child: page,
          ),
        );
      },
    );
  }
}

