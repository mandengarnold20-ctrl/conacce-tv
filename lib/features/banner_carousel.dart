import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/brand.dart';
import '../data/models.dart';

/// Une diapositive du carrousel (bannière de la régie ou vidéo « À la une »).
class BannerSlide {
  const BannerSlide({
    required this.image,
    this.wide,
    this.side = 'none',
    this.tint,
    this.title = '',
    this.subtitle,
    this.cta,
    this.onTap,
    this.play = false,
  });

  final String? image;
  final String? wide;
  final String side; // right | left | none
  final Color? tint;
  final String title;
  final String? subtitle;
  final String? cta;
  final VoidCallback? onTap;
  final bool play;

  bool get hasFade => side == 'left' || side == 'right';

  /// « r,g,b » → couleur (fondu de la bannière).
  static Color? parseTint(String? v) {
    final p = v?.split(',').map((x) => int.tryParse(x.trim())).toList();
    if (p == null || p.length != 3 || p.any((x) => x == null)) return null;
    return Color.fromARGB(255, p[0]!.clamp(0, 255), p[1]!.clamp(0, 255), p[2]!.clamp(0, 255));
  }
}

/// Carrousel de bannières d'un bord à l'autre de l'écran, comme sur me tv :
/// animation et rythme réglés dans la régie, zoom doux, fondu coloré + textes,
/// mot du titre souligné d'un trait qui se dessine, bouton, points de navigation.
class BannerCarousel extends StatefulWidget {
  const BannerCarousel({super.key, required this.slides, this.fx = const BannerFx(), this.showText = true});

  final List<BannerSlide> slides;
  final BannerFx fx;
  final bool showText;

