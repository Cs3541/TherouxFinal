import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// The user's name, profile picture, resume and LinkedIn link.
///
/// Picked files are copied into the app's own storage (the picker may only
/// hand back a temporary copy), and their locations are saved with
/// shared_preferences, so everything survives app restarts.
///
/// Call [load] once before `runApp`.
class UserProfile extends ChangeNotifier {
  UserProfile._();
  static final UserProfile instance = UserProfile._();

  static const List<String> resumeExtensions = [
    'pdf',
    'doc',
    'docx',
    'odt',
    'rtf',
    'txt',
  ];

  static const String _nameKey = 'profile_name';
  static const String _photoKey = 'profile_photo_path';
  static const String _resumePathKey = 'profile_resume_path';
  static const String _resumeNameKey = 'profile_resume_name';
  static const String _linkedInKey = 'profile_linkedin_url';

  String? _name;
  String? _photoPath;
  String? _resumePath;
  String? _resumeName;
  String? _linkedInUrl;

  /// The user's name, or null if they haven't set one.
  String? get name => _name;

  /// Local path of the profile picture, or null.
  String? get photoPath => _photoPath;

  /// Local path of the saved resume copy, or null.
  String? get resumePath => _resumePath;

  /// The resume's original file name, shown as the link text.
  String? get resumeName => _resumeName;

  /// Full LinkedIn profile URL, or null.
  String? get linkedInUrl => _linkedInUrl;

  bool get hasResume => _resumePath != null;
  bool get hasLinkedIn => _linkedInUrl != null;

  /// "Jane Doe" -> "JD"; used when there's no picture.
  String get initials {
    final words = (_name ?? '').trim().split(RegExp(r'\s+'));
    return words
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _name = prefs.getString(_nameKey);
    _photoPath = prefs.getString(_photoKey);
    _resumePath = prefs.getString(_resumePathKey);
    _resumeName = prefs.getString(_resumeNameKey);
    _linkedInUrl = prefs.getString(_linkedInKey);

    // Forget files that have gone missing (e.g. app storage was cleared).
    if (_photoPath != null && !File(_photoPath!).existsSync()) {
      _photoPath = null;
      await prefs.remove(_photoKey);
    }
    if (_resumePath != null && !File(_resumePath!).existsSync()) {
      _resumePath = null;
      _resumeName = null;
      await prefs.remove(_resumePathKey);
      await prefs.remove(_resumeNameKey);
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Name
  // ---------------------------------------------------------------------------

  Future<void> setName(String? name) async {
    final trimmed = name?.trim();
    _name = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    final prefs = await SharedPreferences.getInstance();
    if (_name == null) {
      await prefs.remove(_nameKey);
    } else {
      await prefs.setString(_nameKey, _name!);
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Profile picture
  // ---------------------------------------------------------------------------

  /// Lets the user choose an image and makes it their profile picture.
  /// Returns false if they cancelled.
  Future<bool> pickPhoto() async {
    final picked = await FilePicker.pickFile(
      type: FileType.image,
      dialogTitle: 'Choose a profile picture',
    );
    if (picked == null) return false;

    final saved = await _saveCopy(picked, 'photo');
    final old = _photoPath;
    _photoPath = saved;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_photoKey, saved);
    await _deleteQuietly(old);
    notifyListeners();
    return true;
  }

  Future<void> removePhoto() async {
    final old = _photoPath;
    _photoPath = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_photoKey);
    await _deleteQuietly(old);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Resume
  // ---------------------------------------------------------------------------

  /// Opens the system file picker for a resume. Returns null if cancelled.
  /// Nothing is saved until [saveResume] is called.
  Future<PlatformFile?> chooseResumeFile() {
    return FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: resumeExtensions,
      dialogTitle: 'Choose your resume',
    );
  }

  /// Copies [file] into app storage and makes it the user's resume.
  Future<void> saveResume(PlatformFile file) async {
    final saved = await _saveCopy(file, 'resume');
    final old = _resumePath;
    _resumePath = saved;
    _resumeName = file.name;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_resumePathKey, saved);
    await prefs.setString(_resumeNameKey, file.name);
    await _deleteQuietly(old);
    notifyListeners();
  }

  Future<void> removeResume() async {
    final old = _resumePath;
    _resumePath = null;
    _resumeName = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_resumePathKey);
    await prefs.remove(_resumeNameKey);
    await _deleteQuietly(old);
    notifyListeners();
  }

