import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../core/analytics.dart';
import '../core/media/audio_player_service.dart';
import '../core/media/embed_video.dart';
import '../core/media/hls_video_player.dart';
import '../core/media/screen_awake.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/brand.dart';
import '../core/widgets/responsive.dart';
import '../data/models.dart';
import '../data/providers.dart';
import 'downloads.dart';
import 'live_chat.dart';

String _sermonMeta(Sermon s) => [
      s.speaker,
      if (s.preachedOn != null) DateFormat('d MMM y', 'fr_FR').format(s.preachedOn!),
    ].whereType<String>().join(' · ');

void openSermon(BuildContext context, Sermon s, {DownloadedTrack? offline}) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => SermonPlayerScreen(sermon: s, offline: offline)));
}

/// Onglet Cultes : enregistrements publiés par l'église, comme une chaîne vidéo.
class SermonsScreen extends ConsumerStatefulWidget {
  const SermonsScreen({super.key}) : cultesOnly = false;

  /// Onglet « Vidéos » du menu : uniquement les cultes.
  const SermonsScreen.cultes({super.key}) : cultesOnly = true;

  final bool cultesOnly;

  @override
  ConsumerState<SermonsScreen> createState() => _SermonsScreenState();
}

class _SermonsScreenState extends ConsumerState<SermonsScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  Future<List<Sermon>>? _results;
  bool _offline = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _setSection(String section) {
    _search.clear();
    setState(() {
      _results = null;
      _offline = false;
    });
    ref.read(videoSectionProvider.notifier).state = section;
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      setState(() => _results = v.trim().length < 2 ? null : searchSermons(v.trim(), section: widget.cultesOnly ? 'cultes' : ref.read(videoSectionProvider)));
    });
  }

  @override
  Widget build(BuildContext context) {
    final section = widget.cultesOnly ? 'cultes' : ref.watch(videoSectionProvider);
    final isCultes = section == 'cultes';
    final picked = ref.watch(sermonCategoryProvider);
    // Un filtre qui n'existe pas dans la rubrique affichée revient à « Tous ».
    final category = picked == null || isCultes || picked == SermonCategory.spots ? picked : null;
    final sermons = ref.watch(sermonsProvider((section, category)));
    final downloads = ref.watch(downloadsProvider);

    Widget chip(String label, bool selected, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text(label),
            selected: selected,
            onSelected: (_) => onTap(),
            showCheckmark: false,
            labelStyle: TextStyle(color: selected ? AppColors.navyDeep : Colors.white, fontWeight: FontWeight.w600, fontSize: 12.5),
            selectedColor: Colors.white,
            backgroundColor: const Color(0x1AFFFFFF),
            side: BorderSide.none,
            shape: const StadiumBorder(),
          ),
        );

    Widget list;
    if (_results != null) {
      list = FutureBuilder<List<Sermon>>(
        future: _results,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          final r = snap.data ?? const <Sermon>[];
          return r.isEmpty ? const _Message('Aucune vidéo trouvée.') : _SermonList(items: r);
        },
      );
    } else if (_offline) {
      list = downloads.items.isEmpty
          ? const _Message('Aucun culte téléchargé.\nOuvrez un culte puis touchez « Télécharger ».')
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
              children: [for (final t in downloads.items) SermonTile(sermon: t.item, offline: t)],
            );
    } else {
      list = sermons.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const _Message('Connexion impossible pour le moment.'),
        data: (items) => items.isEmpty
            ? _Message(category != null ? 'Aucune vidéo dans cette catégorie pour le moment.' : isCultes ? 'Les cultes arrivent bientôt.' : 'Les ${Sermon.sectionTitle(section)} arrivent bientôt.')
            : _SermonList(items: items),
      );
    }

    return MaxWidth(
      maxWidth: 900,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Deux pages : les cultes et les vidéos Conacce
        Padding(
          padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 14, 20, 12),
          child: widget.cultesOnly
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Vidéos', style: AppTheme.title(size: 26, weight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  const Text('Cultes, enseignements et temps forts, à revoir quand vous voulez.', style: TextStyle(color: AppColors.mist, fontSize: 13)),
                ])
              : Row(children: [
            // La Conacce et ses projets d'abord, les cultes ensuite.
            Expanded(child: _SectionTab(label: 'Conacce', selected: section == 'conacce', onTap: () => _setSection('conacce'))),
            const SizedBox(width: 8),
            Expanded(child: _SectionTab(label: 'CIU', selected: section == 'ciu', onTap: () => _setSection('ciu'))),
            const SizedBox(width: 8),
            Expanded(child: _SectionTab(label: 'Cultes', selected: isCultes, onTap: () => _setSection('cultes'))),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            controller: _search,
            onChanged: _onSearch,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: isCultes ? 'Rechercher un culte, un thème, un orateur…' : 'Rechercher une vidéo ${section == 'ciu' ? 'CIU' : 'Conacce'}…',
              prefixIcon: const Icon(Icons.search_rounded, color: AppColors.muted),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Effacer',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _search.clear();
                        setState(() => _results = null);
                      },
                    ),
            ),
          ),
        ),
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 10, 12, 4),
            children: [
              chip('Tous', category == null && !_offline, () => setState(() {
                    _offline = false;
                    ref.read(sermonCategoryProvider.notifier).state = null;
                  })),
              // Vidéos Conacce et CIU : seulement « Spots » ; Cultes : Culte spécial, Temps forts, Spots.
              for (final c in isCultes ? SermonCategory.shown : const [SermonCategory.spots])
                chip(c.label, category == c && !_offline, () => setState(() {
                      _offline = false;
                      ref.read(sermonCategoryProvider.notifier).state = c;
                    })),
              if (DownloadsController.supported) chip('Téléchargés', _offline, () => setState(() => _offline = true)),
            ],
          ),
        ),
        Expanded(child: list),
      ]),
    );
  }
}