  @override
  State<BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<BannerCarousel> {
  static const _anims = ['fade', 'slide', 'up', 'zoom', 'wipe', 'blur', 'flip'];
  final _rnd = math.Random();
  Timer? _timer;
  int _i = 0;
  bool _back = false;
  String _anim = 'fade';

  @override
  void initState() {
    super.initState();
    _anim = _pick();
    _restart();
  }

  @override
  void didUpdateWidget(BannerCarousel old) {
    super.didUpdateWidget(old);
    if (old.fx.interval != widget.fx.interval || old.fx.anim != widget.fx.anim) {
      _anim = _pick();
      _restart();
    }
  }

  String _pick() => widget.fx.anim == 'random' ? _anims[_rnd.nextInt(_anims.length)] : (_anims.contains(widget.fx.anim) ? widget.fx.anim : 'fade');

  void _restart() {
    _timer?.cancel();
    _timer = Timer.periodic(Duration(seconds: widget.fx.interval.clamp(3, 20)), (_) => _show(_i + 1, back: false));
  }

  void _show(int i, {required bool back}) {
    final n = widget.slides.length;
    if (!mounted || n < 2) return;
    setState(() {
      _back = back;
      _anim = _pick();
      _i = (i % n + n) % n;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Widget _transition(Widget child, Animation<double> a) {
    final incoming = child.key == ValueKey(_i);
    final dir = _back ? -1.0 : 1.0;
    final curved = CurvedAnimation(parent: a, curve: const Cubic(.65, 0, .25, 1));
    switch (_anim) {
      case 'slide':
      case 'up':
        final horiz = _anim == 'slide';
        // L'entrante arrive d'un côté, la sortante part de l'autre.
        final from = incoming ? dir : -dir;
        final off = Tween<Offset>(begin: horiz ? Offset(from, 0) : Offset(0, from), end: Offset.zero).animate(curved);
        return SlideTransition(position: off, child: child);
      case 'zoom':
        final sc = Tween<double>(begin: incoming ? 1.25 : .88, end: 1).animate(curved);
        return FadeTransition(opacity: a, child: ScaleTransition(scale: sc, child: child));
      case 'wipe':
        if (!incoming) return child;
        return AnimatedBuilder(
          animation: curved,
          child: child,
          builder: (_, c) => ClipRect(clipper: _WipeClipper(curved.value, fromLeft: _back), child: c),
        );
      case 'blur':
        return AnimatedBuilder(
          animation: a,
          child: child,
          builder: (_, c) {
            final s = (1 - a.value) * 18;
            return Opacity(opacity: a.value, child: s < .3 ? c : ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: s, sigmaY: s), child: c));
          },
        );
      case 'flip':
        return AnimatedBuilder(
          animation: curved,
          child: child,
          builder: (_, c) {
            final ang = (1 - curved.value) * 70 * math.pi / 180 * (incoming ? 1 : -1) * dir;
            return Opacity(
              opacity: a.value,
              child: Transform(
                alignment: incoming ? Alignment.centerLeft : Alignment.centerRight,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, .0012)
                  ..rotateY(ang),
                child: c,
              ),
            );
          },
        );
      default:
        return FadeTransition(opacity: a, child: child);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.slides.length;
    if (n == 0) return const SizedBox.shrink();
    final i = _i.clamp(0, n - 1);
    final s = widget.slides[i];
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 760;
    return GestureDetector(
      onTap: s.onTap,
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() < 120) return;
        _show(_i + (v < 0 ? 1 : -1), back: v > 0);
        _restart();
      },
      child: _Frame(
        wide: wide,
        allWide: widget.slides.every((x) => x.wide?.isNotEmpty ?? false),
        child: ClipRect(
          child: Stack(fit: StackFit.expand, children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(center: Alignment(-.4, -.6), radius: 1.2, colors: [Color(0xFF2A3FAE), Color(0xFF0D1A5A), Color(0xFF070B24)]),
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 900),
              switchInCurve: Curves.linear,
              switchOutCurve: Curves.linear,
              layoutBuilder: (cur, prev) => Stack(fit: StackFit.expand, children: [...prev, if (cur != null) cur]),
              transitionBuilder: _transition,
              child: _SlideView(key: ValueKey(i), slide: s, wide: wide, kenburns: widget.fx.kenburns, showText: widget.showText),
            ),
            if (n > 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: 10,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var k = 0; k < n; k++)
                    GestureDetector(
                      onTap: () {
                        _show(k, back: k < _i);
                        _restart();
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: k == i ? 20 : 7,
                        height: 7,
                        decoration: BoxDecoration(color: k == i ? Colors.white : const Color(0x8CFFFFFF), borderRadius: BorderRadius.circular(4)),
                      ),
                    ),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}

class _WipeClipper extends CustomClipper<Rect> {
  _WipeClipper(this.t, {required this.fromLeft});

  final double t;
  final bool fromLeft;

  @override
  Rect getClip(Size size) => fromLeft ? Rect.fromLTWH(0, 0, size.width * t, size.height) : Rect.fromLTWH(size.width * (1 - t), 0, size.width * t, size.height);

  @override
  bool shouldReclip(_WipeClipper old) => old.t != t || old.fromLeft != fromLeft;
}

/// Une bannière : image (zoom doux), fondu coloré du côté des textes, textes qui apparaissent l'un après l'autre.
class _SlideView extends StatefulWidget {
  const _SlideView({super.key, required this.slide, required this.wide, required this.kenburns, required this.showText});

  final BannerSlide slide;
  final bool wide;
  final bool kenburns;
  final bool showText;

  @override
  State<_SlideView> createState() => _SlideViewState();
}

class _SlideViewState extends State<_SlideView> with TickerProviderStateMixin {
  late final AnimationController _zoom = AnimationController(vsync: this, duration: const Duration(seconds: 10));
  late final AnimationController _text = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();
  late final AnimationController _line = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();

  @override
  void initState() {
    super.initState();
    if (widget.kenburns) _zoom.repeat(reverse: true);
  }

  @override
  void dispose() {
    _zoom.dispose();
    _text.dispose();
    _line.dispose();
    super.dispose();
  }

  Widget _appear(double start, Widget child) {
    final a = CurvedAnimation(parent: _text, curve: Interval(start, (start + .55).clamp(0.0, 1.0), curve: Curves.easeOut));
    return FadeTransition(
      opacity: a,
      child: SlideTransition(position: Tween<Offset>(begin: const Offset(0, .35), end: Offset.zero).animate(a), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.slide;
    final url = widget.wide && (s.wide?.isNotEmpty ?? false) ? s.wide : s.image;
    final tint = s.tint ?? const Color(0xFF070B22);
    final hasText = widget.showText && s.hasFade && (s.title.trim().isNotEmpty || (s.subtitle?.trim().isNotEmpty ?? false) || (s.cta?.trim().isNotEmpty ?? false));
    final left = s.side == 'left';
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth, h = c.maxHeight;
      final titleSize = (h * .115).clamp(15.0, 44.0);
      // Grand écran sans image large : l'image entière au centre, rien n'est coupé,
      // et la même image floutée et assombrie remplit les côtés (comme sur me tv).
      final contain = widget.wide && w / h < 3;
      final u = contain ? (s.image ?? s.wide) : url;
      return Stack(fit: StackFit.expand, children: [
        if (contain) ...[
          ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 28, sigmaY: 28), child: NetCover(url: u, radius: 0)),
          const ColoredBox(color: Color(0x8C050A26)),
          Center(child: AspectRatio(aspectRatio: 16 / 9, child: NetCover(url: u, radius: 0))),
        ] else
          AnimatedBuilder(
            animation: _zoom,
            builder: (_, child) => Transform.scale(
              scale: 1 + .08 * Curves.easeInOut.transform(_zoom.value),
              alignment: const Alignment(.2, 0),
              child: child,
            ),
            child: NetCover(url: url, radius: 0),
          ),
        if (widget.showText && s.hasFade) ...[
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: left ? Alignment.centerLeft : Alignment.centerRight,
                end: left ? Alignment.centerRight : Alignment.centerLeft,
                colors: [_op(tint, .96), _op(tint, .78), _op(tint, 0)],
                stops: const [0, .4, .74],
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_op(tint, 0), _op(tint, .55), const Color(0xEB070B22)],
                stops: const [.6, .82, 1],
              ),
            ),
          ),
        ] else if (s.title.isNotEmpty && !s.hasFade && s.play)
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00080F43), Color(0x00080F43), Color(0xE6080F43)],
                stops: [0, .55, 1],
              ),
            ),
          ),
        if (s.play)
          const Center(child: CircleAvatar(radius: 26, backgroundColor: AppColors.live, child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 30))),
        // Vidéo à la une (sans fondu) : titre en bas
        if (!s.hasFade && s.play && s.title.isNotEmpty)
          Positioned(
            left: 18,
            right: 18,
            bottom: 28,
            child: Text(s.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(size: widget.wide ? 24 : 18, weight: FontWeight.w800)),
          ),
        if (hasText)
          Positioned(
            top: h * .09,
            bottom: h * .13,
            left: left ? w * .05 : null,
            right: left ? null : w * .025,
            width: w * .52,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (s.title.trim().isNotEmpty)
                  _appear(
                    0,
                    BannerTitle(text: s.title, size: titleSize, line: _line),
                  ),
                if (s.subtitle?.trim().isNotEmpty ?? false)
                  _appear(
                    .14,
                    Padding(
                      padding: EdgeInsets.only(top: titleSize * .3),
                      child: Text.rich(
                        TextSpan(children: richSpans(s.subtitle!, const TextStyle(color: Colors.white), size: (titleSize * .5).clamp(11.0, 18.0))),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                if (s.cta?.trim().isNotEmpty ?? false)
                  _appear(
                    .28,
                    Padding(
                      padding: EdgeInsets.only(top: titleSize * .45),
                      child: Container(
                        height: (titleSize * 1.25).clamp(28.0, 44.0),
                        padding: EdgeInsets.symmetric(horizontal: titleSize * .7),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: const Color(0xFFF2120F), borderRadius: BorderRadius.circular(10)),
                        child: Text(s.cta!, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: (titleSize * .5).clamp(12.0, 17.0))),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
      ]);
    });
  }
}

