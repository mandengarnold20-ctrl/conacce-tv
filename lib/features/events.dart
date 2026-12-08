import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/brand.dart';
import '../core/widgets/responsive.dart';
import '../data/models.dart';
import '../data/providers.dart';

String _when(AppEvent e) {
  final s = e.startsAt;
  if (s == null) return '';
  final day = DateFormat('EEEE d MMMM', 'fr_FR').format(s);
  final hasTime = s.hour != 0 || s.minute != 0;
  final time = hasTime ? ' · ${DateFormat('HH:mm', 'fr_FR').format(s).replaceFirst(':', ' h ')}' : '';
  final end = e.endsAt;
  if (end != null && (end.day != s.day || end.month != s.month)) {
    return 'Du ${DateFormat('d MMM', 'fr_FR').format(s)} au ${DateFormat('d MMM y', 'fr_FR').format(end)}';
  }
  return '${day[0].toUpperCase()}${day.substring(1)}$time';
}

/// Petite pastille date (jour + mois) comme sur un calendrier.
class _DateChip extends StatelessWidget {
  const _DateChip(this.e);

  final AppEvent e;

  @override
  Widget build(BuildContext context) {
    final s = e.startsAt;
    return Container(
      width: 52,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: s == null
          ? const Icon(Icons.campaign_rounded, color: AppColors.navy)
          : Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${s.day}', style: AppTheme.title(size: 20, weight: FontWeight.w800, color: AppColors.navy)),
              Text(DateFormat('MMM', 'fr_FR').format(s).replaceAll('.', '').toUpperCase(),
                  style: const TextStyle(color: AppColors.live, fontSize: 11, fontWeight: FontWeight.w700)),
            ]),
    );
  }
}

void openEvent(BuildContext context, AppEvent e) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.navy,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: .75,
      maxChildSize: .95,
      builder: (context, scroll) => ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(20, 12, 20, 30), children: [
        Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(2)))),
        const SizedBox(height: 14),
        if (e.imageUrl != null) ...[
          AspectRatio(aspectRatio: 16 / 9, child: NetCover(url: e.imageUrl, radius: 16, icon: Icons.event_rounded)),
          const SizedBox(height: 14),
        ],
        Text('${e.isAnnouncement ? 'Annonce' : 'Événement'} · ${e.orgLabel}'.toUpperCase(),
            style: const TextStyle(color: AppColors.sunYellow, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: .6)),
        const SizedBox(height: 6),
        Text(e.title, style: AppTheme.title(size: 22, weight: FontWeight.w800)),
        const SizedBox(height: 10),
        if (e.startsAt != null)
          Row(children: [
            const Icon(Icons.event_rounded, size: 18, color: AppColors.mist),
            const SizedBox(width: 8),
            Expanded(child: Text(_when(e), style: const TextStyle(color: AppColors.mist))),
          ]),
        if (e.place != null && e.place!.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(children: [
            const Icon(Icons.place_rounded, size: 18, color: AppColors.mist),
            const SizedBox(width: 8),
            Expanded(child: Text(e.place!, style: const TextStyle(color: AppColors.mist))),
          ]),
        ],
        if (e.body != null && e.body!.trim().isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(e.body!, style: const TextStyle(fontSize: 15, height: 1.5)),
        ],
        if (e.linkUrl != null) ...[
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () => launchUrl(Uri.parse(e.linkUrl!), mode: LaunchMode.externalApplication),
            style: FilledButton.styleFrom(backgroundColor: AppColors.sunYellow, foregroundColor: AppColors.navy, padding: const EdgeInsets.symmetric(vertical: 14)),
            icon: const Icon(Icons.open_in_new_rounded),
            label: const Text('En savoir plus', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ]),
    ),
  );
}

/// Carte d'un événement (ligne horizontale de l'accueil).
class EventCard extends StatelessWidget {
  const EventCard({super.key, required this.event});

  final AppEvent event;

  @override
  Widget build(BuildContext context) {
    final e = event;
    return NavyCard(
      onTap: () => openEvent(context, e),
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AspectRatio(
          aspectRatio: 16 / 8,
          child: Stack(fit: StackFit.expand, children: [
            NetCover(url: e.imageUrl, radius: 18, icon: e.isAnnouncement ? Icons.campaign_rounded : Icons.event_rounded),
            Positioned(left: 10, top: 10, child: _DateChip(e)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(size: 14, weight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text([if (e.startsAt != null) _when(e), if (e.place != null && e.place!.trim().isNotEmpty) e.place!, if (e.startsAt == null) e.orgLabel].join(' · '),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.mist, fontSize: 12)),
          ]),
        ),
      ]),
    );
  }
}

/// Ligne horizontale d'événements (accueil).
class EventRow extends StatelessWidget {
  const EventRow({super.key, required this.items});

  final List<AppEvent> items;

  @override
  Widget build(BuildContext context) {
    final w = (MediaQuery.sizeOf(context).width * .72).clamp(240.0, 320.0);
    return SizedBox(
      height: w * 8 / 16 + 78,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: items.length.clamp(0, 10),
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) => SizedBox(width: w, child: EventCard(event: items[i])),
      ),
    );
  }
}

/// Événement en liste (page Agenda, pages des œuvres).
class EventTile extends StatelessWidget {
  const EventTile({super.key, required this.event});

  final AppEvent event;

  @override
  Widget build(BuildContext context) {
    final e = event;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: NavyCard(
        onTap: () => openEvent(context, e),
        child: Row(children: [
          _DateChip(e),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(size: 14, weight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text([if (e.startsAt != null) _when(e), if (e.place != null && e.place!.trim().isNotEmpty) e.place!, e.orgLabel].join(' · '),
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.mist, fontSize: 12)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        ]),
      ),
    );
  }
}

/// Page « Agenda et annonces » : tout l'agenda à venir.
class EventsScreen extends ConsumerWidget {
  const EventsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(eventsProvider(null));
    return MaxWidth(
      maxWidth: 800,
      child: events.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(child: Text('Connexion impossible pour le moment.')),
        data: (items) => items.isEmpty
            ? const Center(child: Text('Aucun événement à venir pour le moment.', style: TextStyle(color: AppColors.mist)))
            : ListView(
                padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + kToolbarHeight + 8, 20, 40),
                children: [for (final e in items) EventTile(event: e)],
              ),
      ),
    );
  }
}
