import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Fond de l'appli : un bleu roi profond traversé de larges rubans d'un bleu plus clair,
/// sans ombre, qui ondulent très lentement (comme un fond d'affiche moderne).
class WaveBackground extends StatefulWidget {
  const WaveBackground({super.key, required this.child});

  final Widget child;

  @override
  State<WaveBackground> createState() => _WaveBackgroundState();
}

class _WaveBackgroundState extends State<WaveBackground> with SingleTickerProviderStateMixin {
  // Un cycle complet en 40 s : le mouvement se devine plus qu'il ne se voit.
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 40))..repeat();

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
            builder: (context, _) => CustomPaint(painter: _RibbonsPainter(_c.value)),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _RibbonsPainter extends CustomPainter {
  _RibbonsPainter(this.v);

  final double v;

  static const _base = Color(0xFF1418A6);
  static const _deep = Color(0xFF0C0F86);
  // À peine plus clair que le fond, et aux bords flous : les rubans se fondent dans le bleu.
  static const _band = Color(0xFF1B22B6);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_base, Color(0xFF1116A0), _deep])
            .createShader(rect),
    );
    final t = v * 2 * math.pi;
    final m = math.min(w, h);
    // Petit décalage doux de chaque point de contrôle (amplitude ≈ 5 % de l'écran).
    Offset p(double x, double y, double ph) => Offset(w * x + math.sin(t + ph) * m * .05, h * y + math.cos(t * .9 + ph) * m * .045);
    final band = Paint()
      ..color = _band
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, m * .035);

    // Ruban du haut : entre par la gauche, fait une boucle et ressort à droite.
    final a = Path()
      ..moveTo(-w * .2, h * .10)
      ..cubicTo(p(.25, -.06, 0).dx, p(.25, -.06, 0).dy, p(.55, .02, 1).dx, p(.55, .02, 1).dy, p(.80, .10, 2).dx, p(.80, .10, 2).dy)
      ..cubicTo(p(1.02, .17, 3).dx, p(1.02, .17, 3).dy, p(1.05, -.02, 4).dx, p(1.05, -.02, 4).dy, w * 1.25, h * .02);
    canvas.drawPath(a, band..strokeWidth = m * .14);

    // Ruban de droite : descend en serpentant le long du bord.
    final b = Path()
      ..moveTo(w * 1.2, h * .22)
      ..cubicTo(p(.86, .26, 5).dx, p(.86, .26, 5).dy, p(.78, .42, 6).dx, p(.78, .42, 6).dy, p(.95, .50, 7).dx, p(.95, .50, 7).dy)
      ..cubicTo(p(1.08, .56, 8).dx, p(1.08, .56, 8).dy, p(1.1, .62, 9).dx, p(1.1, .62, 9).dy, w * 1.25, h * .64);
    canvas.drawPath(b, band..strokeWidth = m * .12);

    // Ruban de gauche : une grande vague qui longe le bord gauche.
    final c = Path()
      ..moveTo(-w * .25, h * .30)
      ..cubicTo(p(.06, .34, 10).dx, p(.06, .34, 10).dy, p(.10, .48, 11).dx, p(.10, .48, 11).dy, p(-.02, .58, 12).dx, p(-.02, .58, 12).dy)
      ..cubicTo(p(-.12, .66, 13).dx, p(-.12, .66, 13).dy, p(-.2, .7, 14).dx, p(-.2, .7, 14).dy, -w * .3, h * .72);
    canvas.drawPath(c, band..strokeWidth = m * .11);

    // Ruban du bas : traverse tout l'écran en une longue courbe.
    final d = Path()
      ..moveTo(-w * .2, h * .80)
      ..cubicTo(p(.20, .70, 15).dx, p(.20, .70, 15).dy, p(.48, .78, 16).dx, p(.48, .78, 16).dy, p(.66, .90, 17).dx, p(.66, .90, 17).dy)
      ..cubicTo(p(.82, 1.0, 18).dx, p(.82, 1.0, 18).dy, p(.95, .86, 19).dx, p(.95, .86, 19).dy, w * 1.25, h * .84);
    canvas.drawPath(d, band..strokeWidth = m * .14);
  }

  @override
  bool shouldRepaint(_RibbonsPainter old) => old.v != v;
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

/// Logo de l'appli Conacce Afrique, sur sa plaque blanche, avec le même reflet.
class AfriqueLogo extends StatelessWidget {
  const AfriqueLogo({super.key, this.width = 300});

  final double width;

  @override
  Widget build(BuildContext context) =>
      LogoShine(width: width, radius: width * .06, asset: 'assets/images/conacce_afrique.png', label: 'Conacce Afrique', plate: true);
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
          : CachedNetworkImage(imageUrl: url!, fit: BoxFit.cover, placeholder: (_, __) => const ColoredBox(color: AppColors.navyDeep), errorWidget: (_, __, ___) => placeholder),
    );
  }
}
