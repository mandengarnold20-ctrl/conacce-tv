import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Fond de l'appli : du noir sur lequel de grandes nappes de couleur floues
/// glissent lentement de gauche à droite et se mélangent : le bleu domine,
/// avec des touches de rouge, d'or, d'orange, de turquoise et de violet.
class WaveBackground extends StatefulWidget {
  const WaveBackground({super.key, required this.child});

  final Widget child;

  @override
  State<WaveBackground> createState() => _WaveBackgroundState();
}

class _WaveBackgroundState extends State<WaveBackground> with SingleTickerProviderStateMixin {
  // Un cycle complet en 24 s, en boucle sans à-coup.
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 24))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => CustomPaint(painter: _GlowPainter(_c.value)),
          ),
        ),
        widget.child,
      ],
    );
  }
}

/// Une nappe de couleur : position de départ, amplitude du glissement, taille, couleur.
class _Blob {
  const _Blob(this.x, this.y, this.dx, this.dy, this.fx, this.fy, this.phase, this.r, this.color);
  final double x, y, dx, dy, r, phase;
  final int fx, fy; // fréquences entières : la boucle se referme sans saut
  final Color color;
}

class _GlowPainter extends CustomPainter {
  _GlowPainter(this.v);

  final double v;

  static const _black = Color(0xFF01030C);

  static const _blobs = <_Blob>[
    // Bleu dominant au centre (comme le vert de la vidéo de référence).
    _Blob(.45, .55, .30, .10, 1, 1, 0.0, .80, Color(0xF51034F0)),
    // Bleu roi en haut à droite.
    _Blob(.70, .30, .35, .12, 1, 2, 2.0, .55, Color(0xE0081CB0)),
    // Bleu vif en bas.
    _Blob(.25, .85, .30, .08, 2, 1, 4.2, .55, Color(0xE01A4CFF)),
    // Rouge sur le bord gauche.
    _Blob(-.02, .45, .08, .20, 1, 1, 1.0, .32, Color(0xE6C0122E)),
    // Or en haut à droite.
    _Blob(.98, .08, .10, .08, 1, 2, 3.0, .34, Color(0xE6E0A81C)),
    // Orange sur le bord droit.
    _Blob(1.02, .55, .08, .15, 1, 1, 5.0, .28, Color(0xD0D25A18)),
    // Turquoise en bas à droite.
    _Blob(.85, .90, .20, .06, 2, 1, 2.6, .32, Color(0xD0109AB8)),
    // Violet en haut à gauche.
    _Blob(.10, .10, .15, .06, 1, 1, 0.7, .30, Color(0xB06A2CD8)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    final a = v * 2 * math.pi;
    canvas.drawRect(rect, Paint()..color = _black);
    // Nappes étirées en largeur (effet de filé horizontal, comme une caméra qui glisse).
    const squash = .45;
    canvas.save();
    canvas.scale(1, squash);
    final hh = h / squash;
    final big = math.max(w, h);
    for (final b in _blobs) {
      final c = Offset(
        w * (b.x + b.dx * math.sin(a * b.fx + b.phase)),
        hh * (b.y + b.dy * math.cos(a * b.fy + b.phase)),
      );
      final r = big * b.r;
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = ui.Gradient.radial(
            c,
            r,
            [b.color, b.color.withValues(alpha: b.color.a * .55), b.color.withAlpha(0)],
            [0, .45, 1],
          ),
      );
    }
    canvas.restore();
    // Un voile noir en haut, pour que le texte reste bien lisible.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x59000000), Color(0x00000000), Color(0x00000000)],
          stops: [0, .5, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_GlowPainter old) => old.v != v;
}

/// Logo Conacce TV traversé par un reflet de lumière toutes les quelques secondes.
class LogoShine extends StatefulWidget {
  const LogoShine({super.key, this.width = 300, this.radius = 6, this.asset = 'assets/images/logo.png', this.label = 'Conacce TV', this.plate = false});

