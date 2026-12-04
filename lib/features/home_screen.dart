import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/brand.dart';
import '../core/widgets/responsive.dart';
import '../data/models.dart';
import '../data/providers.dart';
import '../data/tv_schedule.dart';
import 'org_screen.dart';
import 'sermons_screen.dart';
import 'shell.dart';
import 'works_screen.dart';
import 'worship_screen.dart';

/// Ouvre une rubrique en pleine page (avec la flèche Retour), au-dessus du menu.
void openSection(BuildContext context, String title, Widget child) {
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(title, style: AppTheme.title(size: 17)),
        backgroundColor: const Color(0xE6080F43),
        surfaceTintColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: WaveBackground(child: child),
    ),
  ));
}

/// Accueil de Conacce Afrique :
/// grand écran défilant (affiches de la régie, sinon vidéos à la une), ce qui passe sur Conacce TV,
/// la radio, les œuvres de la Conacce (CCC, CIU, Kanodi, CCA), puis cultes, musique, Œuvres d'Or et contact.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  void _go(WidgetRef ref, AppTab tab) => ref.read(currentTabProvider.notifier).state = tab;

  Future<void> _openBanner(BuildContext context, WidgetRef ref, HomeBanner b) async {
    switch (b.targetType) {
      case 'live':
        _go(ref, AppTab.tv);
      case 'radio':
        _go(ref, AppTab.radio);
      case 'ccc':
        _go(ref, AppTab.ccc);
      case 'ciu':
        _go(ref, AppTab.ciu);
      case 'kanodi':
        _go(ref, AppTab.kanodi);
      case 'sermon':
        final s = b.targetId == null ? null : await sermonById(b.targetId!);
        if (s != null && context.mounted) openSermon(context, s);
      case 'work':
        final w = b.targetId == null ? null : await workById(b.targetId!);
        if (w != null && context.mounted) openWork(context, w);
      case 'url':
        if (b.targetUrl != null) await launchUrl(Uri.parse(b.targetUrl!), mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final banners = ref.watch(bannersProvider).valueOrNull ?? const <HomeBanner>[];
    final featured = ref.watch(featuredVideosProvider);
    final sermons = ref.watch(sermonsProvider(('cultes', null))).valueOrNull ?? const <Sermon>[];
    final works = ref.watch(worksProvider).valueOrNull ?? const <Work>[];
    final width = MediaQuery.sizeOf(context).width;

    // Grand écran : les affiches de la régie d'abord, puis les vidéos « grand écran ».
    final slides = <_Slide>[
      for (final b in banners)
        _Slide(image: b.imageUrl, title: b.title, subtitle: b.subtitle, tag: b.ctaLabel, onTap: () => _openBanner(context, ref, b)),
      for (final s in featured.valueOrNull ?? const <Sermon>[])
        _Slide(image: s.coverUrl, title: s.title, subtitle: s.speaker, tag: 'Vidéo', play: true, onTap: () => openSermon(context, s)),
    ];

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(bannersProvider);
        ref.invalidate(sermonsProvider);
        ref.invalidate(featuredVideosProvider);
        ref.invalidate(worksProvider);
        for (final s in const ['ccc', 'ciu', 'kanodi']) {
          ref.invalidate(orgPageProvider(s));
        }
        await ref.read(featuredVideosProvider.future).catchError((_) => <Sermon>[]);
      },
      child: ListView(
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 12, bottom: 120),
        children: [
          MaxWidth(
            maxWidth: 1000,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // En-tête : logo Conacce Afrique, heure, contact
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(children: [
                  AfriqueLogo(width: width < 380 ? 150 : 172),
                  const Spacer(),
                  const _Clock(),
                  IconButton(
                    tooltip: 'Contact et messagerie',
                    onPressed: () => _go(ref, AppTab.contact),
                    icon: const Icon(Icons.mail_outline_rounded, color: Colors.white),
                  ),
                ]),
              ),
              const SizedBox(height: 18),

              if (slides.isNotEmpty)
                _HeroCarousel(slides: slides)
              else if (featured.isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: AspectRatio(aspectRatio: 16 / 9, child: Center(child: CircularProgressIndicator())),
                )
              else
                const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: _Placeholder('Les affiches et les vidéos à la une apparaîtront ici.')),

              // Ce qui passe sur Conacce TV, et la radio
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: width >= 760
                    ? IntrinsicHeight(
                        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Expanded(flex: 3, child: _NowOnTv(onTap: () => _go(ref, AppTab.tv))),
                          const SizedBox(width: 12),
                          Expanded(flex: 2, child: _RadioCard(onTap: () => _go(ref, AppTab.radio))),
                        ]),
                      )
                    : Column(children: [
                        _NowOnTv(onTap: () => _go(ref, AppTab.tv)),
                        const SizedBox(height: 12),
                        _RadioCard(onTap: () => _go(ref, AppTab.radio)),
                      ]),
              ),

              // Les œuvres de la Conacce
              const SectionTitle('Nos œuvres'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _OrgGrid(
                  columns: width >= 760 ? 4 : 2,
                  items: [
                    _OrgItem('ccc', 'CCC', Icons.groups_rounded, () => _go(ref, AppTab.ccc)),
                    _OrgItem('ciu', 'CIU', Icons.school_rounded, () => _go(ref, AppTab.ciu)),
                    _OrgItem('kanodi', 'Kanodi', Icons.auto_awesome_rounded, () => _go(ref, AppTab.kanodi)),
                    _OrgItem(null, 'CCA', Icons.public_rounded, () => openSection(context, 'Conacce Chaplains Afrique', const OrgScreen.cca()),
                        fullName: 'Conacce Chaplains Afrique', asset: 'assets/images/conacce_chaplains.png'),
                  ],
                ),
              ),

              // Cultes enregistrés
              if (sermons.isNotEmpty) ...[
                SectionTitle('Cultes et prédications', onSeeAll: () => openSection(context, 'Cultes', const SermonsScreen.cultes())),
                SizedBox(
                  height: 178,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: sermons.length.clamp(0, 12),
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, i) => SizedBox(width: 210, child: SermonCard(sermon: sermons[i])),
                  ),
                ),
              ],

              // Musique et audio
              const SectionTitle('Écouter'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(children: [
                  Expanded(
                    child: _Shortcut(
                      icon: Icons.music_note_rounded,
                      title: 'Louange et adoration',
                      subtitle: 'Chants à écouter',
                      colors: const [Color(0xFFF9CA22), Color(0xFFFA5304)],
                      onTap: () => openSection(context, 'Musique', const WorshipScreen()),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Shortcut(
                      icon: Icons.headphones_rounded,
                      title: 'Messages audio',
                      subtitle: 'Enseignements',
                      colors: const [Color(0xFF3B82F6), Color(0xFF0D2389)],
                      onTap: () => openSection(context, 'Audio', const WorshipScreen.audio()),
                    ),
                  ),
                ]),
              ),

              // Œuvres d'Or
              if (works.isNotEmpty) ...[
                SectionTitle('Œuvres d’Or', onSeeAll: () => openSection(context, 'Œuvres d’Or', const WorksScreen())),
                SizedBox(
                  height: 190,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: works.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, i) => SizedBox(width: 110, child: WorkCover(work: works[i])),
                  ),
                ),
              ],

              // Contact et messagerie
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                child: NavyCard(
                  onTap: () => _go(ref, AppTab.contact),
                  child: Row(children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(gradient: AppColors.sunGradient, borderRadius: BorderRadius.circular(13)),
                      child: const Icon(Icons.forum_rounded, color: AppColors.navy),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Écrivez-nous', style: AppTheme.title(size: 14)),
                        const SizedBox(height: 2),
                        const Text('Prière, témoignage, question : nous lisons chaque message.', style: TextStyle(color: AppColors.mist, fontSize: 12)),
                      ]),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
                  ]),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 26),
                child: Text('© Conacce Afrique · Tous droits réservés', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 11)),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

