import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/brand.dart';
import '../core/widgets/responsive.dart';
import '../data/models.dart';
import '../data/providers.dart';
import 'shell.dart';

/// Image de la biographie : lien envoyé depuis la régie, ou image livrée avec l'appli.
class BioImage extends StatelessWidget {
  const BioImage(this.src, {super.key, this.fit = BoxFit.cover, this.alignment = Alignment.topCenter});

  final String src;
  final BoxFit fit;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    if (src.startsWith('http')) {
      return CachedNetworkImage(
        imageUrl: src,
        fit: fit,
        alignment: alignment,
        placeholder: (_, __) => const ColoredBox(color: AppColors.navyDeep),
        errorWidget: (_, __, ___) => const ColoredBox(color: AppColors.navyDeep),
      );
    }
    return Image.asset(src, fit: fit, alignment: alignment, errorBuilder: (_, __, ___) => const ColoredBox(color: AppColors.navyDeep));
  }
}

/// Toutes les photos du Général (portraits d'abord, puis la galerie), sans doublon.
List<String> bioSlides(Bio bio) {
  final out = <String>[];
  for (final p in [bio.portrait, bio.portrait2, ...bio.gallery]) {
    if (p.isNotEmpty && !out.contains(p)) out.add(p);
  }
  return out;
}

/// Diaporama : les photos se succèdent toutes seules en fondu (une toutes les 4 secondes).
class BioSlideshow extends StatefulWidget {
  const BioSlideshow({super.key, required this.photos, this.interval = const Duration(seconds: 4)});

  final List<String> photos;
  final Duration interval;

  @override
  State<BioSlideshow> createState() => _BioSlideshowState();
}

class _BioSlideshowState extends State<BioSlideshow> {
  Timer? _t;
  int _i = 0;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(widget.interval, (_) {
      if (mounted && widget.photos.length > 1) setState(() => _i = (_i + 1) % widget.photos.length);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Les photos suivantes sont préparées à l'avance : le fondu ne montre jamais de vide.
    for (final p in widget.photos.take(6)) {
      final provider = p.startsWith('http') ? CachedNetworkImageProvider(p) as ImageProvider : AssetImage(p);
      precacheImage(provider, context).catchError((_) {});
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.photos.isEmpty) return const ColoredBox(color: AppColors.navyDeep);
    final src = widget.photos[_i % widget.photos.length];
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 900),
      layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [...previous, if (current != null) current]),
      child: SizedBox.expand(key: ValueKey(src), child: BioImage(src)),
    );
  }
}

