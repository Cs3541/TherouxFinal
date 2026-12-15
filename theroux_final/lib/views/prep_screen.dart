import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/prep_resource.dart';

enum _WebOrVideo { web, video }

enum _SpotifyOrVideo { spotify, video }

/// Curated links for resumes, interviews, motivation and stress management,
/// organized into tabs.
class PrepScreen extends StatefulWidget {
  const PrepScreen({super.key});

  @override
  State<PrepScreen> createState() => _PrepScreenState();
}

class _PrepScreenState extends State<PrepScreen> {
  _WebOrVideo _interviewView = _WebOrVideo.web;
  _SpotifyOrVideo _stressView = _SpotifyOrVideo.spotify;

  Future<void> _open(PrepResource resource) async {
    var opened = false;
    try {
      // Opens in the browser, or the YouTube / Spotify app if installed.
      opened = await launchUrl(
        Uri.parse(resource.url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      opened = false;
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Couldn\'t open ${resource.url}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final onAppBar = colors.onPrimary;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Prep'),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: onAppBar,
            unselectedLabelColor: onAppBar.withValues(alpha: 0.7),
            indicatorColor: colors.secondary,
            indicatorWeight: 3,
            tabs: const [
              Tab(icon: Icon(Icons.description_outlined), text: 'Resume Tips'),
              Tab(
                icon: Icon(Icons.record_voice_over_outlined),
                text: 'Interview Help',
              ),
              Tab(icon: Icon(Icons.bolt_outlined), text: 'Motivation'),
              Tab(icon: Icon(Icons.spa_outlined), text: 'Stress Management'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _ResourceList(
              heading: 'Resume Tips',
              blurb: 'Guides from university career centers and career/HR '
                  'experts.',
              resources: PrepResources.resumeTips,
              onOpen: _open,
            ),
            _ResourceList(
              heading: 'Interview Help',
              blurb: _interviewView == _WebOrVideo.web
                  ? 'Trusted guides to doing well in an interview, for '
                      'candidates.'
                  : 'Videos from universities and trusted career publishers.',
              switcher: SegmentedButton<_WebOrVideo>(
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: const [
                  ButtonSegment(
                    value: _WebOrVideo.web,
                    label: Text('Web'),
                    icon: Icon(Icons.public),
                  ),
                  ButtonSegment(
                    value: _WebOrVideo.video,
                    label: Text('Video'),
                    icon: Icon(Icons.play_circle_outline),
                  ),
                ],
                selected: {_interviewView},
                onSelectionChanged: (s) =>
                    setState(() => _interviewView = s.first),
              ),
              resources: _interviewView == _WebOrVideo.web
                  ? PrepResources.interviewWeb
                  : PrepResources.interviewVideos,
              onOpen: _open,
            ),
            _ResourceList(
              heading: 'Motivation',
              blurb: 'Talks to keep you going through rejection, long '
                  'searches and interview nerves.',
              resources: PrepResources.motivationVideos,
              onOpen: _open,
            ),
            _ResourceList(
              heading: 'Stress Management',
              blurb: _stressView == _SpotifyOrVideo.spotify
                  ? 'Spotify playlists of nature sounds, white noise and '
                      'meditation music.'
                  : 'Guided meditation, tapping and affirmations.',
              footnote: 'These can help in the moment, but they aren\'t a '
                  'substitute for professional care. If stress feels '
                  'overwhelming, consider reaching out to a counselor or '
                  'doctor.',
              switcher: SegmentedButton<_SpotifyOrVideo>(
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: const [
                  ButtonSegment(
                    value: _SpotifyOrVideo.spotify,
                    label: Text('Spotify'),
                    icon: Icon(Icons.queue_music),
                  ),
                  ButtonSegment(
                    value: _SpotifyOrVideo.video,
                    label: Text('Video'),
                    icon: Icon(Icons.play_circle_outline),
                  ),
                ],
                selected: {_stressView},
                onSelectionChanged: (s) =>
                    setState(() => _stressView = s.first),
              ),
              resources: _stressView == _SpotifyOrVideo.spotify
                  ? PrepResources.stressPlaylists
                  : PrepResources.stressVideos,
              onOpen: _open,
            ),
          ],
        ),
      ),
    );
  }
}

/// One tab's content: optional switch, heading, blurb, then the cards.
class _ResourceList extends StatelessWidget {
  const _ResourceList({
    required this.heading,
    required this.blurb,
    required this.resources,
    required this.onOpen,
    this.switcher,
    this.footnote,
  });

  final String heading;
  final String blurb;
  final List<PrepResource> resources;
  final ValueChanged<PrepResource> onOpen;
  final Widget? switcher;
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        if (switcher != null) ...[
          Center(child: switcher!),
          const SizedBox(height: 16),
        ],
        Text(heading, style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          blurb,
          style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        for (final (index, resource) in resources.indexed)
          if (resource.isVideo)
            _VideoCard(resource: resource, onTap: () => onOpen(resource))
          else if (resource.isSpotify)
            _SpotifyCard(resource: resource, onTap: () => onOpen(resource))
          else
            _WebCard(
              rank: index + 1,
              resource: resource,
              onTap: () => onOpen(resource),
            ),
        if (footnote != null) ...[
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  footnote!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _WebCard extends StatelessWidget {
  const _WebCard({
    required this.rank,
    required this.resource,
    required this.onTap,
  });

  final int rank;
  final PrepResource resource;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: theme.colorScheme.onPrimary,
                child: Text('$rank'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _CardText(resource: resource),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.open_in_new,
                size: 20,
                semanticLabel: 'Opens in browser',
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpotifyCard extends StatelessWidget {
  const _SpotifyCard({required this.resource, required this.onTap});

  final PrepResource resource;
  final VoidCallback onTap;

  static const Color _spotifyGreen = Color(0xFF1DB954);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 88,
              height: 88,
              color: _spotifyGreen,
              child: const Icon(
                Icons.queue_music,
                size: 44,
                color: Colors.black,
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: _CardText(
                  resource: resource,
                  sourceLabel: 'Spotify playlist',
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Icon(
                Icons.open_in_new,
                size: 20,
                semanticLabel: 'Opens Spotify',
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VideoCard extends StatelessWidget {
  const _VideoCard({required this.resource, required this.onTap});

  final PrepResource resource;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    resource.thumbnailUrl!,
                    fit: BoxFit.cover,
                    semanticLabel: 'Thumbnail for ${resource.title}',
                    errorBuilder: (context, _, _) => ColoredBox(
                      color: theme.colorScheme.primary,
                      child: Icon(
                        Icons.ondemand_video,
                        size: 56,
                        color: theme.colorScheme.onPrimary,
                      ),
                    ),
                  ),
                  const Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(8),
                        child: Icon(
                          Icons.play_arrow,
                          size: 40,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: _CardText(
                resource: resource,
                sourceLabel: '${resource.source} · YouTube',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Title, source line and description, shared by all card types.
class _CardText extends StatelessWidget {
  const _CardText({required this.resource, this.sourceLabel});

  final PrepResource resource;
  final String? sourceLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(resource.title, style: theme.textTheme.titleSmall),
        const SizedBox(height: 2),
        Text(
          sourceLabel ?? resource.source,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(resource.description),
      ],
    );
  }
}
