import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/analytics.dart';
import '../core/device.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/brand.dart';
import '../core/widgets/responsive.dart';
import '../data/models.dart';
import '../data/providers.dart';
import 'bio_screen.dart';
import 'home_screen.dart';
import 'contact_screen.dart';
import 'live_screen.dart';
import 'org_screen.dart';
import 'radio_screen.dart';
import 'sermons_screen.dart';
import 'works_screen.dart';

/// Menu de l'appli Conacce Afrique : Accueil, Le Général, TV, Radio, Vidéos, CCC, CIU, Contact.
/// (CCA, cultes, audio, musique et Œuvres d'Or s'ouvrent depuis l'Accueil ; le mur des commentaires depuis la TV.)
enum AppTab { home, general, tv, radio, videos, ccc, ciu, contact }

final currentTabProvider = StateProvider<AppTab>((ref) => AppTab.home);

/// Vidéo en grand (téléphone tourné sur la TV) : on cache les menus.
final immersiveProvider = StateProvider<bool>((ref) => false);

/// Téléviseur : demande de remettre la chaîne en plein écran (on choisit « TV » dans le menu).
final tvFullscreenProvider = StateProvider<int>((ref) => 0);

/// Écran de démarrage : le logo Conacce Afrique et sa lumière.
/// Toucher l'écran ouvre l'accueil.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  void _enter(BuildContext context) {
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 500),
      pageBuilder: (_, __, ___) => const AppShell(),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Semantics(
        button: true,
        label: 'Entrer dans l’appli',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _enter(context),
          child: WaveBackground(
            child: Stack(fit: StackFit.expand, children: [
              const IgnorePointer(child: ConacceWatermark()),
              SafeArea(
              child: SizedBox.expand(
                child: Column(
                  children: [
                    const Spacer(flex: 5),
                    const AfriqueLogo(width: 320),
                    const Spacer(flex: 4),
                    const _TapHint(),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _TapHint extends StatefulWidget {
  const _TapHint();

  @override
  State<_TapHint> createState() => _TapHintState();
}

class _TapHintState extends State<_TapHint> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: .45, end: 1.0).animate(_c),
        child: const Text('Touchez l’écran pour entrer', style: TextStyle(color: AppColors.mist, fontSize: 13)),
      );
}

/// Coquille : les onglets (la barre du bas défile au doigt quand ils sont nombreux). Téléphone : barre en bas. Tablette / ordinateur / TV : menu à gauche.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  static const _pages = [HomeScreen(), BioScreen(), LiveScreen(), RadioScreen(), SermonsScreen.cultes(), OrgScreen.ccc(), OrgScreen.ciu(), ContactScreen(asTab: true)];

  Timer? _lockCheck;

  // Pages côte à côte : on passe d'un onglet à l'autre en glissant le doigt.
  late final PageController _pager = PageController(initialPage: ref.read(currentTabProvider).index);
  bool _fromSwipe = false;

  @override
  void initState() {
    super.initState();
    Analytics.visit();
    // Verrouillage décidé dans la régie : vérifié chaque minute.
    _lockCheck = Timer.periodic(const Duration(minutes: 1), (_) => ref.invalidate(settingsProvider));
  }

  @override
  void dispose() {
    _lockCheck?.cancel();
    _pager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(settingsProvider).valueOrNull?.lock;
    final offset = ref.watch(serverClockOffsetProvider).valueOrNull ?? Duration.zero;
    if (lock != null && lock.activeAt(DateTime.now().add(offset))) return _LockScreen(lock: lock);
    final tab = ref.watch(currentTabProvider);
    // Onglet choisi dans la barre : la page suit (en glissant si elle est voisine).
    ref.listen<AppTab>(currentTabProvider, (_, next) {
      if (_fromSwipe || !_pager.hasClients) return;
      final cur = _pager.page?.round() ?? next.index;
      if (cur == next.index) return;
      if ((cur - next.index).abs() == 1) {
        _pager.animateToPage(next.index, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
      } else {
        _pager.jumpToPage(next.index);
      }
    });
    final isLive = ref.watch(liveStreamProvider).valueOrNull?.canPlay ?? false;
    void select(int i) {
      ref.read(currentTabProvider.notifier).state = AppTab.values[i];
      // Téléviseur : choisir « TV » remet la chaîne en plein écran.
      if (isTvDevice && AppTab.values[i] == AppTab.tv) ref.read(tvFullscreenProvider.notifier).state++;
    }

    Widget badge(IconData icon) => Badge(isLabelVisible: isLive, backgroundColor: AppColors.live, smallSize: 8, child: Icon(icon));

    // Icônes pleines aux coins arrondis, toutes de la même famille.
    final items = <(Widget, String)>[
      (const Icon(Icons.home_rounded), 'Accueil'),
      (const Icon(Icons.military_tech_rounded), 'Général'),
      (badge(Icons.live_tv_rounded), 'TV'),
      (const Icon(Icons.radio_rounded), 'Radio'),
      (const Icon(Icons.smart_display_rounded), 'Vidéos'),
      (const Icon(Icons.groups_rounded), 'CCC'),
      (const Icon(Icons.school_rounded), 'CIU'),
      (const Icon(Icons.mail_rounded), 'Contact'),
    ];
    // Filigrane du logo CONACCE Chaplains : seulement sur les pages qui parlent de la Conacce.
    final showMark = switch (tab) {
      AppTab.home || AppTab.general || AppTab.tv || AppTab.contact => true,
      _ => false,
    };
    final body = WaveBackground(
      child: Stack(fit: StackFit.expand, children: [
        IgnorePointer(
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 500),
            opacity: showMark ? 1 : 0,
            child: const ConacceWatermark(),
          ),
        ),
        if (isTvDevice)
          IndexedStack(index: tab.index, children: _pages)
        else
          PageView(
            controller: _pager,
            // Pas de glissement pendant une vidéo en plein écran.
            physics: ref.watch(immersiveProvider) ? const NeverScrollableScrollPhysics() : const PageScrollPhysics(),
            onPageChanged: (i) {
              if (AppTab.values[i] == ref.read(currentTabProvider)) return;
              _fromSwipe = true;
              ref.read(currentTabProvider.notifier).state = AppTab.values[i];
              _fromSwipe = false;
            },
            children: [for (final p in _pages) _KeepAlive(child: p)],
          ),
      ]),
    );
    final immersive = ref.watch(immersiveProvider);
    final wide = Breakpoints.isWide(context);

    // La zone des pages garde toujours la même place dans l'arbre (clé) :
    // tourner le téléphone ne recrée pas la vidéo en cours.
    final scaffold = Scaffold(
      extendBody: true,
      body: Row(children: [
        if (wide && !immersive)
          Container(
            key: const ValueKey('rail'),
            decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.navy, AppColors.navyDeep])),
            child: NavigationRail(
              backgroundColor: Colors.transparent,
              selectedIndex: tab.index,
              onDestinationSelected: select,
              labelType: NavigationRailLabelType.all,
              indicatorColor: AppColors.sunYellow,
              leading: const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: AfriqueLogo(width: 130)),
              selectedIconTheme: const IconThemeData(color: AppColors.navy),
              unselectedIconTheme: const IconThemeData(color: AppColors.muted),
              selectedLabelTextStyle: const TextStyle(color: AppColors.sunYellow, fontWeight: FontWeight.w700, fontSize: 12),
              unselectedLabelTextStyle: const TextStyle(color: AppColors.muted, fontSize: 12),
              destinations: [for (final (icon, label) in items) NavigationRailDestination(icon: icon, label: Text(label))],
            ),
          ),
        Expanded(key: const ValueKey('pages'), child: body),
      ]),
      bottomNavigationBar: wide || immersive
          ? null
          : _FloatingNavBar(tab: tab, isLive: isLive, onSelect: (t) => select(t.index)),
    );
    if (!isTvDevice) return scaffold;
    // Téléviseur : Retour depuis le menu = retour à la chaîne ; sur la chaîne, deux fois Retour = quitter.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || ref.read(immersiveProvider)) return; // la chaîne en plein écran gère elle-même Retour
        if (tab != AppTab.tv) {
          select(AppTab.tv.index);
          return;
        }
        final t = DateTime.now();
        if (_lastBack != null && t.difference(_lastBack!) < const Duration(seconds: 3)) {
          SystemNavigator.pop();
          return;
        }
        _lastBack = t;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          duration: Duration(seconds: 3),
          content: Text('Appuyez encore sur Retour pour quitter Conacce Afrique'),
        ));
      },
      child: scaffold,
    );
  }

  DateTime? _lastBack;
}

