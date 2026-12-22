import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/brand.dart';
import '../core/widgets/responsive.dart';
import '../data/countries.dart';
import '../data/models.dart';
import '../data/providers.dart';
import 'events.dart';
import 'gallery_screen.dart';
import 'sermons_screen.dart';

/// Pays choisi (null = tous les pays, '' = International).
final _countryProvider = StateProvider.family<String?, String>((ref, org) => null);

/// Vidéos ou galerie affichée.
final _orgViewProvider = StateProvider.family<int, String>((ref, org) => 0);

/// Présentation dépliée ou non.
final _aboutOpenProvider = StateProvider.family<bool, String>((ref, org) => false);

/// Pages vitrines CCC, CIU et Kanodi (et la page CCA ouverte depuis l'accueil) :
/// grande bannière, logo, présentation, agenda, contacts, puis vidéos et galerie rangées par pays.
/// Tout le texte et les images se modifient dans la régie (« Pages CCC · CIU · Kanodi »).
class OrgScreen extends ConsumerWidget {
  const OrgScreen.ccc({super.key})
      : org = 'ccc',
        page = 'ccc',
        title = 'CCC',
        subtitle = 'Vidéos, photos et rendez-vous de la CCC.';

  const OrgScreen.ciu({super.key})
      : org = 'ciu',
        page = 'ciu',
        title = 'CIU',
        subtitle = 'Conacce International University : vidéos et photos, pays par pays.';

  const OrgScreen.kanodi({super.key})
      : org = 'kanodi',
        page = 'kanodi',
        title = 'Kanodi',
        subtitle = 'Vidéos, photos et rendez-vous de Kanodi.';

  /// Conacce Chaplains Afrique (ouverte depuis l'accueil).
  const OrgScreen.cca({super.key})
      : org = 'conacce',
        page = null,
        title = 'CCA',
        subtitle = 'Vidéos et photos de la Conacce Chaplains, pays par pays.';

  /// Rubrique des vidéos et album des photos (« ccc », « ciu », « kanodi » ou « conacce »).
  final String org;

  /// Page vitrine de la régie (null pour CCA).
  final String? page;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = page == null ? null : ref.watch(orgPageProvider(page!)).valueOrNull;
    // Une rubrique vide est masquée (pas de « … arrivent bientôt »).
    final vidsAll = ref.watch(sermonsProvider((org, null))).valueOrNull ?? const <Sermon>[];
    final picsAll = ref.watch(galleryProvider(org)).valueOrNull ?? const <GalleryPhoto>[];
    final showVideos = (info?.showVideos ?? true) && vidsAll.isNotEmpty;
    final showGallery = (info?.showGallery ?? true) && picsAll.isNotEmpty;
    var view = ref.watch(_orgViewProvider(org));
    if (!showVideos) view = 1;
    if (!showGallery) view = 0;

    final settings = ref.watch(settingsProvider).valueOrNull;
    final showCountries = switch (org) {
      'ciu' => settings?.showCountriesCiu ?? true,
      'conacce' => settings?.showCountriesCca ?? true,
      _ => true,
    };
    final country = showCountries ? ref.watch(_countryProvider(org)) : null;
    final videos = ref.watch(sermonsProvider((org, null)));
    final photos = ref.watch(galleryProvider(org));

    // Pays qui ont du contenu (vidéos ou photos) ; sans pays = International.
    final counts = <String, int>{};
    if (showVideos) {
      for (final v in videos.valueOrNull ?? const <Sermon>[]) {
        counts[v.country ?? ''] = (counts[v.country ?? ''] ?? 0) + 1;
      }
    }
    if (showGallery) {
      for (final p in photos.valueOrNull ?? const <GalleryPhoto>[]) {
        counts[p.country ?? ''] = (counts[p.country ?? ''] ?? 0) + 1;
      }
    }
    final codes = counts.keys.where((c) => c.isNotEmpty).toList()..sort((a, b) => (countryName(a) ?? a).compareTo(countryName(b) ?? b));
    final hasIntl = counts.containsKey('');
    bool keep(String? c) => country == null || (c ?? '') == country;

    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 1000 ? 5 : width >= 700 ? 4 : 3;
    final accent = _parseColor(info?.accent) ?? AppColors.sunYellow;

