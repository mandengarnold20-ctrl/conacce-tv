import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Fond de l'appli, façon grande affiche : un indigo profond et lumineux, et en bas
/// à droite deux larges rubans violets translucides (une arche et une vague) qui se
/// croisent ; ils ondulent très lentement et un reflet clair glisse dessus.
class WaveBackground extends StatefulWidget {
  const WaveBackground({super.key, required this.child});

  final Widget child;

  @override
  State<WaveBackground> createState() => _WaveBackgroundState();
}

class _WaveBackgroundState extends State<WaveBackground> with SingleTickerProviderStateMixin {
  // Un cycle complet en 30 s, en boucle sans à-coup.
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 30))..repeat();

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

class _GlowPainter extends CustomPainter {
  _GlowPainter(this.v);

  final double v;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    final a = v * 2 * math.pi;
    final s = math.sin(a), c = math.cos(a);
    final m = math.min(w, h);

    // Fond indigo : plus clair en haut à gauche, plus profond en bas à droite.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF22129A), Color(0xFF230A7A), Color(0xFF1B0C5C), Color(0xFF100C40)],
          stops: [0, .35, .7, 1],
        ).createShader(rect),
    );
    // Lueur des projecteurs, très douce, en haut.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(w * .5, -h * .08),
          math.max(w, h) * .6,
          const [Color(0x24405AFF), Color(0x004A5CFF)],
        ),
    );
    // Petite lueur claire qui se balade lentement sur toute la surface.
    final gx = w * (.5 + .40 * s);
    final gy = h * (.5 + .40 * math.sin(2 * a + math.pi / 2));
    canvas.drawCircle(
      Offset(gx, gy),
      m * .45,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(gx, gy),
          m * .45,
          const [Color(0x4A8C9CFF), Color(0x1E6A7CFF), Color(0x006A7CFF)],
          const [0, .4, 1],
        ),
    );

    // Ruban 1 : une arche (comme un « n ») en bas à droite.
    final arch = Path()
      ..moveTo(w * (.50 + .012 * s), h * 1.1)
      ..cubicTo(w * (.48 + .012 * s), h * (.82 + .01 * c), w * (.56 + .01 * c), h * (.60 + .014 * s), w * (.73 + .01 * c), h * (.60 + .014 * s))
      ..cubicTo(w * (.91 + .01 * s), h * (.60 + .014 * s), w * (.99 + .012 * c), h * (.80 + .01 * s), w * (.97 + .012 * c), h * 1.1);
    // Ruban 2 : une vague qui monte vers la droite et passe dans l'arche.
    final wave = Path()
      ..moveTo(w * (.30 + .02 * c), h * 1.08)
      ..cubicTo(w * (.50 + .015 * s), h * (.90 + .012 * c), w * (.76 + .015 * c), h * (.84 + .015 * s), w * 1.12, h * (.74 + .015 * c));

    void ribbon(Path p, double width, List<Color> colors, double top, double bottom) {
      final shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
      ).createShader(Rect.fromLTRB(0, h * top, w, h * bottom));
      canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..shader = shader
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2),
      );
    }

    final rw = m * .22;
    ribbon(arch, rw, const [Color(0xA04A1CD8), Color(0x803A14B0), Color(0x30280C90)], .58, 1.05);
    ribbon(wave, rw * .85, const [Color(0x80451ACC), Color(0x6634129E), Color(0x26200A80)], .72, 1.05);

    // Reflet clair qui glisse le long des rubans.
    final sheen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = rw * .28
      ..strokeCap = StrokeCap.round
      ..blendMode = BlendMode.screen
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, rw * .12)
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: const [Color(0x00FFFFFF), Color(0x1FB8B0FF), Color(0x00FFFFFF)],
        stops: [(v * 1.6 - .5).clamp(0.0, 1.0), (v * 1.6 - .3).clamp(0.0, 1.0), (v * 1.6 - .1).clamp(0.0, 1.0)],
      ).createShader(rect);
    canvas.drawPath(arch, sheen);
    canvas.drawPath(wave, sheen);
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
/// Titre « lumineux » : le premier mot fin et bleu lavande, la suite en gras
/// lavande très clair (comme les titres « Stop Guessing. Start Enforcing. »).
class GlowText extends StatelessWidget {
  const GlowText(this.text, {super.key, this.size = 22, this.maxLines, this.textAlign});

  final String text;
  final double size;
  final int? maxLines;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final words = text.trim().split(RegExp(r'\s+'));
    const shade = [Shadow(color: Color(0x99000010), blurRadius: 10)];
    final light = GoogleFonts.urbanist(fontSize: size, fontWeight: FontWeight.w500, color: const Color(0xFFA4ABFF), height: 1.15, letterSpacing: -.2, shadows: shade);
    final bold = light.copyWith(fontWeight: FontWeight.w800, color: const Color(0xFFDCDFFF));
    final spans = words.length < 2
        ? [TextSpan(text: text.trim(), style: bold)]
        : [TextSpan(text: words.first + ' ', style: light), TextSpan(text: words.skip(1).join(' '), style: bold)];
    return Text.rich(TextSpan(children: spans), maxLines: maxLines, overflow: maxLines == null ? null : TextOverflow.ellipsis, textAlign: textAlign);
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.onSeeAll});

  final String title;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 12, 10),
      child: Row(children: [
        Expanded(child: GlowText(title, size: 19, maxLines: 1)),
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
