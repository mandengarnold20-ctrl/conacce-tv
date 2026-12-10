import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Fond de l'appli, comme l'affiche « Ladder Up » : un dégradé marine foncé → bleu roi,
/// traversé de larges bandes d'un bleu plus clair aux bords nets, qui ondulent très lentement,
/// le tout recouvert d'un grain fin, comme du sable.
class WaveBackground extends StatefulWidget {
  const WaveBackground({super.key, required this.child});

  final Widget child;

  @override
  State<WaveBackground> createState() => _WaveBackgroundState();
}

class _WaveBackgroundState extends State<WaveBackground> with SingleTickerProviderStateMixin {
  // Un cycle complet en 22 s : les rubans ondulent doucement, comme une vague.
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 22))..repeat();

  // Les deux grains (celui des rubans et celui du fond) sont fabriqués une seule fois.
  static List<ui.Image>? _tex;
  static Future<List<ui.Image>>? _texFuture;

  @override
  void initState() {
    super.initState();
    if (_tex == null) {
      (_texFuture ??= _makeTextures()).then((t) {
        _tex = t;
        if (mounted) setState(() {});
      });
    }
  }

  static Future<ui.Image> _img(Uint8List px, int n) {
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(px, n, n, ui.PixelFormat.rgba8888, done.complete);
    return done.future;
  }

  /// Relevé sur l'affiche : les rubans ajoutent (17, 27, 50) au fond, avec un grain de sable
  /// d'environ ±8 ; le fond lui-même n'a qu'un grain très léger (±2).
  static Future<List<ui.Image>> _makeTextures() async {
    final r = math.Random(7);
    double g() => (r.nextDouble() + r.nextDouble() + r.nextDouble() + r.nextDouble() - 2) * 1.732;
    const n = 128;
    final rib = Uint8List(n * n * 4);
    for (var i = 0; i < n * n; i++) {
      final k = g() * 8;
      rib[i * 4] = (17 + k).round().clamp(0, 255);
      rib[i * 4 + 1] = (27 + k).round().clamp(0, 255);
      rib[i * 4 + 2] = (50 + k).round().clamp(0, 255);
      rib[i * 4 + 3] = 255;
    }
    const f = 256;
    final fine = Uint8List(f * f * 4);
    for (var i = 0; i < f * f; i++) {
      final k = g() * 2.2;
      // Couleurs « prémultipliées » : un point clair = (a, a, a, a), un point sombre = (0, 0, 0, a).
      // Sans cela certains téléphones affichent une neige blanche à la place du grain.
      final a = (k.abs() * 1.4).round().clamp(0, 255);
      final c = k > 0 ? a : 0;
      fine[i * 4] = c;
      fine[i * 4 + 1] = c;
      fine[i * 4 + 2] = c;
      fine[i * 4 + 3] = a;
    }
    return [await _img(rib, n), await _img(fine, f)];
  }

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
            builder: (context, _) => CustomPaint(painter: _RibbonsPainter(_c.value, _tex)),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _RibbonsPainter extends CustomPainter {
  _RibbonsPainter(this.v, this.tex);

  final double v;
  final List<ui.Image>? tex;

  // Tracés relevés point par point sur l'affiche « Ladder Up » (x en largeur, y en hauteur).
  static const _ribbons = <List<List<double>>>[
    // Haut : part du coin haut-gauche, longe le haut puis sort par le haut.
    [[-.02, -.05], [.02, .03], [.063, .062], [.115, .075], [.22, .08], [.32, .072], [.43, .05], [.53, .02], [.63, .007], [.72, 0], [.85, -.02], [.95, -.08]],
    // Droite : descend le long du bord, se creuse vers la gauche, ressort à droite.
    [[.975, -.05], [.985, .02], [.985, .085], [.965, .16], [.935, .216], [.922, .275], [.94, .313], [.965, .345], [1.0, .39], [1.06, .44]],
    // Gauche : une bosse qui sort du bord et y revient.
    [[-.08, .30], [0, .337], [.015, .40], [.02, .45], [.01, .51], [-.005, .55], [-.08, .58]],
    // Bas : monte doucement de gauche à droite, s'arrondit puis plonge vers le bas.
    [[-.05, .78], [0, .81], [.05, .84], [.1, .842], [.2, .832], [.3, .813], [.4, .789], [.5, .765], [.6, .74], [.7, .712], [.78, .684], [.835, .687], [.875, .713], [.897, .762], [.898, .815], [.885, .865], [.865, .92], [.84, .97], [.835, 1.06]],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    // Dégradé de l'affiche : marine en haut, bleu roi en bas, coin haut-gauche plus clair.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF040943), Color(0xFF050A5E), Color(0xFF060A78), Color(0xFF03038E)],
          stops: [0, .45, .68, 1],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(Offset.zero, math.max(w, h) * .42, const [Color(0xCC0A0C92), Color(0x000A0C92)]),
    );

    final t = v * 2 * math.pi, m = math.min(w, h);
    final band = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = math.max(30.0, m * .09)
      ..blendMode = BlendMode.plus;
    final tx = tex;
    if (tx != null) {
      final mx = Float64List(16)
        ..[0] = 2
        ..[5] = 2
        ..[10] = 1
        ..[15] = 1;
      band
        ..filterQuality = FilterQuality.low
        ..shader = ImageShader(tx[0], TileMode.repeated, TileMode.repeated, mx);
    } else {
      band.color = const Color(0xFF111B32);
    }
    for (var k = 0; k < _ribbons.length; k++) {
      final pts = _ribbons[k];
      // Mouvement bien visible (≈ 4 % de l'écran), nul au départ du cycle.
      final pp = [
        for (var i = 0; i < pts.length; i++)
          Offset(
            w * pts[i][0] + (math.sin(t + k * 2 + i * .7) - math.sin(k * 2 + i * .7)) * m * .045,
            h * pts[i][1] + (math.cos(t + k * 2 + i * .7) - math.cos(k * 2 + i * .7)) * m * .04,
          ),
      ];
      final path = Path()..moveTo(pp[0].dx, pp[0].dy);
      for (var i = 0; i < pp.length - 1; i++) {
        final a = pp[math.max(0, i - 1)], b = pp[i], c = pp[i + 1], d = pp[math.min(pp.length - 1, i + 2)];
        path.cubicTo(b.dx + (c.dx - a.dx) / 6, b.dy + (c.dy - a.dy) / 6, c.dx - (d.dx - b.dx) / 6, c.dy - (d.dy - b.dy) / 6, c.dx, c.dy);
      }
      canvas.drawPath(path, band);
    }

    // Grain de sable très léger sur tout le fond.
    if (tx != null) {
      final id = Float64List(16)
        ..[0] = 1
        ..[5] = 1
        ..[10] = 1
        ..[15] = 1;
      canvas.drawRect(rect, Paint()..shader = ImageShader(tx[1], TileMode.repeated, TileMode.repeated, id));
    }
  }

  @override
  bool shouldRepaint(_RibbonsPainter old) => old.v != v || old.tex != tex;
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
