import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../core/analytics.dart';
import '../core/media/audio_player_service.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/brand.dart';
import '../data/models.dart';
import '../data/providers.dart';
import 'shell.dart';

/// Radio Dunamis FM : joue toute seule dès qu'on ouvre la page, comme la TV,
/// et s'arrête quand on quitte la page. Pas de bouton lecture / arrêt.
class RadioScreen extends ConsumerWidget {
  const RadioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final radio = ref.watch(radioProvider).valueOrNull;
    final audio = ref.read(audioPlayerServiceProvider);
    final state = ref.watch(audioPlayerStateProvider).valueOrNull;
    final here = ref.watch(currentTabProvider) == AppTab.radio;
    final isThis = audio.currentId == 'radio';
    final playing = isThis && (state?.playing ?? false);
    final onAir = ref.watch(radioOnAirProvider);

    Future<void> start() async {
      if (!onAir) return;
      try {
        if (audio.currentId != 'radio') {
          Analytics.radioListen();
          await audio.play(id: 'radio', url: radio!.streamUrl!, title: radio.currentShow ?? radio.name, artist: radio.name, artworkUrl: radio.coverUrl, isLive: true);
        } else if (!audio.isPlaying) {
          await audio.resume();
        }
      } catch (_) {
        // Certains navigateurs bloquent le son sans geste : un toucher sur la page relance.
      }
    }

    // Lecture automatique dès que la page Radio est à l'écran.
    if (here && onAir && !isThis) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (ref.read(currentTabProvider) == AppTab.radio && audio.currentId != 'radio') start();
      });
    }

    return Stack(fit: StackFit.expand, children: [
      // Photo du studio Dunamis, assombrie et fondue dans le fond.
      Positioned.fill(
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x00000000), Color(0x24000000), Color(0x24000000), Color(0x00000000)],
            stops: [0, .3, .65, 1],
          ).createShader(rect),
          child: const _StudioSlides(),
        ),
      ),
      GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: (here && onAir && !playing) ? start : null,
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(24, MediaQuery.paddingOf(context).top + 20, 24, 110),
            child: Column(children: [
              LightRing(
                size: 230,
                // Logo de la radio Dunamis dans le cercle lumineux.
                child: Image.asset('assets/images/dunamis_logo.png', width: 190, height: 190, fit: BoxFit.contain),
              ),
              const SizedBox(height: 8),
              if (onAir) const LiveBadge(),
              const SizedBox(height: 10),
              Text(radio?.name ?? 'Radio Dunamis FM', style: AppTheme.title(size: 21, weight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                onAir ? [radio?.currentShow, radio?.host].whereType<String>().join(' · ') : (ref.watch(settingsProvider).valueOrNull ?? const AppSettings()).text('radio_offline', 'La radio n’émet pas en ce moment.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.mist, fontSize: 13),
              ),
              const SizedBox(height: 18),
              _Equalizer(active: playing),
              const SizedBox(height: 18),
              IconButton.outlined(
                tooltip: 'Partager',
                iconSize: 22,
                style: IconButton.styleFrom(side: const BorderSide(color: Color(0x2EFFFFFF)), minimumSize: const Size(52, 52)),
                onPressed: () => Share.share('Écoutez ${radio?.name ?? 'Radio Dunamis FM'} sur l’appli Conacce Afrique !'),
                icon: const Icon(Icons.share_rounded, color: Colors.white),
              ),
              const SizedBox(height: 12),
              if (onAir)
                Text(
                  playing ? 'En écoute · quittez la page pour arrêter' : 'Touchez l’écran pour écouter',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
            ]),
          ),
        ),
      ),
    ]);
  }
}

class _Equalizer extends StatefulWidget {
  const _Equalizer({required this.active});

  final bool active;

  @override
  State<_Equalizer> createState() => _EqualizerState();
}

class _EqualizerState extends State<_Equalizer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  static const _colors = [AppColors.sunYellow, AppColors.sunYellow, AppColors.sunGold, AppColors.sunMid, AppColors.sunMid, AppColors.sunDeep, AppColors.sunOrange, AppColors.sunDeep, AppColors.sunMid, AppColors.sunGold, AppColors.sunYellow];

  @override
  void didUpdateWidget(_Equalizer old) {
    super.didUpdateWidget(old);
    widget.active ? _c.repeat(reverse: true) : _c.stop();
  }

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < _colors.length; i++)
              Container(
                width: 5,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                height: widget.active ? 8 + 28 * (((i * 37) % 10) / 10 * .5 + .5 * (i.isEven ? _c.value : 1 - _c.value)) : 6,
                decoration: BoxDecoration(color: _colors[i], borderRadius: BorderRadius.circular(3)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Photos du studio en fond, qui se succèdent doucement en fondu.
class _StudioSlides extends StatefulWidget {
  const _StudioSlides();

  @override
  State<_StudioSlides> createState() => _StudioSlidesState();
}

class _StudioSlidesState extends State<_StudioSlides> {
  static const _photos = ['assets/images/radio_fond_1.jpg', 'assets/images/radio_fond_2.jpg'];
  int _i = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted) setState(() => _i = (_i + 1) % _photos.length);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final p in _photos) {
      precacheImage(AssetImage(p), context);
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 1600),
      layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [...previous, if (current != null) current]),
      child: Image.asset(_photos[_i], key: ValueKey(_i), fit: BoxFit.cover, width: double.infinity, height: double.infinity),
    );
  }
}
