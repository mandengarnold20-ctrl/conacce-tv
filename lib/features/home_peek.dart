import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/brand.dart';
import '../data/models.dart';
import 'banner_carousel.dart';
import 'sermons_screen.dart';

/// Bannière de l'accueil sur téléphone : la carte du milieu en grand,
/// les voisines qui dépassent sur les côtés, des points dessous (comme les applis de films).
class PeekCarousel extends StatefulWidget {
  const PeekCarousel({super.key, required this.slides, this.interval = 6});

  final List<BannerSlide> slides;
  final int interval;

  @override
  State<PeekCarousel> createState() => _PeekCarouselState();
}

class _PeekCarouselState extends State<PeekCarousel> {
  late final PageController _ctrl = PageController(viewportFraction: .84, keepPage: false, initialPage: widget.slides.length > 1 ? widget.slides.length * 500 : 0);
  Timer? _t;
  double _page = 0;
  DateTime _hold = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _page = _ctrl.initialPage.toDouble();
    _ctrl.addListener(() {
      if (mounted && _ctrl.hasClients) setState(() => _page = _ctrl.page ?? _page);
    });
    _t = Timer.periodic(Duration(seconds: widget.interval.clamp(3, 20)), (_) {
      if (!mounted || widget.slides.length < 2 || !_ctrl.hasClients) return;
      if (DateTime.now().isBefore(_hold)) return;
      _ctrl.nextPage(duration: const Duration(milliseconds: 650), curve: Curves.easeInOutCubic);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.slides.length;
    if (n == 0) return const SizedBox.shrink();
    final w = MediaQuery.sizeOf(context).width;
    final h = w * .84 * 9 / 16;
    final cur = _page.round() % n;
    return Column(children: [
      SizedBox(
        height: h,
        child: Listener(
          onPointerDown: (_) => _hold = DateTime.now().add(const Duration(seconds: 8)),
          child: PageView.builder(
            controller: _ctrl,
            itemCount: n > 1 ? null : 1,
            itemBuilder: (context, i) {
              final s = widget.slides[i % n];
              final d = (_page - i).abs().clamp(0.0, 1.0);
              return Transform.scale(
                scale: 1 - d * .1,
                child: Opacity(
                  opacity: 1 - d * .35,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: GestureDetector(
                      onTap: s.onTap,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0x335C8DFF)),
                          boxShadow: [BoxShadow(color: Color.fromRGBO(1, 80, 220, .45 * (1 - d)), blurRadius: 24, offset: const Offset(0, 8))],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Stack(fit: StackFit.expand, children: [
                            NetCover(url: s.image ?? s.wide, radius: 0),
                            if (s.play) ...[
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [Color(0x00000000), Color(0xCC000814)],
                                    stops: [.45, 1],
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 14,
                                right: 14,
                                bottom: 12,
                                child: Text(s.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(size: 16)),
                              ),
                            ],
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
      if (n > 1) ...[
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var k = 0; k < n; k++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: k == cur ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(color: k == cur ? Colors.white : const Color(0x59FFFFFF), borderRadius: BorderRadius.circular(3)),
            ),
        ]),
      ],
    ]);
  }
}

/// Un onglet sous la bannière ; le premier est l'onglet actif.
class HomeTab {
  const HomeTab(this.label, [this.onTap]);

  final String label;
  final VoidCallback? onTap;
}

/// Onglets « Tout · TV en direct · Radio · Vidéos · Musique », petit trait orange sous l'actif.
class HomeTabs extends StatelessWidget {
  const HomeTabs({super.key, required this.items});

  final List<HomeTab> items;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 24),
        itemBuilder: (context, i) {
          final on = i == 0;
          return InkWell(
            onTap: items[i].onTap,
            borderRadius: BorderRadius.circular(8),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(
                items[i].label,
                style: TextStyle(color: on ? Colors.white : const Color(0x99FFFFFF), fontWeight: on ? FontWeight.w700 : FontWeight.w500, fontSize: 14),
              ),
              const SizedBox(height: 6),
              Container(
                width: 18,
                height: 3,
                decoration: BoxDecoration(color: on ? AppColors.sunOrange : Colors.transparent, borderRadius: BorderRadius.circular(2)),
              ),
            ]),
          );
        },
      ),
    );
  }
}

/// Rangée d'affiches en hauteur (comme « Top tendances »).
class PosterRow extends StatelessWidget {
  const PosterRow({super.key, required this.items});

  final List<Sermon> items;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 196,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: items.length.clamp(0, 15),
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final v = items[i];
          return SizedBox(
            width: 116,
            child: InkWell(
              onTap: () => openSermon(context, v),
              borderRadius: BorderRadius.circular(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0x335C8DFF))),
                    child: NetCover(url: v.coverUrl, radius: 13),
                  ),
                ),
                const SizedBox(height: 6),
                Text(v.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
              ]),
            ),
          );
        },
      ),
    );
  }
}

/// Bouton rond « verre bleuté » (recherche, messagerie).
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({super.key, required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onTap,
        radius: 26,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x2E2B6BFF), border: Border.all(color: const Color(0x4D6E9BFF))),
          child: Icon(icon, color: Colors.white, size: 21),
        ),
      ),
    );
  }
}
