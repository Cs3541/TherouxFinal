import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Optional "App Lock": when turned on, the app asks for the device's
/// fingerprint, face, PIN, pattern or password before it can be used.
///
/// - Locked on every cold start (if enabled).
/// - Locked again when the app comes back after being in the background
///   for at least [relockAfter] (chosen by the user in Settings).
/// - The on/off choice and the relock time are saved and survive restarts.
///
/// Call [load] once before `runApp`.
class AuthenticateUser extends ChangeNotifier {
  AuthenticateUser._();
  static final AuthenticateUser instance = AuthenticateUser._();

  /// The relock times offered in Settings, with their labels.
  /// A null duration means "only lock when the app starts".
  static const List<(Duration?, String)> relockOptions = [
    (Duration.zero, 'Immediately'),
    (Duration(seconds: 30), 'After 30 seconds'),
    (Duration(minutes: 1), 'After 1 minute'),
    (Duration(minutes: 5), 'After 5 minutes'),
    (Duration(minutes: 15), 'After 15 minutes'),
    (null, 'Only when the app starts'),
  ];

  static const Duration defaultRelockAfter = Duration(seconds: 30);

  static const String _lockEnabledKey = 'app_lock_enabled';

  /// Saved as whole seconds; [_relockOnStartOnly] means "only on app start".
  static const String _relockSecondsKey = 'app_lock_relock_seconds';
  static const int _relockOnStartOnly = -1;

  final LocalAuthentication _localAuth = LocalAuthentication();

  bool _lockEnabled = false;
  Duration? _relockAfter = defaultRelockAfter;
  bool _isLocked = false;
  bool _isAuthenticating = false;
  String? _lastError;
  LocalAuthExceptionCode? _lastCode;
  DateTime? _backgroundedAt;

  /// Whether the user has turned App Lock on in Settings.
  bool get lockEnabled => _lockEnabled;

  /// How long the app can sit in the background before it locks again.
  /// Null means it only locks when the app starts.
  Duration? get relockAfter => _relockAfter;

  /// The Settings label for the current [relockAfter].
  String get relockAfterLabel => relockOptions
      .firstWhere(
        (option) => option.$1 == _relockAfter,
        orElse: () => (_relockAfter, '${_relockAfter?.inSeconds} seconds'),
      )
      .$2;

  /// Whether the lock screen should currently cover the app.
  bool get isLocked => _isLocked;

  /// Whether the system unlock prompt is currently showing.
  bool get isAuthenticating => _isAuthenticating;

  /// A message for the user about the last failed attempt, or null.
  String? get lastError => _lastError;