/// L'heure, discrète, en haut de l'accueil.
class _Clock extends StatefulWidget {
  const _Clock();

  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 20), (_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Text(DateFormat('HH:mm', 'fr_FR').format(DateTime.now()), style: AppTheme.title(size: 15, weight: FontWeight.w600, color: AppColors.mist));
}

class _Slide {
  const _Slide({required this.image, required this.title, required this.onTap, this.subtitle, this.tag, this.play = false});

  final String? image;
  final String title;
  final String? subtitle;
  final String? tag;
  final bool play;
  final VoidCallback onTap;
}

/// Grand écran de l'accueil : les images se fondent l'une dans l'autre toutes les 6 s,
/// avec un zoom lent ; on peut aussi glisser au doigt ou toucher les points.
class _HeroCarousel extends StatefulWidget {
  const _HeroCarousel({required this.slides});

  final List<_Slide> slides;

  @override
  State<_HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<_HeroCarousel> with SingleTickerProviderStateMixin {
  late final AnimationController _zoom = AnimationController(vsync: this, duration: const Duration(seconds: 7))..forward();
  Timer? _timer;
  int _i = 0;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  void _restart() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 6), (_) => _show(_i + 1));
  }

  void _show(int i) {
    final n = widget.slides.length;
    if (!mounted || n < 2) return;
    setState(() => _i = (i % n + n) % n);
    _zoom.forward(from: 0);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _zoom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.slides.length;
    final i = _i.clamp(0, n - 1);
    final s = widget.slides[i];
    final wide = MediaQuery.sizeOf(context).width >= 760;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: GestureDetector(
          onTap: s.onTap,
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v.abs() < 120) return;
            _show(_i + (v < 0 ? 1 : -1));
            _restart();
          },
          child: AspectRatio(
            aspectRatio: wide ? 21 / 8 : 16 / 10,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Stack(fit: StackFit.expand, children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 900),
                  child: AnimatedBuilder(
                    key: ValueKey(i),
                    animation: _zoom,
                    builder: (_, child) => Transform.scale(scale: 1 + .07 * Curves.easeOut.transform(_zoom.value), alignment: const Alignment(.2, 0), child: child),
                    child: NetCover(url: s.image, radius: 0),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00080F43), Color(0x00080F43), Color(0xEB080F43)],
                      stops: [0, .4, 1],
                    ),
                  ),
                ),
                if (s.play)
                  Center(
                    child: Container(
                      width: 54,
                      height: 54,
                      decoration: const BoxDecoration(gradient: AppColors.sunGradient, shape: BoxShape.circle),
                      child: const Icon(Icons.play_arrow_rounded, color: AppColors.navy, size: 32),
                    ),
                  ),
                Positioned(
                  left: 18,
                  right: 18,
                  bottom: 16,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 500),
                    child: Column(key: ValueKey(i), crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      if (s.tag != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(gradient: AppColors.sunGradient, borderRadius: BorderRadius.circular(6)),
                          child: Text(s.tag!, style: AppTheme.title(size: 10.5, weight: FontWeight.w700, color: AppColors.navy)),
                        ),
                      Text(s.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(size: wide ? 24 : 18, weight: FontWeight.w800)),
                      if (s.subtitle != null && s.subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(s.subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.mist, fontSize: 12.5)),
                      ],
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
      if (n > 1)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var k = 0; k < n; k++)
              GestureDetector(
                onTap: () {
                  _show(k);
                  _restart();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: k == i ? 20 : 7,
                  height: 7,
                  decoration: BoxDecoration(color: k == i ? AppColors.sunYellow : const Color(0x55FFFFFF), borderRadius: BorderRadius.circular(4)),
                ),
              ),
          ]),
        ),
    ]);
  }
}

