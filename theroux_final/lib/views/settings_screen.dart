import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/authenticate_user.dart';
import '../models/location_cost.dart';
import '../presenters/apply_settings.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = ApplySettings.instance;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          return ListView(
            children: [
              ExpansionTile(
                leading: const Icon(Icons.palette_outlined),
                title: const Text('Theme colors'),
                subtitle: const Text('Change the primary and secondary colors'),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ColorSection(
                    title: 'Primary color',
                    selected: settings.primaryColor,
                    onSelected: settings.setPrimaryColor,
                  ),
                  const SizedBox(height: 16),
                  _ColorSection(
                    title: 'Secondary color',
                    selected: settings.secondaryColor,
                    onSelected: settings.setSecondaryColor,
                  ),
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed:
                          settings.isDefault ? null : settings.resetToDefaults,
                      icon: const Icon(Icons.restart_alt),
                      label: const Text('Reset to maroon and gold'),
                    ),
                  ),
                ],
              ),
              const Divider(height: 1),
              const _AppLockTile(),
              const Divider(height: 1),
              const _AboutSection(),
            ],
          );
        },
      ),
    );
  }
}

/// Switch that turns App Lock on or off. Disabled on devices that can't
/// use it (no biometrics or screen lock, or an unsupported platform).
class _AppLockTile extends StatefulWidget {
  const _AppLockTile();

  @override
  State<_AppLockTile> createState() => _AppLockTileState();
}

class _AppLockTileState extends State<_AppLockTile> {
  final AuthenticateUser _auth = AuthenticateUser.instance;
  late final Future<bool> _supported = _auth.isSupported();

  Future<void> _toggle(bool enable) async {
    final changed = await _auth.setLockEnabled(enable);
    if (!changed) _showLastError();
  }

  Future<void> _chooseRelockTime() async {
    final current = _auth.relockAfter;
    final chosen = await showDialog<(Duration?, String)>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Lock again after leaving the app'),
        children: [
          for (final option in AuthenticateUser.relockOptions)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(option),
              child: Row(
                children: [
                  Expanded(child: Text(option.$2)),
                  if (option.$1 == current)
                    Icon(
                      Icons.check,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
    if (chosen == null) return; // Dialog dismissed.
    final changed = await _auth.setRelockAfter(chosen.$1);
    if (!changed) _showLastError();
  }

  void _showLastError() {
    if (!mounted || _auth.lastError == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(_auth.lastError!)));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _supported,
      builder: (context, snapshot) {
        final supported = snapshot.data ?? false;
        return ListenableBuilder(
          listenable: _auth,
          builder: (context, _) {
            final canEdit = supported && !_auth.isAuthenticating;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.lock_outline),
                  title: const Text('App Lock'),
                  subtitle: Text(
                    supported
                        ? 'Require your fingerprint, face or device PIN to '
                            'open the app'
                        : snapshot.connectionState == ConnectionState.done
                            ? 'Not available on this device'
                            : 'Checking this device…',
                  ),
                  value: _auth.lockEnabled,
                  onChanged: canEdit ? _toggle : null,
                ),
                ListTile(
                  enabled: canEdit && _auth.lockEnabled,
                  leading: const Icon(Icons.timer_outlined),
                  title: const Text('Lock again after leaving the app'),
                  subtitle: Text(_auth.relockAfterLabel),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _chooseRelockTime,
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// A label, the current color, and a row of swatches to pick from.
class _ColorSection extends StatelessWidget {
  const _ColorSection({
    required this.title,
    required this.selected,
    required this.onSelected,
  });

  final String title;
  final Color selected;
  final ValueChanged<Color> onSelected;

  static const Map<String, Color> _palette = {
    'Maroon': ApplySettings.defaultPrimary,
    'Gold': ApplySettings.defaultSecondary,
    'Red': Color(0xFFC62828),
    'Orange': Color(0xFFEF6C00),
    'Yellow': Color(0xFFFFEB3B),
    'Green': Color(0xFF2E7D32),
    'Teal': Color(0xFF00796B),
    'Blue': Color(0xFF1565C0),
    'Navy': Color(0xFF0D1B4C),
    'Purple': Color(0xFF6A1B9A),
    'Pink': Color(0xFFD81B60),
    'Brown': Color(0xFF5D4037),
    'Gray': Color(0xFF616161),
    'Black': Color(0xFF000000),
    'White': Color(0xFFFFFFFF),
  };

  @override
  Widget build(BuildContext context) {
    final selectedName = _palette.entries
        .firstWhere(
          (e) => e.value == selected,
          orElse: () => const MapEntry('Custom', Colors.transparent),
        )
        .key;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$title: $selectedName',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final entry in _palette.entries)
              _Swatch(
                name: entry.key,
                color: entry.value,
                isSelected: entry.value == selected,
                onTap: () => onSelected(entry.value),
              ),
          ],
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.name,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  final String name;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: name,
      child: Semantics(
        button: true,
        selected: isSelected,
        label: '$name color',
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected
                    ? Theme.of(context).colorScheme.onSurface
                    : Colors.black26,
                width: isSelected ? 3 : 1,
              ),
            ),
            child: isSelected
                ? Icon(Icons.check, color: ApplySettings.onColor(color))
                : null,
          ),
        ),
      ),
    );
  }
}

/// Credits and data attribution.
class _AboutSection extends StatelessWidget {
  const _AboutSection();