    Widget countryChip(String? code) {
      final selected = country == code;
      final label = code == null ? 'Tous les pays' : code.isEmpty ? 'International' : (countryName(code) ?? code);
      final flag = code == null || code.isEmpty ? '' : countryFlag(code);
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          avatar: flag.isEmpty ? null : Text(flag, style: const TextStyle(fontSize: 16)),
          label: Text(label),
          selected: selected,
          onSelected: (_) => ref.read(_countryProvider(org).notifier).state = code,
          showCheckmark: false,
          labelStyle: TextStyle(color: selected ? AppColors.navy : Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
          selectedColor: accent,
          backgroundColor: const Color(0x660B1463),
          side: BorderSide(color: selected ? Colors.transparent : const Color(0x33FFFFFF)),
          shape: const StadiumBorder(),
        ),
      );
    }

    final events = ref.watch(eventsProvider(org)).valueOrNull ?? const <AppEvent>[];
    final top = MediaQuery.paddingOf(context).top;
    final hasHero = info?.bannerUrl != null || info?.logoUrl != null;

    final header = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (hasHero)
        _Hero(info: info!, title: title, accent: accent)
      else ...[
        Text(info?.fullName ?? title, style: AppTheme.title(size: 26, weight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(info?.tagline ?? subtitle, style: const TextStyle(color: AppColors.mist, fontSize: 13, height: 1.4)),
      ],
      if (info != null) ...[
        _QuickActions(info: info, accent: accent),
        if (info.about != null) _About(org: org, text: info.about!),
        if (info.agendaItems.isNotEmpty) _Agenda(items: info.agendaItems, accent: accent),
      ],
      // Événements et annonces de cette œuvre (régie : « Agenda et annonces »)
      if (events.isNotEmpty) ...[
        const SizedBox(height: 22),
        Text('Événements et annonces', style: AppTheme.title(size: 18, weight: FontWeight.w800)),
        const SizedBox(height: 10),
        for (final e in events.take(6)) EventTile(event: e),
      ],
      if (showVideos || showGallery) ...[
        const SizedBox(height: 20),
        if (showVideos && showGallery)
          Row(children: [
            for (final (i, label) in ['Vidéos', 'Galerie'].indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: _Tab(label: label, selected: view == i, accent: accent, onTap: () => ref.read(_orgViewProvider(org).notifier).state = i)),
            ],
          ])
        else
          Text(showVideos ? 'Vidéos' : 'Galerie', style: AppTheme.title(size: 18, weight: FontWeight.w800)),
        const SizedBox(height: 12),
        if (showCountries && (codes.isNotEmpty || hasIntl) && (codes.length + (hasIntl ? 1 : 0)) > 1)
          SizedBox(
            height: 40,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              countryChip(null),
              for (final c in codes) countryChip(c),
              if (hasIntl) countryChip(''),
            ]),
          ),
        const SizedBox(height: 8),
      ],
    ]);

    List<Widget> body;
    if (!showVideos && !showGallery) {
      body = const [];
    } else if (view == 0) {
      body = videos.when(
        loading: () => [const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())))],
        error: (_, __) => [const SliverToBoxAdapter(child: _Empty('Connexion impossible pour le moment.'))],
        data: (all) {
          final items = all.where((v) => keep(v.country)).toList();
          if (items.isEmpty) return [const SliverToBoxAdapter(child: _Empty('Aucune vidéo pour ce pays.'))];
          return [
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList.builder(itemCount: items.length, itemBuilder: (_, i) => SermonTile(sermon: items[i])),
            ),
          ];
        },
      );
    } else {
      body = photos.when(
        loading: () => [const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())))],
        error: (_, __) => [const SliverToBoxAdapter(child: _Empty('Connexion impossible pour le moment.'))],
        data: (all) {
          final items = all.where((p) => keep(p.country)).toList();
          if (items.isEmpty) return [const SliverToBoxAdapter(child: _Empty('Aucune photo pour ce pays.'))];
          return [
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: columns, mainAxisSpacing: 6, crossAxisSpacing: 6),
                itemCount: items.length,
                itemBuilder: (context, i) => GestureDetector(
                  onTap: () => openPhotoViewer(context, items, i),
                  child: Hero(tag: 'photo-${items[i].id}', child: NetCover(url: items[i].imageUrl, radius: 8, icon: Icons.photo_rounded)),
                ),
              ),
            ),
          ];
        },
      );
    }

    return MaxWidth(
      maxWidth: 1100,
      child: RefreshIndicator(
        onRefresh: () async {
          if (page != null) ref.invalidate(orgPageProvider(page!));
          ref.invalidate(sermonsProvider((org, null)));
          ref.invalidate(galleryProvider(org));
          await ref.read(galleryProvider(org).future).catchError((_) => <GalleryPhoto>[]);
        },
        child: CustomScrollView(slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(20, top + (hasHero ? 12 : 18), 20, 4),
            sliver: SliverToBoxAdapter(child: header),
          ),
          ...body,
          if (info != null && info.hasContact)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              sliver: SliverToBoxAdapter(child: _Contacts(info: info, accent: accent)),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 120)),
        ]),
      ),
    );
  }
}

