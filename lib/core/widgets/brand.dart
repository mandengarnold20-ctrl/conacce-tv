import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Fond de l'appli, façon « fumée de couleurs » : une grande plaque de taches
/// colorées très floues (bleu dominant, vert foncé, or, orange, turquoise) qui dérive,
/// tourne et respire lentement sur un bleu nuit, avec un voile de lumière qui passe.
/// La plaque est calculée une seule fois (image floue), puis seulement déplacée :
/// l'animation reste fluide même sur un petit téléphone.
class WaveBackground extends StatefulWidget {
  const WaveBackground({super.key, required this.child});

  final Widget child;

  @override
  State<WaveBackground> createState() => _WaveBackgroundState();
}

class _WaveBackgroundState extends State<WaveBackground> with TickerProviderStateMixin {
  // Dérive : 22 s dans un sens puis dans l'autre. Voile : un passage toutes les 16 s.
  late final AnimationController _fuse = AnimationController(vsync: this, duration: const Duration(seconds: 22))..repeat(reverse: true);
  late final AnimationController _smoke = AnimationController(vsync: this, duration: const Duration(seconds: 16))..repeat();
  ui.Image? _img;
  Size? _for;

  void _ensure(Size s) {
    if (s.isEmpty || _for == s) return;
    _for = s;
    _Aurora.render(s).then((im) {
      if (!mounted || _for != s) {
        im.dispose();
        return;
      }
      setState(() {
        _img?.dispose();
        _img = im;
      });
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _fuse.dispose();
    _smoke.dispose();
    _img?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        LayoutBuilder(builder: (context, c) {
          final m = MediaQuery.sizeOf(context);
          final s = Size(c.hasBoundedWidth ? c.maxWidth : m.width, c.hasBoundedHeight ? c.maxHeight : m.height);
          _ensure(Size(s.width.roundToDouble(), s.height.roundToDouble()));
          return RepaintBoundary(
            child: AnimatedBuilder(
              animation: Listenable.merge([_fuse, _smoke]),
              builder: (context, _) => CustomPaint(size: s, painter: _AuroraPainter(_img, _fuse.value, _smoke.value)),
            ),
          );
        }),
        widget.child,
      ],
    );
  }
}

/// Une tache de couleur : centre et rayons (en part de la plaque), couleur.
class _Spot {
  const _Spot(this.x, this.y, this.rw, this.rh, this.color);
  final double x, y, rw, rh;
  final Color color;
}

class _Aurora {
  // La plaque déborde de 25 % de chaque côté de l'écran (comme « inset: -25% »).
  static const over = 1.5;
  static const _res = .5; // calculée en demi-résolution : elle est floue de toute façon
  static const _k = 1.9; // taches agrandies pour un écran de téléphone en hauteur

  // Du haut vers le bas de la pile : la première est dessinée par-dessus les autres.
  static const _spots = <_Spot>[
    _Spot(.70, .12, .14, .18, Color(0xF2FCCD1E)), // or
    _Spot(.82, .22, .24, .30, Color(0xF2F58C14)), // orange
    _Spot(.14, .24, .26, .34, Color(0xF20F6E3C)), // vert foncé (à la place du rouge)
    _Spot(.42, .40, .30, .38, Color(0xEB1946EB)), // bleu vif (dominant)
    _Spot(.76, .66, .30, .36, Color(0xD91EB4CD)), // turquoise
    _Spot(.22, .72, .28, .34, Color(0xE00C28BE)), // bleu profond (dominant)
    _Spot(.50, .92, .44, .50, Color(0xD9061046)), // bleu nuit
  ];