class _SectionTab extends StatelessWidget {
  const _SectionTab({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        height: 46,
        decoration: BoxDecoration(
          gradient: selected ? AppColors.sunGradient : AppColors.cardGradient,
          borderRadius: BorderRadius.circular(14),
          border: selected ? null : Border.all(color: const Color(0x22FFFFFF)),
        ),
        alignment: Alignment.center,
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: AppTheme.title(size: 13, color: selected ? AppColors.navy : Colors.white)),
      ),
    );
  }
}

class _SermonList extends StatelessWidget {
  const _SermonList({required this.items});

  final List<Sermon> items;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        // Grandes cartes comme sur une appli vidéo : une par ligne sur téléphone, 2 ou 3 sur grand écran.
        final cols = c.maxWidth >= 860 ? 3 : c.maxWidth >= 560 ? 2 : 1;
        const gap = 14.0;
        final cw = (c.maxWidth - 32 - gap * (cols - 1)) / cols;
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, crossAxisSpacing: gap, mainAxisSpacing: 20, mainAxisExtent: cw * 9 / 16 + 80),
          itemCount: items.length,
          itemBuilder: (context, i) => VideoCard(sermon: items[i]),
        );
      });
}

/// Grande carte vidéo : image 16:9 aux coins arrondis, puis le rond de la chaîne, le titre et les infos.
class VideoCard extends StatelessWidget {
  const VideoCard({super.key, required this.sermon});

  final Sermon sermon;

  @override
  Widget build(BuildContext context) {
    final s = sermon;
    final meta = [_sermonMeta(s), if (s.viewCount > 0) '${s.viewCount} vues'].where((e) => e.isNotEmpty).join(' · ');
    return InkWell(
      onTap: () => openSermon(context, s),
      borderRadius: BorderRadius.circular(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(fit: StackFit.expand, children: [
            NetCover(url: s.coverUrl, radius: 16),
            if (s.durationLabel != null)
              Positioned(
                right: 8,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0xCC000000), borderRadius: BorderRadius.circular(5)),
                  child: Text(s.durationLabel!, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Logo CONACCE seulement sur les vidéos de la Conacce (pas sur celles du Général).
          if (s.section != 'cultes') ...[const ChannelDot(), const SizedBox(width: 10)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, height: 1.3)),
              const SizedBox(height: 3),
              Text(meta.isEmpty ? (s.section == 'cultes' ? 'Cultes et enseignements' : 'Conacce Afrique') : meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            ]),
          ),
        ]),
      ]),
    );
  }
}

/// Le petit rond de la chaîne (logo Conacce), à côté des titres de vidéos.
class ChannelDot extends StatelessWidget {
  const ChannelDot({super.key, this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * .1),
        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
        child: ClipOval(child: Image.asset('assets/images/conacce_chaplains.png', fit: BoxFit.contain)),
      );
}

/// « À voir aussi » sous la vidéo : d'autres vidéos de la même page.
class _Suggestions extends ConsumerWidget {
  const _Suggestions({required this.current});