/// Titre de bannière : balises [b] [i] [maj] [min] [c=#hex], *mot* souligné ;
/// sans *mot*, le dernier mot est souligné d'un trait jaune qui se dessine.
class BannerTitle extends StatelessWidget {
  const BannerTitle({super.key, required this.text, required this.size, required this.line});

  final String text;
  final double size;
  final Animation<double> line;

  @override
  Widget build(BuildContext context) {
    final base = AppTheme.title(size: size, weight: FontWeight.w800).copyWith(height: 1.08, letterSpacing: -.2);
    return Text.rich(
      TextSpan(children: richSpans(text, base, size: size, underline: true, line: line)),
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _Piece {
  _Piece(this.text, this.style, {this.underline = false});

  final String text;
  final TextStyle style;
  bool underline;
}

/// Petit langage des textes de bannière (le même que dans la régie).
List<InlineSpan> richSpans(String raw, TextStyle base, {required double size, bool underline = false, Animation<double>? line}) {
  final text = raw.replaceAllMapped(RegExp(r' ([!?:;»])'), (m) => '\u202F${m[1]}').replaceAll('« ', '«\u202F');
  final rx = RegExp(r'\[(\/?)(b|i|maj|min|c)(?:=(#[0-9a-fA-F]{3,8}))?\]|\*([^*\[\]]+)\*');
  final stack = <(String, String?)>[];
  final pieces = <_Piece>[];
  var hasU = false;

  TextStyle styleNow() {
    var st = base.copyWith(fontSize: size);
    for (final (k, v) in stack) {
      st = switch (k) {
        'b' => st.copyWith(fontWeight: FontWeight.w800),
        'i' => st.copyWith(fontStyle: FontStyle.italic),
        'c' => st.copyWith(color: _hex(v) ?? st.color),
        _ => st,
      };
    }
    return st;
  }

  String caseNow(String s) {
    for (final (k, _) in stack.reversed) {
      if (k == 'maj') return s.toUpperCase();
      if (k == 'min') return s.toLowerCase();
    }
    return s;
  }

  var last = 0;
  for (final m in rx.allMatches(text)) {
    if (m.start > last) pieces.add(_Piece(caseNow(text.substring(last, m.start)), styleNow()));
    last = m.end;
    if (m.group(2) != null) {
      final k = m.group(2)!.toLowerCase();
      if (m.group(1) == '/') {
        final idx = stack.lastIndexWhere((e) => e.$1 == k);
        if (idx >= 0) stack.removeAt(idx);
      } else {
        stack.add((k, m.group(3)));
      }
    } else if (m.group(4) != null) {
      pieces.add(_Piece(caseNow(m.group(4)!), styleNow(), underline: true));
      hasU = true;
    }
  }
  if (last < text.length) pieces.add(_Piece(caseNow(text.substring(last)), styleNow()));

  // Sans *mot*, on souligne le dernier mot du titre.
  if (underline && !hasU) {
    for (var i = pieces.length - 1; i >= 0; i--) {
      final p = pieces[i];
      final mm = RegExp(r"^([\s\S]*?)([\p{L}\p{N}’'-]+)([^\p{L}\p{N}]*)$", unicode: true).firstMatch(p.text);
      if (mm == null || mm.group(2)!.isEmpty) continue;
      pieces
        ..removeAt(i)
        ..insertAll(i, [
          _Piece(mm.group(1)!, p.style),
          _Piece(mm.group(2)!, p.style, underline: true),
          _Piece(mm.group(3)!, p.style),
        ]);
      break;
    }
  }

  return [
    for (final p in pieces)
      if (p.text.isNotEmpty)
        p.underline && underline && line != null
            ? WidgetSpan(alignment: PlaceholderAlignment.baseline, baseline: TextBaseline.alphabetic, child: _Underlined(text: p.text, style: p.style, line: line))
            : TextSpan(text: p.text, style: p.underline ? p.style.copyWith(color: const Color(0xFFFFD24A)) : p.style),
  ];
}

Color? _hex(String? v) {
  if (v == null) return null;
  var h = v.replaceFirst('#', '');
  if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
  if (h.length == 6) h = 'FF$h';
  final n = int.tryParse(h, radix: 16);
  return n == null ? null : Color(n);
}

/// Mot souligné d'un trait jaune courbe qui se dessine, reste, puis s'efface (en boucle).
class _Underlined extends StatelessWidget {
  const _Underlined({required this.text, required this.style, required this.line});

  final String text;
  final TextStyle style;
  final Animation<double> line;

  @override
  Widget build(BuildContext context) {
    final s = style.copyWith(color: style.color == Colors.white || style.color == null ? const Color(0xFFFFD24A) : style.color);
    return CustomPaint(
      foregroundPainter: _SwooshPainter(line, (s.fontSize ?? 20) * .13),
      child: Padding(padding: EdgeInsets.only(bottom: (s.fontSize ?? 20) * .12), child: Text(text, style: s)),
    );
  }
}

class _SwooshPainter extends CustomPainter {
  _SwooshPainter(this.a, this.stroke) : super(repaint: a);

  final Animation<double> a;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final t = a.value;
    // 0 → 30 % : le trait se dessine ; jusqu'à 85 % : il reste ; puis il s'efface.
    final draw = Curves.easeInOut.transform((t / .3).clamp(0.0, 1.0));
    final fade = t < .85 ? 1.0 : 1 - ((t - .85) / .15);
    if (draw <= 0 || fade <= 0) return;
    final w = size.width * 1.06, x0 = -size.width * .03, y = size.height - stroke * .4;
    final path = Path()
      ..moveTo(x0 + w * .025, y)
      ..cubicTo(x0 + w * .25, y - stroke * 3.2, x0 + w * .58, y - stroke * 3.6, x0 + w * .975, y - stroke * 1.4);
    final metric = path.computeMetrics().first;
    final part = metric.extractPath(0, metric.length * draw);
    canvas.drawPath(
      part,
      Paint()
        ..color = _op(const Color(0xFFFFC400), fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke.clamp(2.0, 6.0)
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_SwooshPainter old) => old.stroke != stroke;
}

Color _op(Color c, double o) => c.withAlpha((o.clamp(0.0, 1.0) * 255).round());

/// Cadre de la bannière : 16/9 sur téléphone ; sur grand écran, bandeau 18/5 si toutes les
/// bannières ont une image large, sinon une hauteur qui montre l'image entière.
class _Frame extends StatelessWidget {
  const _Frame({required this.wide, required this.allWide, required this.child});

  final bool wide;
  final bool allWide;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!wide) return AspectRatio(aspectRatio: 16 / 9, child: child);
    if (allWide) return AspectRatio(aspectRatio: 18 / 5, child: child);
    return LayoutBuilder(builder: (context, c) {
      final h = math.min(c.maxWidth * 9 / 16, MediaQuery.sizeOf(context).height * .72);
      return SizedBox(height: h, width: c.maxWidth, child: child);
    });
  }
}