  static Future<ui.Image> render(Size s) async {
    final w = math.max(8, (s.width * over * _res).ceil());
    final h = math.max(8, (s.height * over * _res).ceil());
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    final r = Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
    c.saveLayer(r, Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: 30 * _res, sigmaY: 30 * _res, tileMode: TileMode.decal));
    for (final p in _spots.reversed) {
      c.save();
      c.translate(p.x * w, p.y * h);
      c.scale(_k * p.rw * w, _k * .75 * p.rh * h);
      c.drawCircle(
        Offset.zero,
        1,
        Paint()..shader = ui.Gradient.radial(Offset.zero, 1, [p.color, p.color.withAlpha(0)], [0, .7]),
      );
      c.restore();
    }
    c.restore();
    final pic = rec.endRecording();
    final img = await pic.toImage(w, h);
    pic.dispose();
    return img;
  }
}

class _AuroraPainter extends CustomPainter {
  _AuroraPainter(this.img, this.f, this.sm);

  final ui.Image? img;
  final double f, sm;

  static const _base = Color(0xFF03081E);

  // Couleurs un peu plus vives (comme « saturate(1.35) »).
  static final _sat = ColorFilter.matrix(_saturate(1.35));
  static List<double> _saturate(double s) {
    const r = .213, g = .715, b = .072;
    final i = 1 - s;
    return [r * i + s, g * i, b * i, 0, 0, r * i, g * i + s, b * i, 0, 0, r * i, g * i, b * i + s, 0, 0, 0, 0, 0, 1, 0];
  }

  // Dérive de la plaque : décalage (part de la plaque), rotation (degrés), zoom.
  static const _keys = <List<double>>[
    [0, 0, 0, 0, 1],
    [.33, .06, -.04, 8, 1.08],
    [.66, -.05, .05, -6, 1.04],
    [1, .04, .03, 12, 1.12],
  ];

  static List<double> _at(double t) {
    for (var i = 0; i < _keys.length - 1; i++) {
      final a = _keys[i], b = _keys[i + 1];
      if (t <= b[0] || i == _keys.length - 2) {
        final u = Curves.easeInOut.transform(((t - a[0]) / (b[0] - a[0])).clamp(0.0, 1.0));
        return [for (var j = 1; j < 5; j++) a[j] + (b[j] - a[j]) * u];
      }
    }
    return const [0, 0, 0, 1];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = _base);
    final im = img;
    if (im == null) return;
    final bw = size.width * _Aurora.over, bh = size.height * _Aurora.over;
    final k = _at(f);
    canvas.save();
    canvas.clipRect(rect);
    canvas.translate(size.width / 2 + k[0] * bw, size.height / 2 + k[1] * bh);
    canvas.rotate(k[2] * math.pi / 180);
    canvas.scale(k[3]);
    canvas.drawImageRect(
      im,
      Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()),
      Rect.fromCenter(center: Offset.zero, width: bw, height: bh),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..colorFilter = _sat,
    );
    canvas.restore();

    // Voile de lumière qui apparaît, monte en biais et s'efface (comme une fumée claire).
    final o = sm < .3 ? sm / .3 * .3 : (sm < .6 ? .3 - (sm - .3) / .3 * .1 : .2 * (1 - (sm - .6) / .4));
    if (o > .01) {
      final u = Curves.easeInOut.transform(sm);
      final sw = size.width * 1.6, sh = size.height * 1.6;
      final cx = size.width / 2 + sw * (-.04 + .10 * u), cy = size.height / 2 + sh * (.06 - .14 * u);
      final sc = 1 + .25 * u;
      canvas.save();
      canvas.clipRect(rect);
      for (final m in const [[-.18, -.10, .30, .12], [.16, .08, .26, .10], [.0, -.28, .22, .08]]) {
        final c = Offset(cx + m[0] * sw * sc, cy + m[1] * sh * sc);
        final rx = m[2] * sw * sc, ry = m[3] * sh * sc;
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.scale(rx, ry);
        canvas.drawCircle(
          Offset.zero,
          1,
          Paint()
            ..blendMode = BlendMode.screen
            ..shader = ui.Gradient.radial(Offset.zero, 1, [Colors.white.withValues(alpha: o * .5), Colors.white.withValues(alpha: 0)], [0, 1]),
        );
        canvas.restore();
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_AuroraPainter old) => old.f != f || old.sm != sm || old.img != img;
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