  final Sermon current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(sermonsProvider((current.section, null))).valueOrNull ?? const <Sermon>[];
    final items = all.where((v) => v.id != current.id).take(6).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 26),
      Text('À voir aussi', style: AppTheme.title(size: 16, weight: FontWeight.w800)),
      const SizedBox(height: 6),
      for (final v in items) SermonTile(sermon: v),
    ]);
  }
}

/// Ligne de culte : vignette + titre + orateur / date.
class SermonTile extends StatelessWidget {
  const SermonTile({super.key, required this.sermon, this.offline});

  final Sermon sermon;
  final DownloadedTrack? offline;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => openSermon(context, sermon, offline: offline),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 150,
            height: 86,
            child: Stack(fit: StackFit.expand, children: [
              NetCover(url: sermon.coverUrl, radius: 12),
              if (sermon.durationLabel != null)
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(color: const Color(0x99000000), borderRadius: BorderRadius.circular(5)),
                    child: Text(sermon.durationLabel!, style: const TextStyle(fontSize: 11)),
                  ),
                ),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(sermon.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, height: 1.3)),
              const SizedBox(height: 4),
              Text(_sermonMeta(sermon), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.mist, fontSize: 12)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, children: [
                if (sermon.hasVideo) const _Tag('Vidéo', sun: true),
                if (sermon.hasAudio) const _Tag('Audio'),
                if (offline != null) const _Tag('Hors connexion'),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Carte verticale (accueil).
class SermonCard extends StatelessWidget {
  const SermonCard({super.key, required this.sermon});

  final Sermon sermon;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => openSermon(context, sermon),
      borderRadius: BorderRadius.circular(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          height: 118,
          width: double.infinity,
          child: Stack(fit: StackFit.expand, children: [
            NetCover(url: sermon.coverUrl, radius: 14),
            if (sermon.durationLabel != null)
              Positioned(
                right: 8,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0x99000000), borderRadius: BorderRadius.circular(5)),
                  child: Text(sermon.durationLabel!, style: const TextStyle(fontSize: 11)),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 8),
        Text(sermon.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        Text('${sermon.kindLabel}${sermon.preachedOn == null ? '' : ' · ${DateFormat('d MMM', 'fr_FR').format(sermon.preachedOn!)}'}',
            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.mist, fontSize: 11)),
      ]),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {this.sun = false});

  final String text;
  final bool sun;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: sun ? const Color(0x2EF9CA22) : const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(10)),
        child: Text(text, style: TextStyle(fontSize: 11, color: sun ? AppColors.sunYellow : Colors.white)),
      );
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, height: 1.6)),
      );
}

/// Lecture d'un culte (vidéo ou audio), téléchargement hors connexion, partage.
class SermonPlayerScreen extends ConsumerStatefulWidget {
  const SermonPlayerScreen({super.key, required this.sermon, this.offline});

  final Sermon sermon;
  final DownloadedTrack? offline;

  @override
  ConsumerState<SermonPlayerScreen> createState() => _SermonPlayerScreenState();
}

class _SermonPlayerScreenState extends ConsumerState<SermonPlayerScreen> {
  late bool _audioOnly = widget.offline != null ? !widget.offline!.isVideo : !widget.sermon.hasVideo;

  Sermon get s => widget.sermon;

  DownloadedTrack? _local({required bool video}) =>
      widget.offline?.isVideo == video ? widget.offline : ref.read(downloadsProvider).find(s.id, video: video);

  @override
  void initState() {
    super.initState();
    if (_audioOnly) WidgetsBinding.instance.addPostFrameCallback((_) => _playAudio());
    // Vidéo YouTube / Facebook : comptée comme une vue dès l'ouverture.
    if (!_audioOnly && widget.sermon.isEmbed) Analytics.sermonPlay(widget.sermon.id);
    // Vidéo ouverte : l'écran ne se met pas en veille.
    if (!_audioOnly) ScreenAwake.hold('video-${identityHashCode(this)}');
  }

  @override
  void dispose() {
    ScreenAwake.release('video-${identityHashCode(this)}');
    super.dispose();
  }

  Future<void> _playAudio() async {
    final local = _local(video: false);
    final url = local?.path ?? s.audioUrl ?? (s.hasVideo && !s.isEmbed ? s.videoUrl : null);
    if (url == null) return;
    Analytics.sermonPlay(s.id);
    await ref.read(audioPlayerServiceProvider).play(id: s.id, url: url, isFile: local != null, title: s.title, artist: s.speaker ?? 'Conacce Afrique', artworkUrl: s.coverUrl);
  }

