import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

/// Web (iPhone, Android, ordinateur) : la vidéo YouTube / Facebook joue dans l'appli,
/// comme si elle y avait été téléchargée.
class EmbedVideo extends StatelessWidget {
  const EmbedVideo({super.key, required this.embedUrl, required this.sourceUrl, this.coverUrl, this.live = false, this.aspect = 16 / 9});

  /// Format de l'image (vertical 9:16, carré 1:1, paysage 16:9) : centrée dans l'écran 16:9.
  final double aspect;

  /// Direct : la pastille « EN DIRECT » et le nombre de vues de Facebook sont cachés sous celle de Conacce TV.
  final bool live;
  final String embedUrl;
  final String sourceUrl;
  final String? coverUrl;

  static final _registered = <String>{};

  static String _viewType(String url) {
    final type = 'conacce-embed-${url.hashCode}';
    if (_registered.add(type)) {
      ui_web.platformViewRegistry.registerViewFactory(type, (int viewId) {
        final document = globalContext['document'] as JSObject;
        final frame = document.callMethod<JSObject>('createElement'.toJS, 'iframe'.toJS);
        frame['src'] = url.toJS;
        frame.callMethod<JSAny?>('setAttribute'.toJS, 'allow'.toJS,
            'autoplay; encrypted-media; picture-in-picture; fullscreen; web-share'.toJS);
        frame.callMethod<JSAny?>('setAttribute'.toJS, 'allowfullscreen'.toJS, 'true'.toJS);
        frame.callMethod<JSAny?>('setAttribute'.toJS, 'frameborder'.toJS, '0'.toJS);
        final style = frame['style'] as JSObject;
        style['border'] = '0'.toJS;
        style['width'] = '100%'.toJS;
        style['height'] = '100%'.toJS;
        style['backgroundColor'] = '#000'.toJS;
        return frame;
      });
    }
    return type;
  }

  @override
  Widget build(BuildContext context) {
    final frame = ColoredBox(color: Colors.black, child: HtmlElementView(viewType: _viewType(embedUrl)));
    final Widget inner = !live
        ? frame
        : LayoutBuilder(builder: (context, c) {
            // Le coin haut gauche du lecteur Facebook (« EN DIRECT » + vues) est recouvert
            // par la pastille de la chaîne : les spectateurs ne voient que Conacce TV.
            final w = (c.maxWidth * .3).clamp(150.0, 320.0);
            final h = (c.maxWidth * .085).clamp(48.0, 92.0);
            return Stack(fit: StackFit.expand, children: [
              frame,
              Positioned(
                left: 0,
                top: 0,
                width: w,
                height: h,
                child: Container(
                  alignment: Alignment.centerLeft,
                  padding: EdgeInsets.only(left: h * .22),
                  decoration: const BoxDecoration(
                    color: Color(0xFF040A24),
                    borderRadius: BorderRadius.only(bottomRight: Radius.circular(16)),
                  ),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: h * .2, vertical: h * .08),
                    decoration: BoxDecoration(color: const Color(0xFFE11D2E), borderRadius: BorderRadius.circular(6)),
                    child: Text('● EN DIRECT', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: h * .26, letterSpacing: .6)),
                  ),
                ),
              ),
            ]);
          });
    // Écran 16:9 ; une image verticale ou carrée y est centrée, sans être coupée ni déformée.
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ColoredBox(
        color: Colors.black,
        child: (aspect - 16 / 9).abs() < .01 ? inner : Center(child: AspectRatio(aspectRatio: aspect, child: inner)),
      ),
    );
  }
}