  final double width;
  final double radius;
  final String asset;
  final String label;

  /// Logo posé sur une plaque blanche arrondie (logo Conacce Afrique, aux lettres bleu foncé).
  final bool plate;

  @override
  State<LogoShine> createState() => _LogoShineState();
}

class _LogoShineState extends State<LogoShine> with SingleTickerProviderStateMixin {
  // Le reflet passe en 1,8 s puis l'image reste immobile 4 s : rien n'est redessiné pendant la pause
  // (plus léger pour le téléphone, surtout par-dessus la vidéo).
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
  Timer? _pause;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((st) {
      if (st == AnimationStatus.completed) _pause = Timer(const Duration(seconds: 4), _sweep);
    });
    _pause = Timer(const Duration(seconds: 3), _sweep);
  }

  void _sweep() {
    if (mounted) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _pause?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.label,
      image: true,
      child: Container(
        decoration: widget.plate
            ? BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(widget.radius),
                boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 18, offset: Offset(0, 6))],
              )
            : null,
        padding: widget.plate ? EdgeInsets.symmetric(horizontal: widget.width * .05, vertical: widget.width * .035) : null,
        child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.radius),
        child: SizedBox(
          width: widget.plate ? widget.width * .9 : widget.width,
          // Le reflet ne passe que sur le dessin du logo (pas sur le fond transparent).
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _c,
              child: Image.asset(widget.asset, width: widget.plate ? widget.width * .9 : widget.width, fit: BoxFit.fitWidth),
              builder: (context, image) {
                final x = -1.6 + _c.value * 3.6;
                return ShaderMask(
                  blendMode: BlendMode.srcATop,
                  shaderCallback: (rect) => LinearGradient(
                    begin: Alignment(x - .5, -1),
                    end: Alignment(x + .5, 1),
                    colors: const [Color(0x00FFFFFF), Color(0x80FFFFFF), Color(0x00FFFFFF)],
                    stops: const [.3, .5, .7],
                  ).createShader(rect),
                  child: image,
                );
              },
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// Logo de l'appli Conacce Afrique, lettres en blanc directement sur le fond (sans plaque), avec le même reflet.
class AfriqueLogo extends StatelessWidget {
  const AfriqueLogo({super.key, this.width = 300});

  final double width;

  @override
  Widget build(BuildContext context) =>
      LogoShine(width: width, radius: 0, asset: 'assets/images/conacce_afrique_blanc.png', label: 'Conacce Afrique');
}

/// Cercle de lumière tournant (Radio Dunamis FM).
class LightRing extends StatefulWidget {
  const LightRing({super.key, required this.size, required this.child});

  final double size;
  final Widget child;

  @override
  State<LightRing> createState() => _LightRingState();
}

class _LightRingState extends State<LightRing> with TickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 5))..repeat();
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat(reverse: true);

  @override
  void dispose() {
    _spin.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s * 1.4,
      height: s * 1.4,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _pulse,
            builder: (context, _) => Transform.scale(
              scale: 1 + _pulse.value * .08,
              child: Container(
                width: s * 1.4,
                height: s * 1.4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [
                    AppColors.sunYellow.withValues(alpha: .25 + _pulse.value * .2),
                    AppColors.sunOrange.withValues(alpha: .1),
                    AppColors.sunOrange.withValues(alpha: 0),
                  ], stops: const [0, .45, .72]),
                ),
              ),
            ),
          ),
          RotationTransition(
            turns: _spin,
            child: CustomPaint(size: Size.square(s), painter: _RingPainter()),
          ),
          Container(
            width: s - 30,
            height: s - 30,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(center: Alignment(0, -.1), colors: [Color(0xFF14309E), AppColors.navy], stops: [0, .75]),
              boxShadow: [BoxShadow(color: Color(0x73000000), blurRadius: 30, spreadRadius: -10)],
            ),
            alignment: Alignment.center,
            child: widget.child,
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        colors: [
          AppColors.sunYellow.withValues(alpha: 0),
          AppColors.sunYellow,
          AppColors.sunMid,
          AppColors.sunOrange,
          AppColors.sunOrange.withValues(alpha: 0),
        ],
        stops: const [0, .25, .45, .58, .83],
      ).createShader(rect)
      ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 6);
    canvas.drawArc(rect.deflate(6), 0, math.pi * 2, false, paint);
  }

  @override
  bool shouldRepaint(_RingPainter old) => false;
}

