import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../models/user_profile.dart';

/// Profile picture and greeting, then links to the user's resume and
/// LinkedIn profile (or prompts to add them).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final profile = UserProfile.instance;

    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      body: ListenableBuilder(
        listenable: profile,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
          children: [
            const Center(child: _ProfilePicture()),
            const SizedBox(height: 16),
            const _Greeting(),
            const SizedBox(height: 32),
            _LinkCard(
              icon: Icons.description_outlined,
              title: 'Resume',
              linkText: profile.resumeName ?? 'Upload Resume',
              hasValue: profile.hasResume,
              onLinkTap: () => profile.hasResume
                  ? _openResume(context)
                  : _showResumeForm(context),
              menuItems: const [
                _MenuItem('replace', 'Replace resume', Icons.upload_file),
                _MenuItem('remove', 'Remove resume', Icons.delete_outline),
              ],
              onMenuSelected: (value) {
                if (value == 'replace') _showResumeForm(context);
                if (value == 'remove') profile.removeResume();
              },
            ),
            const SizedBox(height: 12),
            _LinkCard(
              icon: Icons.link,
              title: 'LinkedIn Profile',
              linkText: profile.linkedInUrl == null
                  ? 'Add your profile'
                  : profile.linkedInUrl!.replaceFirst('https://www.', ''),
              hasValue: profile.hasLinkedIn,
              onLinkTap: () => profile.hasLinkedIn
                  ? _openLinkedIn(context)
                  : _showLinkedInForm(context),
              menuItems: const [
                _MenuItem('edit', 'Change link', Icons.edit_outlined),
                _MenuItem('remove', 'Remove link', Icons.delete_outline),
              ],
              onMenuSelected: (value) {
                if (value == 'edit') _showLinkedInForm(context);
                if (value == 'remove') profile.setLinkedInUrl(null);
              },
            ),
          ],
        ),
      ),
    );
  }

  static void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openResume(BuildContext context) async {
    final error = await UserProfile.instance.openResume();
    if (error != null && context.mounted) _showMessage(context, error);
  }

  Future<void> _openLinkedIn(BuildContext context) async {
    final error = await UserProfile.instance.openLinkedIn();
    if (error != null && context.mounted) _showMessage(context, error);
  }

  Future<void> _showResumeForm(BuildContext context) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => const _ResumeUploadDialog(),
    );
    if (saved == true && context.mounted) {
      _showMessage(context, 'Resume saved.');
    }
  }

  Future<void> _showLinkedInForm(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _LinkedInDialog(
        initialValue: UserProfile.instance.linkedInUrl,
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Picture and greeting
// -----------------------------------------------------------------------------

class _ProfilePicture extends StatelessWidget {
  const _ProfilePicture();

  static const double _radius = 56;

  Future<void> _showOptions(BuildContext context) async {
    final profile = UserProfile.instance;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(
                profile.photoPath == null ? 'Choose a picture' : 'Change picture',
              ),
              onTap: () => Navigator.of(context).pop('choose'),
            ),
            if (profile.photoPath != null)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Remove picture'),
                onTap: () => Navigator.of(context).pop('remove'),
              ),
          ],
        ),
      ),
    );

    try {
      if (choice == 'choose') await profile.pickPhoto();
      if (choice == 'remove') await profile.removePhoto();
    } catch (e) {
      if (context.mounted) {
        HomeScreen._showMessage(context, 'Couldn\'t update the picture: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = UserProfile.instance;
    final colors = Theme.of(context).colorScheme;
    final photo = profile.photoPath;
    final initials = profile.initials;

    return Semantics(
      button: true,
      label: photo == null ? 'Add profile picture' : 'Change profile picture',
      child: GestureDetector(
        onTap: () => _showOptions(context),
        child: Stack(
          children: [
            CircleAvatar(
              radius: _radius,
              backgroundColor: colors.primary,
              foregroundColor: colors.onPrimary,
              foregroundImage: photo == null ? null : FileImage(File(photo)),
              child: initials.isEmpty
                  ? const Icon(Icons.person, size: _radius)
                  : Text(
                      initials,
                      style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: CircleAvatar(
                radius: 18,
                backgroundColor: colors.secondary,
                foregroundColor: colors.onSecondary,
                child: const Icon(Icons.camera_alt, size: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting();

  Future<void> _editName(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _NameDialog(initialValue: UserProfile.instance.name),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = UserProfile.instance.name;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            'Hello, ${name ?? 'there'}!',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
        ),
        IconButton(
          tooltip: name == null ? 'Add your name' : 'Change your name',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => _editName(context),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Resume / LinkedIn cards
// -----------------------------------------------------------------------------

class _MenuItem {
  const _MenuItem(this.value, this.label, this.icon);
  final String value;
  final String label;
  final IconData icon;
}

/// A titled card whose main content is a tappable link. When a value is
/// set, a ⋮ menu offers changing or removing it.
class _LinkCard extends StatelessWidget {
  const _LinkCard({
    required this.icon,
    required this.title,
    required this.linkText,
    required this.hasValue,
    required this.onLinkTap,
    required this.menuItems,
    required this.onMenuSelected,
  });

  final IconData icon;
  final String title;
  final String linkText;
  final bool hasValue;
  final VoidCallback onLinkTap;
  final List<_MenuItem> menuItems;
  final ValueChanged<String> onMenuSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final linkColor = theme.colorScheme.primary;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Row(
          children: [
            Icon(icon, color: linkColor),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Semantics(
                    link: true,
                    child: InkWell(
                      onTap: onLinkTap,
                      borderRadius: BorderRadius.circular(4),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!hasValue) ...[
                              Icon(Icons.add, size: 18, color: linkColor),
                              const SizedBox(width: 4),
                            ],
                            Flexible(
                              child: Text(
                                linkText,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: linkColor,
                                  fontWeight: FontWeight.w600,
                                  decoration: TextDecoration.underline,
                                  decorationColor: linkColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (hasValue)
              PopupMenuButton<String>(
                tooltip: 'More options',
                onSelected: onMenuSelected,
                itemBuilder: (_) => [
                  for (final item in menuItems)
                    PopupMenuItem(
                      value: item.value,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(item.icon),
                        title: Text(item.label),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Forms
// -----------------------------------------------------------------------------

/// Pick a local file, then save it as the user's resume.
class _ResumeUploadDialog extends StatefulWidget {
  const _ResumeUploadDialog();

  @override
  State<_ResumeUploadDialog> createState() => _ResumeUploadDialogState();
}

class _ResumeUploadDialogState extends State<_ResumeUploadDialog> {
  PlatformFile? _file;
  bool _busy = false;
  String? _error;

  Future<void> _choose() async {
    setState(() => _error = null);
    try {
      final file = await UserProfile.instance.chooseResumeFile();
      if (file != null && mounted) setState(() => _file = file);
    } catch (e) {
      if (mounted) setState(() => _error = 'Couldn\'t open the file picker: $e');
    }
  }

  Future<void> _save() async {
    final file = _file;
    if (file == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await UserProfile.instance.saveResume(file);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Couldn\'t save the resume: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final extensions = UserProfile.resumeExtensions
        .map((e) => e.toUpperCase())
        .join(', ');

    return AlertDialog(
      title: const Text('Upload Resume'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Choose a file from this device ($extensions).'),
          const SizedBox(height: 16),
          InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Selected file',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.insert_drive_file_outlined),
            ),
            child: Text(
              _file?.name ?? 'No file chosen',
              overflow: TextOverflow.ellipsis,
              style: _file == null
                  ? TextStyle(color: theme.colorScheme.onSurfaceVariant)
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : _choose,
            icon: const Icon(Icons.folder_open),
            label: Text(_file == null ? 'Choose file' : 'Choose a different file'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: (_file == null || _busy) ? null : _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}

/// Enter or change the LinkedIn profile link.
class _LinkedInDialog extends StatefulWidget {
  const _LinkedInDialog({this.initialValue});

  final String? initialValue;

  @override
  State<_LinkedInDialog> createState() => _LinkedInDialogState();
}

class _LinkedInDialogState extends State<_LinkedInDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialValue);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final url = UserProfile.normalizeLinkedIn(_controller.text)!;
    await UserProfile.instance.setLinkedInUrl(url);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('LinkedIn Profile'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'Profile link',
            hintText: 'linkedin.com/in/your-name',
            helperText: 'Paste your profile link or type your profile name',
            prefixIcon: Icon(Icons.link),
            border: OutlineInputBorder(),
          ),
          validator: (value) =>
              UserProfile.normalizeLinkedIn(value ?? '') == null
                  ? 'Enter a link like linkedin.com/in/your-name'
                  : null,
          onFieldSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

/// Enter or change the name used in the greeting.
class _NameDialog extends StatefulWidget {
  const _NameDialog({this.initialValue});

  final String? initialValue;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialValue);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await UserProfile.instance.setName(_controller.text);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Your name'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          labelText: 'Name',
          border: OutlineInputBorder(),
        ),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
