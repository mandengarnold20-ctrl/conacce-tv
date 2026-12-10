import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'banner_carousel.dart';
import 'bio_screen.dart';
import 'events.dart';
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
      case 'videos':
        _go(ref, AppTab.videos);
      case 'contact':
        _go(ref, AppTab.contact);
      case 'bio':
        _go(ref, AppTab.general);
      case 'agenda':
        openSection(context, 'Agenda et annonces', const EventsScreen());
      case 'music':
        openSection(context, 'Musique', const WorshipScreen());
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
    final banners = ref.watch(homeBannersProvider).valueOrNull ?? const <HomeBanner>[];
    final featured = ref.watch(featuredVideosProvider);
    final works = ref.watch(worksProvider).valueOrNull ?? const <Work>[];
    final width = MediaQuery.sizeOf(context).width;

    // Bannière défilante : les affiches de la régie (l'image porte son texte, comme sur me tv).
    // Sans affiche, les vidéos « À la une » prennent la place.
    final slides = banners.isNotEmpty
        ? <BannerSlide>[
            for (final b in banners)
              BannerSlide(
                image: b.imageUrl,
                wide: b.wideUrl,
                side: b.side,
                tint: BannerSlide.parseTint(b.tint),
                title: b.title,
                subtitle: b.subtitle,
                cta: b.ctaLabel,
                onTap: () => _openBanner(context, ref, b),
              ),
          ]
        : <BannerSlide>[
            for (final s in featured.valueOrNull ?? const <Sermon>[])
              BannerSlide(image: s.coverUrl, title: s.title, subtitle: s.speaker, play: true, onTap: () => openSermon(context, s)),
          ];
    // « À la une » : les vidéos choisies dans la régie (sinon les plus récentes) ; « Temps forts » : la catégorie du même nom.
    final une = (featured.valueOrNull ?? const <Sermon>[]).where((v) => v.category != SermonCategory.tempsForts).toList();
    final forts = ref.watch(sermonsProvider(('cultes', SermonCategory.tempsForts))).valueOrNull ?? const <Sermon>[];
    void seeVideos(SermonCategory? c) {
      ref.read(sermonCategoryProvider.notifier).state = c;
      _go(ref, AppTab.videos);
    }

    final settings = ref.watch(settingsProvider).valueOrNull ?? const AppSettings();
    final parts = settings.homeParts;
    final events = parts.any((p) => p.key == 'agenda') ? ref.watch(eventsProvider(null)).valueOrNull ?? const <AppEvent>[] : const <AppEvent>[];

    Widget part(HomePart p, HomePart? next) {
      switch (p.key) {
        case 'bio':
          // Le Général d'Afrique : juste sous la bannière, la porte vers sa biographie.
          return BioHomeCard(bio: settings.bio, title: p.titleOr(settings.bio.kicker), onTap: () => _go(ref, AppTab.general));
        case 'une':
          if (une.isEmpty) return const SizedBox.shrink();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SectionTitle(p.titleOr('À la une'), onSeeAll: () => seeVideos(null)),
            _VideoRow(items: une),
          ]);
        case 'forts':
          if (forts.isEmpty) return const SizedBox.shrink();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SectionTitle(p.titleOr('Temps forts'), onSeeAll: () => seeVideos(SermonCategory.tempsForts)),
            _VideoRow(items: forts),
          ]);
        case 'tv':
          final tv = _NowOnTv(onTap: () => _go(ref, AppTab.tv));
          final withRadio = next?.key == 'radio' && width >= 760;
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: withRadio
                ? IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(flex: 3, child: tv),
                      const SizedBox(width: 12),
                      Expanded(flex: 2, child: _RadioCard(onTap: () => _go(ref, AppTab.radio))),
                    ]),
                  )
                : tv,
          );
        case 'radio':
          return Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: _RadioCard(onTap: () => _go(ref, AppTab.radio)));
        case 'agenda':
          if (events.isEmpty) return const SizedBox.shrink();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SectionTitle(p.titleOr('Agenda et annonces'),
                onSeeAll: events.length > 3 ? () => openSection(context, p.titleOr('Agenda et annonces'), const EventsScreen()) : null),
            EventRow(items: events),
          ]);
        case 'rdv':
          if (settings.services.isEmpty) return const SizedBox.shrink();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SectionTitle(p.titleOr('Nos rendez-vous')),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: _Services(items: settings.services)),
          ]);
        case 'oeuvres':
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SectionTitle(p.titleOr('Nos œuvres')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _OrgGrid(
                columns: width >= 760 ? 4 : 2,
                items: [
                  _OrgItem('ccc', 'CCC', Icons.groups_rounded, () => _go(ref, AppTab.ccc)),
                  _OrgItem('ciu', 'CIU', Icons.school_rounded, () => _go(ref, AppTab.ciu)),
                  _OrgItem('kanodi', 'Kanodi', Icons.volunteer_activism_rounded, () => _go(ref, AppTab.kanodi)),
                  _OrgItem(null, 'CCA', Icons.public_rounded, () => openSection(context, 'Conacce Chaplains Afrique', const OrgScreen.cca()),
                      fullName: 'Conacce Chaplains Afrique', asset: 'assets/images/conacce_chaplains.png'),
                ],
              ),
            ),
          ]);
        case 'ecouter':
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SectionTitle(p.titleOr('Écouter')),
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
          ]);
        case 'works':
          if (works.isEmpty) return const SizedBox.shrink();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SectionTitle(p.titleOr('Œuvres d’Or'), onSeeAll: () => openSection(context, 'Œuvres d’Or', const WorksScreen())),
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
          ]);
        case 'contact':
          return Padding(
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
                    Text(p.titleOr(settings.text('contact_title', 'Écrivez-nous')), style: AppTheme.title(size: 14)),
                    const SizedBox(height: 2),
                    Text(settings.text('contact_text', 'Prière, témoignage, question : nous lisons chaque message.'),
                        style: const TextStyle(color: AppColors.mist, fontSize: 12)),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
              ]),
            ),
          );
      }
      return const SizedBox.shrink();
    }

    Widget hero() => slides.isNotEmpty
        ? BannerCarousel(slides: slides, fx: settings.bannerFx)
        : featured.isLoading
            ? const AspectRatio(aspectRatio: 16 / 9, child: Center(child: CircularProgressIndicator()))
            : const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: _Placeholder('Les bannières de l’accueil apparaîtront ici.'));
    final heroFirst = parts.isNotEmpty && parts.first.key == 'banner';
    final header = _WhiteTop(
      child: MaxWidth(
        maxWidth: 1000,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            LogoShine(asset: 'assets/images/conacce_afrique.png', width: width < 380 ? 158 : 184),
            const Spacer(),
            const Padding(padding: EdgeInsets.only(top: 6), child: _Clock(dark: true)),
            IconButton(
              tooltip: 'Contact et messagerie',
              onPressed: () => _go(ref, AppTab.contact),
              icon: const Icon(Icons.mail_rounded, color: AppColors.navy),
            ),
          ]),
        ),
      ),
    );

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(bannersProvider);
        ref.invalidate(settingsProvider);
        ref.invalidate(eventsProvider);
        ref.invalidate(sermonsProvider(('cultes', SermonCategory.tempsForts)));
        ref.invalidate(sermonsProvider);
        ref.invalidate(featuredVideosProvider);
        ref.invalidate(worksProvider);
        for (final s in const ['ccc', 'ciu', 'kanodi']) {
          ref.invalidate(orgPageProvider(s));
        }
        await ref.read(featuredVideosProvider.future).catchError((_) => <Sermon>[]);
      },
      child: ListView(
        padding: const EdgeInsets.only(bottom: 120),
        children: [
          // En-tête blanc à la courbe (comme une couverture de magazine) ; la bannière glisse dessous.
          header,
          if (heroFirst) hero(),

          // Les parties de l'accueil, dans l'ordre choisi dans la régie (« Organisation de l'accueil »).
          for (var k = heroFirst ? 1 : 0; k < parts.length; k++)
            if (!(parts[k].key == 'radio' && k > 0 && parts[k - 1].key == 'tv' && width >= 760))
              parts[k].key == 'banner' ? hero() : MaxWidth(maxWidth: 1000, child: part(parts[k], k + 1 < parts.length ? parts[k + 1] : null)),

          MaxWidth(
            maxWidth: 1000,
            child: Padding(
              padding: const EdgeInsets.only(top: 26),
              child: Text(settings.text('footer', '© Conacce Afrique · Tous droits réservés'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 11)),
            ),
          ),
        ],
      ),
    );
  }
}