/// « En ce moment sur Conacce TV » : le programme en cours, sa progression et le suivant.
class _NowOnTv extends ConsumerStatefulWidget {
  const _NowOnTv({required this.onTap});

  final VoidCallback onTap;

  @override
  ConsumerState<_NowOnTv> createState() => _NowOnTvState();
}

class _NowOnTvState extends ConsumerState<_NowOnTv> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 10), (_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(liveStreamProvider).valueOrNull;
    final progs = ref.watch(tvProgramsProvider).valueOrNull ?? const <TvProgram>[];
    final chan = ref.watch(tvChannelProvider).valueOrNull ?? const TvChannel();
    final special = ref.watch(tvSpecialDaysProvider).valueOrNull ?? const <TvSpecialDay>[];
    final offset = ref.watch(serverClockOffsetProvider).valueOrNull ?? Duration.zero;
    final now = DateTime.now().add(offset);
    final onAir = live?.canPlay ?? false;

    String title;
    String? next;
    double? progress;
    if (onAir) {
      title = live!.messageTitle ?? live.title;
    } else if (chan.isStopped || chan.isPaused) {
      title = 'Retrouvez vos programmes dans un instant';
    } else {
      final schedule = TvSchedule(progs, anchor: chan.anchor, specialDays: special, loopRepeat: chan.loopRepeat);
      final slot = schedule.at(now);
      if (slot == null) {
        title = 'Retrouvez vos programmes dans un instant';
      } else {
        title = slot.show.title;
        final total = slot.end.difference(slot.segStart).inSeconds;
        if (total > 0) progress = (now.difference(slot.segStart).inSeconds / total).clamp(0.0, 1.0);
        final up = schedule.nextShow(slot);
        if (up != null && up.show.title.isNotEmpty) {
          final mins = up.segStart.difference(now).inMinutes;
          next = '${up.show.title} · ${mins <= 0 ? 'dans un instant' : mins < 60 ? 'dans $mins min' : 'à ${DateFormat('HH:mm', 'fr_FR').format(up.segStart.toLocal())}'}';
        }
      }
    }

    return NavyCard(
      onTap: widget.onTap,
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          const LogoShine(width: 96, radius: 3),
          const Spacer(),
          if (onAir) const LiveBadge() else Text('En ce moment', style: AppTheme.title(size: 11.5, weight: FontWeight.w600, color: AppColors.muted)),
        ]),
        const SizedBox(height: 12),
        Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(size: 17, weight: FontWeight.w700)),
        if (progress != null) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(value: progress, minHeight: 4, backgroundColor: const Color(0x26FFFFFF), color: AppColors.sunYellow),
          ),
        ],
        if (next != null) ...[
          const SizedBox(height: 8),
          Text('À suivre : $next', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.mist, fontSize: 12)),
        ],
        const SizedBox(height: 12),
        Row(children: [
          const Icon(Icons.play_circle_fill_rounded, color: AppColors.sunYellow, size: 20),
          const SizedBox(width: 6),
          Text('Regarder la TV', style: AppTheme.title(size: 13, color: AppColors.sunYellow)),
        ]),
      ]),
    );
  }
}

