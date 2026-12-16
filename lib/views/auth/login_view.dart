import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/firebase_service.dart';
import '../../utils/app_colors.dart';
import '../../viewmodels/auth_viewmodel.dart';

/// Login screen matching the TotalX Figma design.
class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  late final TapGestureRecognizer _termsRecognizer;
  late final TapGestureRecognizer _privacyRecognizer;

  @override
  void initState() {
    super.initState();
    _termsRecognizer = TapGestureRecognizer()
      ..onTap = () => _showInfoDialog(
        title: 'Terms and Conditions',
        content:
            'By using TOTAL-X User Management, you agree to handle user '
            'profile records responsibly and in compliance with applicable '
            'data guidelines.',
      );
    _privacyRecognizer = TapGestureRecognizer()
      ..onTap = () => _showInfoDialog(
        title: 'Privacy Policy',
        content:
            'TOTAL-X uses Firebase Authentication and Cloud Firestore to '
            'securely authenticate your session and store user directory '
            'entries.',
      );
  }

  @override
  void dispose() {
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    super.dispose();
  }

  void _showInfoDialog({required String title, required String content}) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: AppColors.primaryText,
          ),
        ),
        content: Text(
          content,
          style: const TextStyle(
            fontSize: 14,
            color: AppColors.secondaryText,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleGoogleSignIn(AuthViewModel authVm) async {
    final bool success = await authVm.signInWithGoogle();
    if (!mounted) return;
    if (!success && authVm.errorMessage != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(authVm.errorMessage!),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool firebaseConfigured = FirebaseService.instance.isInitialized;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 440,
                    minHeight: constraints.maxHeight - 40,
                  ),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 8),
                        const Text(
                          'Login or create an Account',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w500,
                            color: AppColors.primaryText,
                          ),
                        ),
                        const Spacer(flex: 2),
                        const Column(
                          children: [
                            Text(
                              'Welcome',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w500,
                                color: AppColors.brandTeal,
                                letterSpacing: 0.3,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'TOTAL-X',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 25,
                                fontWeight: FontWeight.w700,
                                color: AppColors.brandTeal,
                                letterSpacing: 1.1,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        const Center(child: _TotalXLoginIllustration()),
                        const Spacer(flex: 2),
                        if (!firebaseConfigured) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF8E1),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFFFCA28),
                              ),
                            ),
                            child: const Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  size: 18,
                                  color: Color(0xFF9A6700),
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Firebase config not detected yet. Add google-services.json or run flutterfire configure to enable live Google Sign-In.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF735100),
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        Consumer<AuthViewModel>(
                          builder: (context, authVm, _) {
                            return SizedBox(
                              height: 52,
                              child: OutlinedButton(
                                onPressed: authVm.isLoading
                                    ? null
                                    : () => _handleGoogleSignIn(authVm),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: AppColors.surface,
                                  foregroundColor: AppColors.primaryText,
                                  side: const BorderSide(
                                    color: AppColors.border,
                                    width: 1.2,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  elevation: 0,
                                ),
                                child: authVm.isLoading
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.4,
                                          color: AppColors.primaryBlue,
                                        ),
                                      )
                                    : const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          _GoogleLogo(size: 20),
                                          SizedBox(width: 12),
                                          Text(
                                            'Continue With Google',
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w500,
                                              color: AppColors.primaryText,
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text.rich(
                            TextSpan(
                              text: "By Continuing, I agree to TotalX's ",
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.secondaryText,
                                height: 1.45,
                              ),
                              children: [
                                TextSpan(
                                  text: 'Terms and condition',
                                  recognizer: _termsRecognizer,
                                  style: const TextStyle(
                                    color: AppColors.linkBlue,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const TextSpan(text: ' & '),
                                TextSpan(
                                  text: 'privacy policy',
                                  recognizer: _privacyRecognizer,
                                  style: const TextStyle(
                                    color: AppColors.linkBlue,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Vector illustration matching the Figma login hero artwork.
class _TotalXLoginIllustration extends StatelessWidget {
  const _TotalXLoginIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 250,
      height: 215,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Soft blue organic backdrop
          Positioned.fill(child: CustomPaint(painter: _BlobPainter())),
          // Decorative receipt stripes on left
          Positioned(
            left: 34,
            bottom: 34,
            child: Container(
              width: 44,
              height: 76,
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(8),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 8,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(
                  6,
                  (index) => Container(
                    height: 3.5,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1575A8),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Checkmark badges top-left
          const Positioned(left: 42, top: 28, child: _CheckBadge()),
          const Positioned(left: 42, top: 62, child: _CheckBadge()),
          // Terminal housing + smartphone
          Positioned(
            top: 32,
            child: Container(
              width: 96,
              height: 150,
              decoration: BoxDecoration(
                color: const Color(0xFF0A2E5C),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFF1575A8), width: 4),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x260A2E5C),
                    blurRadius: 16,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 7),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF16E0D8), Color(0xFF00B4C6)],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.shopping_bag_rounded,
                          size: 36,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: Color(0xFF1575A8),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(height: 7),
                ],
              ),
            ),
          ),
          // Credit card on the right
          Positioned(
            right: 20,
            bottom: 42,
            child: Container(
              width: 84,
              height: 54,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF282B3A),
                borderRadius: BorderRadius.circular(9),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x24000000),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 16,
                    height: 12,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6A623),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(
                      4,
                      (_) => Container(
                        width: 12,
                        height: 3,
                        decoration: BoxDecoration(
                          color: Colors.white70,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Floating coins top-right
          const Positioned(right: 52, top: 28, child: _CoinBadge(size: 24)),
          const Positioned(right: 34, top: 60, child: _CoinBadge(size: 28)),
          const Positioned(right: 60, top: 88, child: _CoinBadge(size: 26)),
        ],
      ),
    );
  }
}

class _CheckBadge extends StatelessWidget {
  const _CheckBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: const BoxDecoration(
        color: Color(0xFF1575A8),
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.check_rounded, size: 15, color: Colors.white),
    );
  }
}

class _CoinBadge extends StatelessWidget {
  const _CoinBadge({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFFFD54F),
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFF57C00), width: 1.8),
      ),
      child: Center(
        child: Text(
          r'$',
          style: TextStyle(
            fontSize: size * 0.52,
            fontWeight: FontWeight.w700,
            color: const Color(0xFFE65100),
          ),
        ),
      ),
    );
  }
}

