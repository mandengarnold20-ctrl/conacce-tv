import 'dart:async';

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

/// Menu de l'appli Conacce Afrique : Accueil, Le Général, TV, Radio, Vidéos, CCC, CIU, Kanodi, Contact.
/// (CCA, cultes, audio, musique et Œuvres d'Or s'ouvrent depuis l'Accueil ; le mur des commentaires depuis la TV.)
enum AppTab { home, general, tv, radio, videos, ccc, ciu, kanodi, contact }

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
  static const _pages = [HomeScreen(), BioScreen(), LiveScreen(), RadioScreen(), SermonsScreen.cultes(), OrgScreen.ccc(), OrgScreen.ciu(), OrgScreen.kanodi(), ContactScreen(asTab: true)];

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
      (const Icon(Icons.auto_awesome_rounded), 'Kanodi'),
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
          : _ScrollNavBar(items: items, selected: tab.index, onSelect: select),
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

  // Gris clair (le logo garde ses détails mais perd ses couleurs).
  static const _greyscale = ColorFilter.matrix([
    0.30, 0.59, 0.11, 0, 40,
    0.30, 0.59, 0.11, 0, 40,
    0.30, 0.59, 0.11, 0, 60,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      // Proportionnel à l'écran (jamais coupé), bien centré au milieu de l'écran.
      final size = [c.maxWidth * .9, c.maxHeight * .52, 640.0].reduce((a, b) => a < b ? a : b);
      return Align(
        alignment: Alignment.center,
        child: SizedBox(
          width: size,
          height: size,
          child: Opacity(
            opacity: .045,
            child: ColorFiltered(
              colorFilter: _greyscale,
              child: Image.asset('assets/images/conacce_chaplains.png', fit: BoxFit.contain, filterQuality: FilterQuality.medium),
            ),
          ),
        ),
      );
    });
  }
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