/// L'heure, discrète, en haut de l'accueil.
class _Clock extends StatefulWidget {
  const _Clock({this.dark = false});

  final bool dark;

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
  Widget build(BuildContext context) => Text(DateFormat('HH:mm', 'fr_FR').format(DateTime.now()),
      style: AppTheme.title(size: 15, weight: FontWeight.w700, color: widget.dark ? AppColors.navy : AppColors.mist));
}

/// En-tête blanc de l'accueil (bord bas droit). Il passe sous la barre d'état.
class _WhiteTop extends StatelessWidget {
  const _WhiteTop({required this.child});

  final Widget child;

  /// Hauteur totale de l'en-tête (barre d'état comprise).
  static double heightOf(BuildContext context) => MediaQuery.paddingOf(context).top + 86;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      // Bande blanche droite, posée au-dessus de la bannière sans la couvrir.
      child: Container(
        height: heightOf(context),
        color: Colors.white,
        padding: EdgeInsets.only(top: top + 12),
        alignment: Alignment.topCenter,
        child: child,
      ),
    );
  }
}


/// Ligne de grandes vignettes (comme « À la une » sur me tv) : image 16:9, bouton lecture, titre en capitales.
/// Rangée de vidéos qui défile toute seule (une vidéo toutes les 4 s) ;
/// dès qu'on la touche, elle s'arrête un moment pour laisser la main.
class _VideoRow extends StatefulWidget {
  const _VideoRow({required this.items});