/// Photos en grand : on glisse de l'une à l'autre, on zoome avec deux doigts.
void openBioPhotos(BuildContext context, List<String> photos, int start) {
  Navigator.of(context).push(PageRouteBuilder(
    opaque: false,
    barrierColor: Colors.black,
    pageBuilder: (_, __, ___) => _PhotoViewer(photos: photos, start: start),
    transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
  ));
}

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({required this.photos, required this.start});

  final List<String> photos;
  final int start;

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final _c = PageController(initialPage: widget.start);
  late int _i = widget.start;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        PageView.builder(
          controller: _c,
          itemCount: widget.photos.length,
          onPageChanged: (i) => setState(() => _i = i),
          itemBuilder: (_, i) => InteractiveViewer(
            minScale: 1,
            maxScale: 4,
            child: Center(child: BioImage(widget.photos[i], fit: BoxFit.contain, alignment: Alignment.center)),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              IconButton(
                tooltip: 'Fermer',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
              ),
              const Spacer(),
              Text('${_i + 1} / ${widget.photos.length}', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
              const SizedBox(width: 14),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Page « Le Général » : la biographie du Général d'Afrique, présentée comme sur un site web.
class BioScreen extends ConsumerWidget {
  const BioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).valueOrNull ?? const AppSettings();
    final b = settings.bio;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 760;
    void go(AppTab t) => ref.read(currentTabProvider.notifier).state = t;
    final photos = b.gallery;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(settingsProvider);
        await ref.read(settingsProvider.future).catchError((_) => const AppSettings());
      },
      child: ListView(
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top, bottom: 120),
        children: [
          MaxWidth(maxWidth: 1100, child: _Hero(bio: b, wide: wide, onTv: () => go(AppTab.tv), onWrite: () => go(AppTab.contact))),
          if (b.stats.isNotEmpty)
            MaxWidth(
              maxWidth: 1100,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                child: _Stats(stats: b.stats),
              ),
            ),
          MaxWidth(maxWidth: 1100, child: _About(bio: b, wide: wide, onPhoto: () => openBioPhotos(context, [b.portrait2], 0))),
          if (b.quote.isNotEmpty)
            MaxWidth(
              maxWidth: 1100,
              child: Padding(padding: const EdgeInsets.fromLTRB(20, 26, 20, 0), child: _Quote(text: b.quote, by: b.quoteBy)),
            ),
          if (b.steps.isNotEmpty) ...[
            const MaxWidth(maxWidth: 1100, child: _Heading(kicker: 'Parcours', title: 'Distinctions et temps forts')),
            MaxWidth(
              maxWidth: 1100,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(children: [
                  for (var i = 0; i < b.steps.length; i++)
                    _StepTile(
                      step: b.steps[i],
                      last: i == b.steps.length - 1,
                      wide: wide,
                      onPhoto: b.steps[i].image == null ? null : () => openBioPhotos(context, [b.steps[i].image!], 0),
                    ),
                ]),
              ),
            ),
          ],
          if (photos.isNotEmpty) ...[
            const MaxWidth(maxWidth: 1100, child: _Heading(kicker: 'Galerie', title: 'En images')),
            MaxWidth(
              maxWidth: 1100,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: width >= 1000 ? 4 : (wide ? 3 : 2),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 4 / 5,
                  ),
                  itemCount: photos.length,
                  itemBuilder: (context, i) => _Photo(src: photos[i], onTap: () => openBioPhotos(context, photos, i)),
                ),
              ),
            ),
          ],
          MaxWidth(
            maxWidth: 1100,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 30, 20, 0),
              child: _Cta(name: b.name, onTv: () => go(AppTab.tv), onWrite: () => go(AppTab.contact)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Haut de page : portrait, nom, titre, deux boutons.
class _Hero extends StatelessWidget {
  const _Hero({required this.bio, required this.wide, required this.onTv, required this.onWrite});

  final Bio bio;
  final bool wide;
  final VoidCallback onTv;
  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) {
    final kicker = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(gradient: AppColors.sunGradient, borderRadius: BorderRadius.circular(30)),
      child: Text(bio.kicker.toUpperCase(), style: AppTheme.title(size: 11.5, weight: FontWeight.w800, color: AppColors.navy).copyWith(letterSpacing: 1.6)),
    );
    final buttons = Wrap(spacing: 10, runSpacing: 10, children: [
      SunButton(label: 'Regarder Conacce TV', icon: Icons.live_tv_rounded, onPressed: onTv, height: 46),
      _GhostButton(label: 'Lui écrire', icon: Icons.mail_rounded, onPressed: onWrite),
    ]);

    if (wide) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(28, 40, 28, 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
            flex: 6,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              kicker,
              const SizedBox(height: 18),
              Text(bio.name, style: AppTheme.title(size: 52, weight: FontWeight.w800).copyWith(height: 1.05, letterSpacing: -1)),
              const SizedBox(height: 14),
              Container(width: 70, height: 4, decoration: BoxDecoration(gradient: AppColors.sunGradient, borderRadius: BorderRadius.circular(4))),
              const SizedBox(height: 16),
              Text(bio.title, style: AppTheme.title(size: 17, weight: FontWeight.w600, color: AppColors.sunYellow)),
              const SizedBox(height: 12),
              Text(bio.tagline, style: const TextStyle(color: AppColors.mist, fontSize: 17, height: 1.5)),
              const SizedBox(height: 26),
              buttons,
            ]),
          ),
          const SizedBox(width: 40),
          Expanded(flex: 5, child: _Portrait(photos: bioSlides(bio))),
        ]),
      );
    }

    // Téléphone : grand portrait, le nom posé sur le bas de la photo.
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AspectRatio(
        aspectRatio: 4 / 4.6,
        child: Stack(fit: StackFit.expand, children: [
          BioSlideshow(photos: bioSlides(bio)),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [.45, .82, 1],
                colors: [Color(0x00060A6E), Color(0xCC060A6E), Color(0xFF060A6E)],
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 14,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              kicker,
              const SizedBox(height: 10),
              Text(bio.name, style: AppTheme.title(size: 34, weight: FontWeight.w800).copyWith(height: 1.05, letterSpacing: -.5)),
            ]),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 56, height: 4, decoration: BoxDecoration(gradient: AppColors.sunGradient, borderRadius: BorderRadius.circular(4))),
          const SizedBox(height: 12),
          Text(bio.title, style: AppTheme.title(size: 14.5, weight: FontWeight.w600, color: AppColors.sunYellow)),
          const SizedBox(height: 8),
          Text(bio.tagline, style: const TextStyle(color: AppColors.mist, fontSize: 15, height: 1.5)),
          const SizedBox(height: 18),
          buttons,
        ]),
      ),
    ]);
  }
}