/// Barre du bas flottante et arrondie, sur fond bleu nuit : Accueil · Vidéos · TV (gros bouton au centre) · Radio · Plus.
/// « Plus » ouvre le reste : Le Général, CCC, CIU, Œuvres d'Or, Contact.
class _FloatingNavBar extends StatelessWidget {
  const _FloatingNavBar({required this.tab, required this.isLive, required this.onSelect});

  final AppTab tab;
  final bool isLive;
  final ValueChanged<AppTab> onSelect;

  static const _more = [AppTab.general, AppTab.ccc, AppTab.ciu, AppTab.contact];
  static const _off = Color(0xFF8A93C4);

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    Widget item(IconData off, IconData on, String label, bool selected, VoidCallback tap) => Expanded(
          child: Semantics(
            button: true,
            selected: selected,
            label: label,
            child: InkResponse(
              onTap: tap,
              radius: 34,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(selected ? on : off, size: 24, color: selected ? Colors.white : _off),
                const SizedBox(height: 4),
                Text(label, style: TextStyle(fontSize: 11, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: selected ? Colors.white : _off)),
                const SizedBox(height: 4),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: selected ? 18 : 0,
                  height: 3,
                  decoration: BoxDecoration(gradient: AppColors.sunGradient, borderRadius: BorderRadius.circular(2)),
                ),
              ]),
            ),
          ),
        );
    final onTv = tab == AppTab.tv;
    return Padding(
      padding: EdgeInsets.fromLTRB(14, 0, 14, bottom > 0 ? bottom : 12),
      child: SizedBox(
        height: 78,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                height: 70,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xE60D1652), Color(0xF5050A2C)]),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: const Color(0x1FFFFFFF)),
                ),
                child: Row(children: [
                  item(Icons.home_outlined, Icons.home_rounded, 'Accueil', tab == AppTab.home, () => onSelect(AppTab.home)),
                  item(Icons.smart_display_outlined, Icons.smart_display_rounded, 'Vidéos', tab == AppTab.videos, () => onSelect(AppTab.videos)),
                  const Expanded(child: SizedBox()),
                  item(Icons.radio_outlined, Icons.radio_rounded, 'Radio', tab == AppTab.radio, () => onSelect(AppTab.radio)),
                  item(Icons.grid_view_outlined, Icons.grid_view_rounded, 'Plus', _more.contains(tab), () => _openMore(context)),
                ]),
              ),
            ),
          ),
          // TV : gros bouton rond au centre, posé un peu au-dessus de la barre.
          Positioned(
            top: -14,
            child: Semantics(
              button: true,
              selected: onTv,
              label: 'TV en direct',
              child: GestureDetector(
                onTap: () => onSelect(AppTab.tv),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppColors.sunGradient,
                      border: Border.all(color: const Color(0xFF060B30), width: 4),
                      boxShadow: [BoxShadow(color: onTv ? const Color(0x99FC6306) : const Color(0x4DFC6306), blurRadius: onTv ? 24 : 14, offset: const Offset(0, 4))],
                    ),
                    child: Stack(alignment: Alignment.center, children: [
                      const Icon(Icons.live_tv_rounded, color: AppColors.navy, size: 28),
                      if (isLive)
                        Positioned(
                          top: 9,
                          right: 9,
                          child: Container(
                            width: 11,
                            height: 11,
                            decoration: BoxDecoration(color: AppColors.live, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.5)),
                          ),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 3),
                  Text('TV', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: onTv ? Colors.white : _off)),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  void _openMore(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        Widget tile(IconData icon, String label, String sub, bool selected, VoidCallback tap) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  Navigator.pop(ctx);
                  tap();
                },
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: selected ? const Color(0x22F9CA22) : const Color(0x12FFFFFF),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: selected ? const Color(0x66F9CA22) : const Color(0x14FFFFFF)),
                  ),
                  child: Row(children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(gradient: AppColors.sunGradient, borderRadius: BorderRadius.circular(13)),
                      child: Icon(icon, color: AppColors.navy, size: 23),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Colors.white)),
                        const SizedBox(height: 2),
                        Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                      ]),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: _off),
                  ]),
                ),
              ),
            );
        return SafeArea(
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            decoration: BoxDecoration(
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0D1652), Color(0xFF050A2C)]),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: const Color(0x1FFFFFFF)),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(
                child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 14), decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(2))),
              ),
              tile(Icons.military_tech_rounded, 'Le Général', 'Biographie et photos du Général', tab == AppTab.general, () => onSelect(AppTab.general)),
              tile(Icons.groups_rounded, 'CCC', 'Vidéos, photos et rendez-vous', tab == AppTab.ccc, () => onSelect(AppTab.ccc)),
              tile(Icons.school_rounded, 'CIU', 'Vidéos, photos et rendez-vous', tab == AppTab.ciu, () => onSelect(AppTab.ciu)),
              tile(Icons.menu_book_rounded, 'Œuvres d’Or', 'Les ouvrages à lire dans l’appli', false, () => openSection(context, 'Œuvres d’Or', const WorksScreen())),
              tile(Icons.mail_rounded, 'Contact et prière', 'Écrire à l’équipe, confier un sujet de prière', tab == AppTab.contact, () => onSelect(AppTab.contact)),
            ]),
          ),
        );
      },
    );
  }
}