class _BlobPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = const Color(0xFFBFE4FA)
      ..style = PaintingStyle.fill;

    final Path path = Path()
      ..moveTo(size.width * 0.22, size.height * 0.16)
      ..quadraticBezierTo(
        size.width * 0.52,
        size.height * 0.02,
        size.width * 0.80,
        size.height * 0.18,
      )
      ..quadraticBezierTo(
        size.width * 0.98,
        size.height * 0.42,
        size.width * 0.86,
        size.height * 0.72,
      )
      ..quadraticBezierTo(
        size.width * 0.65,
        size.height * 0.92,
        size.width * 0.24,
        size.height * 0.84,
      )
      ..quadraticBezierTo(
        size.width * 0.02,
        size.height * 0.72,
        size.width * 0.14,
        size.height * 0.42,
      )
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Crisp multi-color Google 'G' mark drawn with CustomPaint.
class _GoogleLogo extends StatelessWidget {
  const _GoogleLogo({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleLogoPainter()),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double strokeWidth = size.width * 0.22;
    final Rect rect = Rect.fromLTWH(
      strokeWidth / 2,
      strokeWidth / 2,
      size.width - strokeWidth,
      size.height - strokeWidth,
    );

    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    // Red arc (top-left to top-right)
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -math.pi * 0.82, math.pi * 0.62, false, paint);

    // Yellow arc (left)
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, math.pi * 0.76, math.pi * 0.42, false, paint);

    // Green arc (bottom)
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, math.pi * 0.16, math.pi * 0.60, false, paint);

    // Blue arc (right)
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -math.pi * 0.12, math.pi * 0.30, false, paint);

    // Horizontal crossbar in blue
    final Paint barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;
    final double midY = size.height / 2;
    canvas.drawLine(
      Offset(size.width * 0.52, midY),
      Offset(size.width * 0.94, midY),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