class _RadioCard extends ConsumerWidget {
  const _RadioCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final radio = ref.watch(radioProvider).valueOrNull;
    final on = radio?.canPlay ?? false;
    return NavyCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(children: [
        Stack(clipBehavior: Clip.none, children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(gradient: AppColors.sunGradient, borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.radio_rounded, color: AppColors.navy, size: 26),
          ),
          if (on)
            Positioned(
              right: -3,
              top: -3,
              child: Container(
                width: 13,
                height: 13,
                decoration: BoxDecoration(color: AppColors.live, shape: BoxShape.circle, border: Border.all(color: AppColors.navyDeep, width: 2)),
              ),
            ),
        ]),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(radio?.name ?? 'Radio Dunamis FM', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(size: 15)),
            const SizedBox(height: 3),
            Text(on ? (radio?.currentShow ?? 'À l’antenne') : 'Hors antenne', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.mist, fontSize: 12)),
          ]),
        ),
        const Icon(Icons.headphones_rounded, color: AppColors.sunYellow),
      ]),
    );
  }
}

class _OrgItem {
  const _OrgItem(this.slug, this.name, this.icon, this.onTap, {this.fullName, this.asset});

  final String? slug;
  final String name;
  final IconData icon;
  final VoidCallback onTap;
  final String? fullName;
  final String? asset;
}

/// Les œuvres de la Conacce : une carte par entité, avec sa bannière et son logo de la régie.
class _OrgGrid extends ConsumerWidget {
  const _OrgGrid({required this.items, required this.columns});

  final List<_OrgItem> items;
  final int columns;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GridView.count(
      crossAxisCount: columns,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.25,
      children: [
        for (final it in items)
          Builder(builder: (context) {
            final page = it.slug == null ? null : ref.watch(orgPageProvider(it.slug!)).valueOrNull;
            final logo = page?.logoUrl;
            final sub = page?.fullName ?? it.fullName ?? page?.tagline;
            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: it.onTap,
                borderRadius: BorderRadius.circular(18),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Stack(fit: StackFit.expand, children: [
                    if (page?.bannerUrl != null)
                      NetCover(url: page!.bannerUrl, radius: 0)
                    else
                      const DecoratedBox(decoration: BoxDecoration(gradient: AppColors.cardGradient)),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x33080F43), Color(0xE6080F43)]),
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0x1AFFFFFF))),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(
                          width: 40,
                          height: 40,
                          padding: EdgeInsets.all(logo != null || it.asset != null ? 3 : 0),
                          decoration: BoxDecoration(
                            color: logo != null || it.asset != null ? Colors.white : null,
                            gradient: logo != null || it.asset != null ? null : AppColors.sunGradient,
                            shape: BoxShape.circle,
                          ),
                          child: logo != null
                              ? ClipOval(child: Image.network(logo, fit: BoxFit.contain, errorBuilder: (_, __, ___) => Icon(it.icon, color: AppColors.navy, size: 20)))
                              : it.asset != null
                                  ? ClipOval(child: Image.asset(it.asset!, fit: BoxFit.contain))
                                  : Icon(it.icon, color: AppColors.navy, size: 22),
                        ),
                        const Spacer(),
                        Text(page?.name ?? it.name, style: AppTheme.title(size: 17, weight: FontWeight.w800)),
                        if (sub != null)
                          Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.mist, fontSize: 11.5)),
                      ]),
                    ),
                  ]),
                ),
              ),
            );
          }),
      ],
    );
  }
}

/// Raccourci coloré (musique, audio).
class _Shortcut extends StatelessWidget {
  const _Shortcut({required this.icon, required this.title, required this.subtitle, required this.colors, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return NavyCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(size: 13, weight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 11)),
          ]),
        ),
      ]),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 10,
      child: Container(
        decoration: BoxDecoration(gradient: AppColors.cardGradient, borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0x14FFFFFF))),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.mist, fontSize: 13)),
      ),
    );
  }
}