Color? _parseColor(String? hex) {
  final h = hex?.replaceAll('#', '').trim();
  if (h == null || h.length != 6) return null;
  final v = int.tryParse(h, radix: 16);
  return v == null ? null : Color(0xFF000000 | v);
}

Future<void> _open(String url) async {
  final uri = Uri.tryParse(url);
  if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
}

String _waLink(String v) {
  if (v.startsWith('http')) return v;
  final digits = v.replaceAll(RegExp(r'[^0-9]'), '');
  return 'https://wa.me/$digits';
}

String _withScheme(String v) => v.startsWith('http') ? v : 'https://$v';

/// Grande bannière (avec un léger zoom lent), logo rond et nom.
class _Hero extends StatefulWidget {
  const _Hero({required this.info, required this.title, required this.accent});

  final OrgPage info;
  final String title;
  final Color accent;

  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> with SingleTickerProviderStateMixin {
  late final AnimationController _zoom = AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat(reverse: true);

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: AspectRatio(
        aspectRatio: wide ? 21 / 8 : 4 / 3,
        child: Stack(fit: StackFit.expand, children: [
          if (info.bannerUrl != null)
            AnimatedBuilder(
              animation: _zoom,
              builder: (_, child) => Transform.scale(scale: 1 + .08 * Curves.easeInOut.transform(_zoom.value), child: child),
              child: NetCover(url: info.bannerUrl, radius: 0),
            )
          else
            const DecoratedBox(decoration: BoxDecoration(gradient: AppColors.cardGradient)),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x11080F43), Color(0x33080F43), Color(0xF2080F43)],
                stops: [0, .45, 1],
              ),
            ),
          ),
          Positioned(
            left: 18,
            right: 18,
            bottom: 16,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              if (info.logoUrl != null) ...[
                Container(
                  width: 64,
                  height: 64,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: widget.accent, width: 2)),
                  child: ClipOval(child: Image.network(info.logoUrl!, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox())),
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(info.name, style: TextStyle(color: widget.accent, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 2)),
                  const SizedBox(height: 2),
                  Text(info.fullName ?? widget.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(size: wide ? 28 : 22, weight: FontWeight.w800)),
                  if (info.tagline != null) ...[
                    const SizedBox(height: 4),
                    Text(info.tagline!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.mist, fontSize: 13, height: 1.35)),
                  ],
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Boutons ronds : Appeler, WhatsApp, E-mail, Itinéraire.
class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.info, required this.accent});

  final OrgPage info;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final actions = <(IconData, String, VoidCallback)>[
      if (info.phone != null) (Icons.call_rounded, 'Appeler', () => launchUrl(Uri(scheme: 'tel', path: info.phone!.replaceAll(' ', '')))),
      if (info.whatsapp != null) (Icons.chat_rounded, 'WhatsApp', () => _open(_waLink(info.whatsapp!))),
      if (info.email != null) (Icons.mail_rounded, 'E-mail', () => launchUrl(Uri(scheme: 'mailto', path: info.email))),
      if (info.mapUrl != null) (Icons.directions_rounded, 'Itinéraire', () => _open(info.mapUrl!)),
    ];
    if (actions.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Row(children: [
        for (final (i, (icon, label, onTap)) in actions.indexed) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: NavyCard(
              onTap: onTap,
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(children: [
                Icon(icon, color: accent, size: 22),
                const SizedBox(height: 4),
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ],
      ]),
    );
  }
}