  final List<Sermon> items;

  @override
  State<_VideoRow> createState() => _VideoRowState();
}

class _VideoRowState extends State<_VideoRow> {
  final _ctrl = ScrollController();
  Timer? _t;
  DateTime _pausedUntil = DateTime.fromMillisecondsSinceEpoch(0);
  double _step = 0;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 4), (_) => _next());
  }

  void _next() {
    if (!mounted || !_ctrl.hasClients || _step <= 0) return;
    if (DateTime.now().isBefore(_pausedUntil)) return;
    final max = _ctrl.position.maxScrollExtent;
    if (max <= 0) return;
    final cur = _ctrl.offset;
    // Arrivé au bout : retour au début.
    final target = cur >= max - 4 ? 0.0 : ((cur / _step).round() + 1) * _step;
    _ctrl.animateTo(target.clamp(0.0, max), duration: Duration(milliseconds: target == 0 ? 900 : 650), curve: Curves.easeInOutCubic);
  }

  void _hold() => _pausedUntil = DateTime.now().add(const Duration(seconds: 8));

  @override
  void dispose() {
    _t?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final w = (MediaQuery.sizeOf(context).width * .72).clamp(240.0, 340.0);
    _step = w + 14;
    return Listener(
      onPointerDown: (_) => _hold(),
      child: SizedBox(
        height: w * 9 / 16 + 58,
        child: ListView.separated(
          controller: _ctrl,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: items.length.clamp(0, 12),
          separatorBuilder: (_, __) => const SizedBox(width: 14),
          itemBuilder: (context, i) {
            final v = items[i];
            final sub = [v.speaker, v.kindLabel].whereType<String>().where((t) => t.isNotEmpty).join(' · ');
            return SizedBox(
              width: w,
              child: InkWell(
                onTap: () => openSermon(context, v),
                borderRadius: BorderRadius.circular(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Stack(fit: StackFit.expand, children: [
                      NetCover(url: v.coverUrl, radius: 14),
                      const Positioned(
                        left: 10,
                        bottom: 10,
                        child: CircleAvatar(radius: 19, backgroundColor: AppColors.live, child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 24)),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  Text(v.title.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(size: 14, weight: FontWeight.w800)),
                  if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.mist, fontSize: 12)),
                ]),
              ),
            );
          },
        ),
      ),
    );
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

/// « Nos rendez-vous » : les horaires des cultes réglés dans la régie. Celui du jour est mis en avant.
class _Services extends StatelessWidget {
  const _Services({required this.items});

  final List<ServiceTime> items;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now().weekday;
    return NavyCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Column(children: [
        for (var i = 0; i < items.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(border: i == 0 ? null : const Border(top: BorderSide(color: Color(0x14FFFFFF)))),
            child: Row(children: [
              SizedBox(
                width: 92,
                child: Text(items[i].day == today ? 'Aujourd’hui' : items[i].dayLabel,
                    style: TextStyle(color: items[i].day == today ? AppColors.sunYellow : AppColors.mist, fontWeight: FontWeight.w700, fontSize: 13)),
              ),
              Text(items[i].timeLabel, style: AppTheme.title(size: 14, weight: FontWeight.w800)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(items[i].label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                  if (items[i].place != null && items[i].place!.trim().isNotEmpty)
                    Text(items[i].place!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
                ]),
              ),
            ]),
          ),
      ]),
    );
  }
}