/// Portrait encadré, avec un arc doré derrière.
class _Portrait extends StatelessWidget {
  const _Portrait({required this.photos});

  final List<String> photos;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 4 / 5,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(
          right: -14,
          top: -14,
          left: 30,
          bottom: 30,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: AppColors.sunYellow.withAlpha(150), width: 2),
            ),
          ),
        ),
        Positioned.fill(
          child: ClipRRect(borderRadius: BorderRadius.circular(28), child: BioSlideshow(photos: photos)),
        ),
      ]),
    );
  }
}

class _GhostButton extends StatelessWidget {
  const _GhostButton({required this.label, required this.icon, required this.onPressed});

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(23),
        onTap: onPressed,
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(23), border: Border.all(color: Colors.white38)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: Colors.white, size: 19),
            const SizedBox(width: 8),
            Text(label, style: AppTheme.title(size: 14, weight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}

/// Chiffres clés.
class _Stats extends StatelessWidget {
  const _Stats({required this.stats});

  final List<(String, String)> stats;

  @override
  Widget build(BuildContext context) {
    final cells = [
      for (final (v, l) in stats)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 16),
            child: Column(children: [
              ShaderMask(
                shaderCallback: (r) => AppColors.sunGradient.createShader(r),
                child: Text(v, textAlign: TextAlign.center, style: AppTheme.title(size: 28, weight: FontWeight.w800)),
              ),
              const SizedBox(height: 4),
              Text(l, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.mist, fontSize: 12.5, height: 1.3)),
            ]),
          ),
        ),
    ];
    return NavyCard(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      radius: 20,
      child: IntrinsicHeight(
        child: Row(children: [
          for (var i = 0; i < cells.length; i++) ...[
            if (i > 0) const VerticalDivider(width: 1, thickness: 1, indent: 18, endIndent: 18, color: Color(0x22FFFFFF)),
            cells[i],
          ],
        ]),
      ),
    );
  }
}

/// Titre de partie : petit mot doré au-dessus, grand titre.
class _Heading extends StatelessWidget {
  const _Heading({required this.kicker, required this.title});

  final String kicker;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 34, 20, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(kicker.toUpperCase(), style: AppTheme.title(size: 12, weight: FontWeight.w700, color: AppColors.sunYellow).copyWith(letterSpacing: 2)),
        const SizedBox(height: 6),
        Text(title, style: AppTheme.title(size: 24, weight: FontWeight.w800)),
      ]),
    );
  }
}

/// Le texte de la biographie, avec un second portrait sur grand écran.
class _About extends StatelessWidget {
  const _About({required this.bio, required this.wide, required this.onPhoto});

  final Bio bio;
  final bool wide;
  final VoidCallback onPhoto;

  @override
  Widget build(BuildContext context) {
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var i = 0; i < bio.paragraphs.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Text(
            bio.paragraphs[i],
            style: TextStyle(color: i == 0 ? Colors.white : AppColors.mist, fontSize: i == 0 ? 17 : 15.5, height: 1.65, fontWeight: i == 0 ? FontWeight.w600 : FontWeight.w400),
          ),
        ),
    ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const _Heading(kicker: 'Biographie', title: 'Un homme de Dieu au service de l’Afrique'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: 300,
                  child: GestureDetector(
                    onTap: onPhoto,
                    child: AspectRatio(aspectRatio: 4 / 5, child: ClipRRect(borderRadius: BorderRadius.circular(22), child: BioImage(bio.portrait2))),
                  ),
                ),
                const SizedBox(width: 32),
                Expanded(child: text),
              ])
            : text,
      ),
    ]);
  }
}

/// Citation, sur le dégradé du soleil.
class _Quote extends StatelessWidget {
  const _Quote({required this.text, required this.by});