/// Présentation : quelques lignes, puis « Lire la suite ».
class _About extends ConsumerWidget {
  const _About({required this.org, required this.text});

  final String org;
  final String text;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(_aboutOpenProvider(org));
    final long = text.length > 280 || '\n'.allMatches(text).length > 3;
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Présentation', style: AppTheme.title(size: 18, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          alignment: Alignment.topCenter,
          child: Text(
            text,
            maxLines: open || !long ? null : 5,
            overflow: open || !long ? TextOverflow.visible : TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.mist, fontSize: 14, height: 1.6),
          ),
        ),
        if (long)
          TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero, foregroundColor: AppColors.sunYellow),
            onPressed: () => ref.read(_aboutOpenProvider(org).notifier).state = !open,
            child: Text(open ? 'Réduire' : 'Lire la suite'),
          ),
      ]),
    );
  }
}

/// Agenda : les rendez-vous réguliers ou à venir.
class _Agenda extends StatelessWidget {
  const _Agenda({required this.items, required this.accent});

  final List<(String, String)> items;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Agenda', style: AppTheme.title(size: 18, weight: FontWeight.w800)),
        const SizedBox(height: 10),
        NavyCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(children: [
            for (final (i, (at, what)) in items.indexed) ...[
              if (i > 0) const Divider(height: 1, color: Color(0x1FFFFFFF)),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(width: 8, height: 8, margin: const EdgeInsets.only(top: 6, right: 12), decoration: BoxDecoration(color: accent, shape: BoxShape.circle)),
                  if (at.isNotEmpty) ...[
                    SizedBox(width: 120, child: Text(at, style: TextStyle(color: accent, fontWeight: FontWeight.w700, fontSize: 13, height: 1.4))),
                    const SizedBox(width: 8),
                  ],
                  Expanded(child: Text(what, style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4))),
                ]),
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}

/// Bas de page : adresse, site, réseaux.
class _Contacts extends StatelessWidget {
  const _Contacts({required this.info, required this.accent});

  final OrgPage info;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    Widget line(IconData icon, String label, String value, VoidCallback? onTap) => ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          leading: Icon(icon, color: accent),
          title: Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          subtitle: Text(value, style: const TextStyle(color: Colors.white, fontSize: 14)),
          trailing: onTap == null ? null : const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          onTap: onTap,
        );
    String host(String u) => Uri.tryParse(_withScheme(u))?.host.replaceFirst('www.', '') ?? u;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Nous trouver, nous contacter', style: AppTheme.title(size: 18, weight: FontWeight.w800)),
      const SizedBox(height: 8),
      NavyCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(children: [
          if (info.address != null) line(Icons.place_rounded, 'Adresse', info.address!, info.mapUrl == null ? null : () => _open(info.mapUrl!)),
          if (info.phone != null) line(Icons.call_rounded, 'Téléphone', info.phone!, () => launchUrl(Uri(scheme: 'tel', path: info.phone!.replaceAll(' ', '')))),
          if (info.email != null) line(Icons.mail_rounded, 'E-mail', info.email!, () => launchUrl(Uri(scheme: 'mailto', path: info.email))),
          if (info.website != null) line(Icons.language_rounded, 'Site internet', host(info.website!), () => _open(_withScheme(info.website!))),
          if (info.facebook != null) line(Icons.facebook_rounded, 'Facebook', 'Notre page Facebook', () => _open(_withScheme(info.facebook!))),
          if (info.youtube != null) line(Icons.smart_display_rounded, 'YouTube', 'Notre chaîne YouTube', () => _open(_withScheme(info.youtube!))),
        ]),
      ),
    ]);
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.label, required this.selected, required this.accent, required this.onTap});

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          height: 44,
          decoration: BoxDecoration(
            color: selected ? accent : null,
            gradient: selected ? null : AppColors.cardGradient,
            borderRadius: BorderRadius.circular(12),
            border: selected ? null : Border.all(color: const Color(0x22FFFFFF)),
          ),
          alignment: Alignment.center,
          child: Text(label, style: AppTheme.title(size: 13, color: selected ? AppColors.navy : Colors.white)),
        ),
      );
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Center(child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted))),
      );
}