  Future<void> _download({required bool video}) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(downloadsProvider.notifier).download(s, video: video);
      messenger.showSnackBar(SnackBar(content: Text('« ${s.title} » est disponible hors connexion.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final audio = ref.read(audioPlayerServiceProvider);
    final playing = ref.watch(audioPlayerStateProvider).valueOrNull?.playing ?? false;
    final isThis = audio.currentId == s.id;
    final downloads = ref.watch(downloadsProvider);
    final localVideo = _local(video: true);
    final videoSource = localVideo?.path ?? s.videoUrl;

    final player = !_audioOnly && s.isEmbed && localVideo == null
        ? EmbedVideo(embedUrl: s.embedUrl!, sourceUrl: s.videoUrl!, coverUrl: s.coverUrl)
        : !_audioOnly && videoSource != null
        ? HlsVideoPlayer(url: videoSource, isFile: localVideo != null, onStarted: () => Analytics.sermonPlay(s.id))
        : AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(fit: StackFit.expand, children: [
              NetCover(url: s.coverUrl, radius: 0),
              const ColoredBox(color: Color(0x99080F43)),
              Center(
                child: GestureDetector(
                  onTap: () => !isThis ? _playAudio() : (playing ? audio.pause() : audio.resume()),
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.sunGradient),
                    child: Icon(playing && isThis ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 38, color: AppColors.navy),
                  ),
                ),
              ),
            ]),
          );

    // Boutons d'action en carrés arrondis (icône au-dessus, mot dessous).
    Widget pill(IconData icon, String label, VoidCallback? onTap) => Material(
          color: const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: SizedBox(
              width: 92,
              height: 68,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 23, color: Colors.white),
                const SizedBox(height: 6),
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: AppColors.mist)),
              ]),
            ),
          ),
        );

    Widget downloadPill(bool video) {
      final done = downloads.find(s.id, video: video) != null;
      final progress = downloads.progress['${s.id}_${video ? 'v' : 'a'}'];
      if (done) return pill(Icons.download_done_rounded, 'Téléchargé', null);
      if (progress != null) return pill(Icons.downloading_rounded, '${(progress * 100).round()} %', null);
      return pill(Icons.download_rounded, video ? 'Télécharger' : 'Audio hors ligne', () => _download(video: video));
    }

    return Scaffold(
      appBar: AppBar(title: Text(s.section == 'cultes' ? s.kindLabel : Sermon.sectionTitle(s.section))),
      extendBodyBehindAppBar: false,
      body: WaveBackground(
        child: ListView(
          children: [
            MaxWidth(
              maxWidth: 1000,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                player,
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.title, style: AppTheme.title(size: 18, weight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text([_sermonMeta(s), if (s.viewCount > 0) '${s.viewCount} vues'].where((e) => e.isNotEmpty).join(' · '),
                        style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                    const SizedBox(height: 14),
                    Row(children: [
                      if (s.section != 'cultes') ...[const ChannelDot(size: 40), const SizedBox(width: 10)],
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(s.section == 'cultes' ? (s.speaker ?? 'Cultes et enseignements') : 'CONACCE', style: AppTheme.title(size: 14)),
                          Text(s.speaker ?? Sermon.sectionTitle(s.section), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 16),
                    Wrap(spacing: 10, runSpacing: 10, children: [
                      if (s.hasVideo && s.hasAudio)
                        pill(_audioOnly ? Icons.videocam_rounded : Icons.headphones_rounded, _audioOnly ? 'Vidéo' : 'Audio seul', () {
                          setState(() => _audioOnly = !_audioOnly);
                          if (_audioOnly) {
                            _playAudio();
                          } else if (isThis) {
                            audio.stop();
                          }
                        }),
                      pill(Icons.share_rounded, 'Partager', () => Share.share('« ${s.title} » — à revoir sur l’appli Conacce Afrique')),
                      if (DownloadsController.supported && s.isDownloadable && s.hasAudio) downloadPill(false),
                      if (DownloadsController.supported && s.isDownloadable && s.hasVideo && !s.isEmbed && !(s.videoUrl ?? '').contains('.m3u8')) downloadPill(true),
                    ]),
                    if (s.description != null && s.description!.trim().isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Text(s.description!, style: const TextStyle(color: AppColors.mist, height: 1.6)),
                    ],
                    _Suggestions(current: s),
                    const SizedBox(height: 28),
                    VideoComments(sermonId: s.id),
                  ]),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