  static const String _kaggleUrl =
      'https://www.kaggle.com/datasets/emreksz/software-engineer-jobs-and-salaries-2024';

  Future<void> _openUrl(BuildContext context, String url) async {
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      opened = false;
    }
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Couldn\'t open $url')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final linkColor = theme.colorScheme.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
          child: Text(
            'About',
            style: theme.textTheme.titleSmall?.copyWith(
              color: linkColor,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const ListTile(
          leading: Icon(Icons.brush_outlined),
          title: Text('Designer'),
          subtitle: Text('Harry Theroux'),
        ),
        const ListTile(
          leading: Icon(Icons.code),
          title: Text('Developer'),
          subtitle: Text('Harry Theroux and Claude'),
        ),
        const ListTile(
          leading: Icon(Icons.storage_outlined),
          title: Text('Data Sources'),
        ),
        _SourceTile(
          citation: 'Software Engineer Jobs & Salaries 2024, by emreksz on '
              'Kaggle. Job postings and salary ranges.',
          url: _kaggleUrl,
          onTap: () => _openUrl(context, _kaggleUrl),
        ),
        _SourceTile(
          citation: '${LocationCost.sourceName}. Cost of living for each '
              'posting location (U.S. average = 100), using the metro area '
              'where available and the state otherwise.',
          url: LocationCost.sourceUrl,
          onTap: () => _openUrl(context, LocationCost.sourceUrl),
        ),
        _SourceTile(
          citation: '${LocationCost.crosswalkName}. Used to match each city '
              'to its county and metro area.',
          url: LocationCost.crosswalkUrl,
          onTap: () => _openUrl(context, LocationCost.crosswalkUrl),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// One cited data source: citation text, the link, and tap to open it.
class _SourceTile extends StatelessWidget {
  const _SourceTile({
    required this.citation,
    required this.url,
    required this.onTap,
  });

  final String citation;
  final String url;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final linkColor = Theme.of(context).colorScheme.primary;
    return ListTile(
      // Indented to sit under the "Data Sources" heading.
      contentPadding: const EdgeInsets.only(left: 72, right: 16),
      title: Text(citation),
      subtitle: Text(
        url,
        style: TextStyle(
          color: linkColor,
          decoration: TextDecoration.underline,
          decorationColor: linkColor,
        ),
      ),
      trailing: const Icon(Icons.open_in_new, semanticLabel: 'Opens in browser'),
      onTap: onTap,
    );
  }
}