/// Badge rouge « EN DIRECT » avec point clignotant.
class LiveBadge extends StatefulWidget {
  const LiveBadge({super.key, this.label = 'EN DIRECT'});

  final String label;

  @override
  State<LiveBadge> createState() => _LiveBadgeState();
}

class _LiveBadgeState extends State<LiveBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: AppColors.live, borderRadius: BorderRadius.circular(6)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        FadeTransition(
          opacity: Tween(begin: .35, end: 1.0).animate(_c),
          child: Container(width: 7, height: 7, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
        ),
        const SizedBox(width: 6),
        Text(widget.label, style: AppTheme.title(size: 10, weight: FontWeight.w800).copyWith(letterSpacing: 1)),
      ]),
    );
  }
}

/// Carte bleu marine du logo, qui se fond dans le fond.
class NavyCard extends StatelessWidget {
  const NavyCard({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.onTap, this.radius = 18});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: AppColors.cardGradient,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: const Color(0x0FFFFFFF)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Bouton principal au dégradé du soleil.
class SunButton extends StatelessWidget {
  const SunButton({super.key, required this.label, required this.onPressed, this.icon, this.height = 48});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onPressed == null ? .5 : 1,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          height: height,
          decoration: BoxDecoration(gradient: AppColors.sunGradient, borderRadius: BorderRadius.circular(height / 2)),
          child: InkWell(
            borderRadius: BorderRadius.circular(height / 2),
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                if (icon != null) ...[Icon(icon, color: AppColors.navy, size: 20), const SizedBox(width: 8)],
                Text(label, style: AppTheme.title(size: 14, weight: FontWeight.w700, color: AppColors.navy)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Titre de section avec lien « Tout voir ».
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.onSeeAll});

  final String title;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 12, 10),
      child: Row(children: [
        Expanded(child: Text(title, style: AppTheme.title(size: 16, weight: FontWeight.w800))),
        if (onSeeAll != null)
          TextButton(onPressed: onSeeAll, child: const Text('Tout voir', style: TextStyle(color: AppColors.sunYellow, fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

/// Image réseau (vignette, couverture) avec repli en dégradé.
class NetCover extends StatelessWidget {
  const NetCover({super.key, this.url, this.radius = 12, this.icon = Icons.play_circle_outline_rounded, this.fallback});

  final String? url;
  final double radius;
  final IconData icon;
  final Gradient? fallback;

  @override
  Widget build(BuildContext context) {
    final placeholder = DecoratedBox(
      decoration: BoxDecoration(
        gradient: fallback ?? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1D4FD8), AppColors.navy]),
      ),
      child: Center(child: Icon(icon, color: Colors.white70)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: url == null || url!.isEmpty
          ? placeholder
          : kIsWeb
              // Sur le site, les vignettes YouTube ne se lisent pas toujours directement :
              // l'image passe alors par une balise <img> du navigateur.
              ? Image.network(
                  url!,
                  fit: BoxFit.cover,
                  webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                  loadingBuilder: (_, child, p) => p == null ? child : const ColoredBox(color: AppColors.navyDeep),
                  errorBuilder: (_, __, ___) => placeholder,
                )
              : CachedNetworkImage(imageUrl: url!, fit: BoxFit.cover, placeholder: (_, __) => const ColoredBox(color: AppColors.navyDeep), errorWidget: (_, __, ___) => placeholder),
    );
  }
}