  final String text;
  final String by;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
      decoration: BoxDecoration(gradient: AppColors.sunGradient, borderRadius: BorderRadius.circular(22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.format_quote_rounded, color: AppColors.navy, size: 40),
        Text(text, style: AppTheme.title(size: 20, weight: FontWeight.w700, color: AppColors.navy).copyWith(height: 1.4)),
        if (by.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('— $by', style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w600, fontSize: 13)),
        ],
      ]),
    );
  }
}

/// Une étape du parcours, sur une ligne du temps.
class _StepTile extends StatelessWidget {
  const _StepTile({required this.step, required this.last, required this.wide, this.onPhoto});

  final BioStep step;
  final bool last;
  final bool wide;
  final VoidCallback? onPhoto;

  @override
  Widget build(BuildContext context) {
    final img = step.image;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // La ligne du temps : un point doré, relié au suivant.
        SizedBox(
          width: 26,
          child: Column(children: [
            const SizedBox(height: 20),
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                gradient: AppColors.sunGradient,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF1116A0), width: 3),
              ),
            ),
            if (!last) Expanded(child: Container(width: 2, color: const Color(0x44F9CA22))),
          ]),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: NavyCard(
              padding: const EdgeInsets.all(12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (img != null) ...[
                  GestureDetector(
                    onTap: onPhoto,
                    child: SizedBox(
                      width: wide ? 140 : 92,
                      child: AspectRatio(aspectRatio: 4 / 5, child: ClipRRect(borderRadius: BorderRadius.circular(12), child: BioImage(img))),
                    ),
                  ),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(color: AppColors.sunYellow, borderRadius: BorderRadius.circular(8)),
                        child: Text(step.year, style: AppTheme.title(size: 12.5, weight: FontWeight.w800, color: AppColors.navy)),
                      ),
                      if (step.place.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(step.place, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ]),
                    const SizedBox(height: 8),
                    Text(step.title, style: AppTheme.title(size: wide ? 17 : 15, weight: FontWeight.w700)),
                    if (step.body.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(step.body, style: const TextStyle(color: AppColors.mist, fontSize: 13.5, height: 1.5)),
                    ],
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.src, required this.onTap});

  final String src;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(fit: StackFit.expand, children: [
        BioImage(src),
        Material(color: Colors.transparent, child: InkWell(onTap: onTap)),
      ]),
    );
  }
}

/// Fin de page : regarder la chaîne ou écrire.
class _Cta extends StatelessWidget {
  const _Cta({required this.name, required this.onTv, required this.onWrite});

  final String name;
  final VoidCallback onTv;
  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) {
    return NavyCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Suivez son ministère', style: AppTheme.title(size: 20, weight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('Cultes, enseignements et événements avec $name, en direct et en replay sur Conacce TV.',
            style: const TextStyle(color: AppColors.mist, fontSize: 14.5, height: 1.5)),
        const SizedBox(height: 16),
        Wrap(spacing: 10, runSpacing: 10, children: [
          SunButton(label: 'Regarder Conacce TV', icon: Icons.live_tv_rounded, onPressed: onTv, height: 46),
          _GhostButton(label: 'Écrire un message', icon: Icons.mail_rounded, onPressed: onWrite),
        ]),
      ]),
    );
  }
}

/// Carte de l'accueil qui mène à la page « Le Général ».
class BioHomeCard extends StatelessWidget {
  const BioHomeCard({super.key, required this.bio, required this.onTap, this.title});

  final Bio bio;
  final VoidCallback onTap;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: NavyCard(
        onTap: onTap,
        radius: 22,
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          SizedBox(
            width: 92,
            child: AspectRatio(aspectRatio: 4 / 5, child: ClipRRect(borderRadius: BorderRadius.circular(14), child: BioSlideshow(photos: bioSlides(bio)))),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((title ?? bio.kicker).toUpperCase(),
                  style: AppTheme.title(size: 11, weight: FontWeight.w800, color: AppColors.sunYellow).copyWith(letterSpacing: 1.4)),
              const SizedBox(height: 4),
              Text(bio.name, style: AppTheme.title(size: 18, weight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(bio.tagline, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.mist, fontSize: 12.5, height: 1.4)),
              const SizedBox(height: 10),
              Row(children: [
                Text('Découvrir sa biographie', style: AppTheme.title(size: 13, weight: FontWeight.w700, color: AppColors.sunYellow)),
                const SizedBox(width: 4),
                const Icon(Icons.arrow_forward_rounded, color: AppColors.sunYellow, size: 18),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