  /// Reads the saved settings. If App Lock is on, the app starts locked.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _lockEnabled = prefs.getBool(_lockEnabledKey) ?? false;
    final seconds = prefs.getInt(_relockSecondsKey);
    _relockAfter = seconds == null
        ? defaultRelockAfter
        : seconds < 0
            ? null
            : Duration(seconds: seconds);
    _isLocked = _lockEnabled;
    notifyListeners();
  }

  /// Whether this device can use App Lock at all (it needs biometrics or a
  /// screen lock, and a supported platform: Android, iOS, macOS or Windows).
  Future<bool> isSupported() async {
    try {
      return await _localAuth.isDeviceSupported();
    } on Exception {
      // e.g. MissingPluginException on web or Linux.
      return false;
    }
  }

  /// Turns App Lock on or off. The user must pass the device check first,
  /// so someone else can't quietly switch it off.
  ///
  /// Returns true if the setting was changed.
  Future<bool> setLockEnabled(bool enable) async {
    if (enable == _lockEnabled) return true;

    if (enable && !await isSupported()) {
      _lastError = 'This device has no fingerprint, face or screen lock '
          'set up, so App Lock can\'t be used.';
      notifyListeners();
      return false;
    }

    final verified = await _authenticate(
      enable
          ? 'Confirm it\'s you to turn on App Lock'
          : 'Confirm it\'s you to turn off App Lock',
    );
    if (!verified) return false;

    _lockEnabled = enable;
    _isLocked = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_lockEnabledKey, enable);
    notifyListeners();
    return true;
  }

  /// Changes how long the app can be in the background before it locks
  /// again. Pass null to only lock when the app starts.
  ///
  /// Making the lock less strict (a longer time) asks the user to verify
  /// first, the same as turning App Lock off. Returns true if it changed.
  Future<bool> setRelockAfter(Duration? value) async {
    if (value == _relockAfter) return true;

    final current = _relockAfter;
    final lessStrict =
        current != null && (value == null || value > current);
    if (_lockEnabled && lessStrict) {
      final verified =
          await _authenticate('Confirm it\'s you to change App Lock timing');
      if (!verified) return false;
    }

    _relockAfter = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      _relockSecondsKey,
      value == null ? _relockOnStartOnly : value.inSeconds,
    );
    notifyListeners();
    return true;
  }

  /// Shows the system prompt and unlocks the app if it succeeds.
  Future<bool> unlock() async {
    if (!_isLocked) return true;

    // If the device can no longer check who the user is (for example its
    // screen lock was removed), the lock can't protect anything and would
    // keep the user out forever, so turn it off instead.
    if (!await isSupported()) {
      await _disableWithoutCheck();
      return true;
    }

    final verified = await _authenticate('Unlock Jobs!Jobs!Jobs!');
    if (verified) {
      _isLocked = false;
      notifyListeners();
      return true;
    }

    if (_lastCode == LocalAuthExceptionCode.noCredentialsSet) {
      await _disableWithoutCheck();
      return true;
    }
    return false;
  }

  /// Call when the app goes to the background.
  void appPaused() {
    // The PIN/password screen can push the app to the background while the
    // prompt is open; that shouldn't count.
    if (!_lockEnabled || _relockAfter == null) return;
    if (_isAuthenticating || _isLocked) return;
    _backgroundedAt ??= DateTime.now();
  }

  /// Call when the app comes back. Returns true if the app just locked.
  bool appResumed() {
    final since = _backgroundedAt;
    _backgroundedAt = null;
    final relockAfter = _relockAfter;
    if (!_lockEnabled || since == null || relockAfter == null) return false;
    if (DateTime.now().difference(since) < relockAfter) return false;

    _isLocked = true;
    _lastError = null;
    notifyListeners();
    return true;
  }

  Future<bool> _authenticate(String reason) async {
    if (_isAuthenticating) return false;
    _isAuthenticating = true;
    _lastError = null;
    _lastCode = null;
    notifyListeners();

    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        // Allow the device PIN/pattern/password as well as biometrics.
        biometricOnly: false,
        // Keep the prompt going if the app is briefly backgrounded.
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException catch (e) {
      _lastCode = e.code;
      _lastError = _messageFor(e);
      return false;
    } on PlatformException catch (e) {
      _lastError = e.message ?? 'Couldn\'t verify it\'s you.';
      return false;
    } on Exception {
      _lastError = 'Couldn\'t verify it\'s you.';
      return false;
    } finally {
      _isAuthenticating = false;
      notifyListeners();
    }
  }

  Future<void> _disableWithoutCheck() async {
    _lockEnabled = false;
    _isLocked = false;
    _lastError = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_lockEnabledKey, false);
    notifyListeners();
  }

  static String? _messageFor(LocalAuthException e) {
    switch (e.code) {
      case LocalAuthExceptionCode.userCanceled:
      case LocalAuthExceptionCode.systemCanceled:
      case LocalAuthExceptionCode.authInProgress:
        return null; // Not an error worth showing; the Unlock button stays.
      case LocalAuthExceptionCode.noCredentialsSet:
        return 'Set up a screen lock (PIN, pattern or password) on this '
            'device to use App Lock.';
      case LocalAuthExceptionCode.temporaryLockout:
        return 'Too many attempts. Wait a moment and try again.';
      case LocalAuthExceptionCode.biometricLockout:
        return 'Biometrics are locked. Use your device PIN, pattern or '
            'password instead.';
      default:
        return e.description ?? 'Couldn\'t verify it\'s you.';
    }
  }
}