  /// Opens the resume in the device's default app for that file type.
  /// Returns an error message, or null if it opened.
  Future<String?> openResume() async {
    final path = _resumePath;
    if (path == null) return 'No resume has been uploaded.';
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        final result = await OpenFilex.open(path);
        return result.type == ResultType.done
            ? null
            : 'Couldn\'t open the resume: ${result.message}';
      }
      // Windows, macOS and Linux open local files through url_launcher.
      final opened = await launchUrl(Uri.file(path));
      return opened ? null : 'Couldn\'t open the resume.';
    } catch (e) {
      return 'Couldn\'t open the resume: $e';
    }
  }

  // ---------------------------------------------------------------------------
  // LinkedIn
  // ---------------------------------------------------------------------------

  /// Turns what the user typed into a full LinkedIn profile URL, or returns
  /// null if it isn't one. Accepts "linkedin.com/in/jane-doe", a full
  /// https link, or just the profile name "jane-doe".
  static String? normalizeLinkedIn(String input) {
    var text = input.trim();
    if (text.isEmpty) return null;

    // Just a profile name, e.g. "jane-doe".
    if (RegExp(r'^[A-Za-z0-9\-_%]+$').hasMatch(text)) {
      return 'https://www.linkedin.com/in/$text';
    }

    if (!text.contains('://')) text = 'https://$text';
    final uri = Uri.tryParse(text);
    if (uri == null) return null;

    final host = uri.host.toLowerCase();
    final isLinkedIn = host == 'linkedin.com' || host.endsWith('.linkedin.com');
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (!isLinkedIn || segments.length < 2 || segments.first != 'in') {
      return null;
    }
    return 'https://www.linkedin.com/in/${segments[1]}';
  }

  /// Saves the profile link. Pass null to remove it.
  Future<void> setLinkedInUrl(String? url) async {
    _linkedInUrl = url;
    final prefs = await SharedPreferences.getInstance();
    if (url == null) {
      await prefs.remove(_linkedInKey);
    } else {
      await prefs.setString(_linkedInKey, url);
    }
    notifyListeners();
  }

  /// Opens the profile in the browser or LinkedIn app.
  /// Returns an error message, or null if it opened.
  Future<String?> openLinkedIn() async {
    final url = _linkedInUrl;
    if (url == null) return 'No LinkedIn profile has been added.';
    try {
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      return opened ? null : 'Couldn\'t open $url';
    } catch (e) {
      return 'Couldn\'t open $url: $e';
    }
  }

  // ---------------------------------------------------------------------------
  // File helpers
  // ---------------------------------------------------------------------------

  /// Copies a picked file into <app support>/profile/ with a unique name
  /// (so a replaced picture never shows a cached old image).
  Future<String> _saveCopy(PlatformFile file, String prefix) async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, 'profile'));
    await dir.create(recursive: true);

    final extension = (file.extension ?? p.extension(file.name))
        .replaceFirst('.', '')
        .toLowerCase();
    final fileName = '${prefix}_${DateTime.now().millisecondsSinceEpoch}'
        '${extension.isEmpty ? '' : '.$extension'}';
    final target = File(p.join(dir.path, fileName));

    final source = file.path;
    if (source != null && File(source).existsSync()) {
      await File(source).copy(target.path);
    } else {
      await target.writeAsBytes(await file.readAsBytes(), flush: true);
    }
    return target.path;
  }

  static Future<void> _deleteQuietly(String? path) async {
    if (path == null) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // An old copy left behind isn't worth bothering the user about.
    }
  }
}
