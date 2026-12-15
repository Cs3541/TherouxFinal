import 'package:flutter/material.dart';

import '../models/authenticate_user.dart';
import '../presenters/apply_settings.dart';

/// Wraps the whole app (use it in `MaterialApp.builder`) and covers it with
/// a lock screen while [AuthenticateUser] says the app is locked.
///
/// The app underneath stays alive, so nothing is lost while locked.
class AppLockGate extends StatefulWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  final AuthenticateUser _auth = AuthenticateUser.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Locked on a cold start: show the prompt once the first frame is up.
    if (_auth.isLocked) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _auth.unlock());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _auth.appPaused();
      case AppLifecycleState.resumed:
        if (_auth.appResumed()) {
          _auth.unlock();
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _auth,
      builder: (context, _) {
        final locked = _auth.isLocked;
        return Stack(
          children: [
            // Always the same widgets around the child (only the flags
            // change), so the app's state is kept while it's covered.
            ExcludeSemantics(
              excluding: locked,
              child: IgnorePointer(ignoring: locked, child: widget.child),
            ),
            if (locked) const Positioned.fill(child: _LockView()),
          ],
        );
      },
    );
  }
}

class _LockView extends StatelessWidget {
  const _LockView();

  @override
  Widget build(BuildContext context) {
    final auth = AuthenticateUser.instance;
    final primary = ApplySettings.instance.primaryColor;
    final secondary = ApplySettings.instance.secondaryColor;
    final onPrimary = ApplySettings.onColor(primary);

    return Material(
      color: primary,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, size: 72, color: secondary),
                const SizedBox(height: 20),
                Text(
                  'Jobs!Jobs!Jobs! is locked',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: secondary,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Use your fingerprint, face or device PIN to continue.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: onPrimary),
                ),
                if (auth.lastError != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    auth.lastError!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: onPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 32),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: secondary,
                    foregroundColor: ApplySettings.onColor(secondary),
                    minimumSize: const Size(180, 48),
                  ),
                  onPressed: auth.isAuthenticating ? null : auth.unlock,
                  icon: const Icon(Icons.fingerprint),
                  label: const Text('Unlock'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
