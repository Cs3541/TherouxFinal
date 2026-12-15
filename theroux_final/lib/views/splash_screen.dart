import 'package:flutter/material.dart';

import '../main_navigation.dart';
import '../models/data_upload.dart';
import '../presenters/apply_settings.dart';

/// First screen of the app. Shows the title in the user's chosen colors
/// while the salary data loads, then replaces itself with [MainNavigation].
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  static const String appTitle = 'Jobs!Jobs!Jobs!';

  /// The splash stays up at least this long, even if loading is quicker,
  /// so it doesn't just flash past.
  static const Duration minimumDisplayTime = Duration(milliseconds: 1800);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  late final Animation<double> _fade =
      CurvedAnimation(parent: _controller, curve: Curves.easeOut);

  late final Animation<double> _scale = Tween<double>(begin: 0.85, end: 1)
      .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));

  String? _error;

  @override
  void initState() {
    super.initState();
    _startUp();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _startUp() async {
    setState(() => _error = null);
    try {
      await Future.wait([
        DataUpload.instance
            .uploadCsv()
            .then((_) => DataUpload.instance.uploadLocations()),
        Future<void>.delayed(SplashScreen.minimumDisplayTime),
      ]);
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Couldn\'t load the salary data.\n$e');
      }
      return;
    }

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, _, _) => const MainNavigation(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ApplySettings.instance;
    final primary = settings.primaryColor;
    final secondary = settings.secondaryColor;
    final onPrimary = ApplySettings.onColor(primary);

    return Scaffold(
      backgroundColor: primary,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: FadeTransition(
              opacity: _fade,
              child: ScaleTransition(
                scale: _scale,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.work_outline, size: 88, color: secondary),
                    const SizedBox(height: 20),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        SplashScreen.appTitle,
                        style: Theme.of(context)
                            .textTheme
                            .displaySmall
                            ?.copyWith(
                              color: secondary,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.2,
                            ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: 72,
                      height: 4,
                      decoration: BoxDecoration(
                        color: secondary,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 40),
                    if (_error == null)
                      SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: secondary,
                        ),
                      )
                    else ...[
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: onPrimary),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: secondary,
                          foregroundColor: ApplySettings.onColor(secondary),
                        ),
                        onPressed: _startUp,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Try again'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