/// Barre du bas qui défile au doigt : on peut ajouter autant d'onglets que l'on veut.
class _ScrollNavBar extends StatefulWidget {
  const _ScrollNavBar({required this.items, required this.selected, required this.onSelect});

  final List<(Widget, String)> items;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  State<_ScrollNavBar> createState() => _ScrollNavBarState();
}

class _ScrollNavBarState extends State<_ScrollNavBar> {
  final _keys = <int, GlobalKey>{};

  GlobalKey _key(int i) => _keys.putIfAbsent(i, GlobalKey.new);

  @override
  void didUpdateWidget(_ScrollNavBar old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) {
      // L'onglet choisi vient se placer bien en vue.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _key(widget.selected).currentContext;
        if (ctx != null) Scrollable.ensureVisible(ctx, alignment: .5, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    // Barre blanche posée en bas de l'écran (coins du haut arrondis, sans ombre) :
    // l'onglet choisi s'allume dans une pastille jaune. Tous les onglets tiennent sur un téléphone ;
    // sur un très petit écran, on glisse au doigt pour voir les derniers.
    final n = widget.items.length;
    final inner = width - 12;
    final itemWidth = inner / n >= 42 ? inner / n : inner / 6.5;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            physics: inner / n >= 42 ? const NeverScrollableScrollPhysics() : const BouncingScrollPhysics(),
            itemCount: n,
            itemBuilder: (context, i) {
              final (icon, label) = widget.items[i];
              final selected = i == widget.selected;
              return SizedBox(
                key: _key(i),
                width: itemWidth,
                child: Semantics(
                  button: true,
                  selected: selected,
                  label: label,
                  child: InkResponse(
                    onTap: () => widget.onSelect(i),
                    radius: 30,
                    highlightColor: Colors.transparent,
                    splashColor: const Color(0x220B1463),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOutCubic,
                        width: selected ? 46 : 34,
                        height: 30,
                        decoration: BoxDecoration(
                          color: selected ? AppColors.sunYellow : Colors.transparent,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        alignment: Alignment.center,
                        child: IconTheme(
                          data: IconThemeData(size: 22, color: selected ? AppColors.navy : const Color(0xFF8D94C4)),
                          child: icon,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.fade,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: selected ? AppColors.navy : const Color(0xFF7A82B6),
                            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                          )),
                    ]),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Logo CONACCE Chaplains en filigrane, très discret, comme sur un papier à en-tête :
/// grand et centré, sans changer le fond.
class ConacceWatermark extends StatelessWidget {
  const ConacceWatermark({super.key});


  // Filigrane retiré à la demande : le fond reste propre.
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}


/// Écran affiché quand la régie a verrouillé l'appli.
class _LockScreen extends StatelessWidget {
  const _LockScreen({required this.lock});

  final AppLock lock;

  @override
  Widget build(BuildContext context) {
    final until = lock.until;
    return Scaffold(
      body: WaveBackground(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const AfriqueLogo(width: 220),
                const SizedBox(height: 30),
                const Icon(Icons.lock_clock_rounded, size: 42, color: AppColors.sunYellow),
                const SizedBox(height: 14),
                Text('Momentanément indisponible', textAlign: TextAlign.center, style: AppTheme.title(size: 22, weight: FontWeight.w800)),
                if (lock.message != null && lock.message!.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(lock.message!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.mist, fontSize: 15, height: 1.5)),
                ],
                if (until != null) ...[
                  const SizedBox(height: 16),
                  Text('Retour prévu le ${DateFormat("d MMMM 'à' HH:mm", 'fr_FR').format(until.toLocal())}',
                      textAlign: TextAlign.center, style: const TextStyle(color: AppColors.sunYellow, fontWeight: FontWeight.w600)),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}


/// Garde chaque onglet en mémoire quand on glisse vers un autre (comme avant).
class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
