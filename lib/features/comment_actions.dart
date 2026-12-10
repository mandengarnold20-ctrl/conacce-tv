import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/analytics.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/brand.dart';
import '../data/models.dart';
import '../data/moderation.dart';

/// Petit bouton « … » sur chaque commentaire : signaler ou masquer la personne.
class CommentMoreButton extends ConsumerWidget {
  const CommentMoreButton({super.key, required this.comment});

  final WallComment comment;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Semantics(
        button: true,
        label: 'Signaler ou masquer ce message',
        child: InkResponse(
          onTap: () => showCommentActions(context, ref, comment),
          radius: 20,
          child: const Padding(
            padding: EdgeInsets.fromLTRB(8, 2, 2, 2),
            child: Icon(Icons.more_horiz_rounded, size: 20, color: AppColors.muted),
          ),
        ),
      );
}

Future<void> showCommentActions(BuildContext context, WidgetRef ref, WallComment c) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  // Gardé dès maintenant : le message (et son bouton) peut disparaître de l'écran ensuite.
  final mod = ref.read(moderationProvider.notifier);
  final choice = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: AppColors.navyDeep,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
          child: Text('Message de ${c.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(size: 15)),
        ),
        ListTile(
          leading: const Icon(Icons.flag_rounded, color: AppColors.sunGold),
          title: const Text('Signaler ce message'),
          subtitle: const Text('La régie le vérifie sous 24 heures.', style: TextStyle(color: AppColors.muted, fontSize: 12)),
          onTap: () => Navigator.pop(ctx, 'report'),
        ),
        ListTile(
          leading: const Icon(Icons.person_off_rounded, color: AppColors.sunGold),
          title: Text('Masquer les messages de ${c.name}'),
          subtitle: const Text('Vous ne verrez plus ses messages sur cet appareil.', style: TextStyle(color: AppColors.muted, fontSize: 12)),
          onTap: () => Navigator.pop(ctx, 'block'),
        ),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (choice == null || !context.mounted) return;

  if (choice == 'block') {
    await mod.block(c);
    messenger?.showSnackBar(SnackBar(
      content: Text('Les messages de ${c.name} sont masqués.'),
      action: c.visitorId == null
          ? null
          : SnackBarAction(label: 'Annuler', onPressed: () => mod.unblock(c.visitorId!)),
    ));
    return;
  }

  final reason = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: AppColors.navyDeep,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
          child: Text('Pourquoi signalez-vous ce message ?', style: AppTheme.title(size: 15)),
        ),
        for (final r in const ['Insulte ou harcèlement', 'Propos haineux', 'Contenu sexuel ou choquant', 'Publicité ou arnaque', 'Autre raison'])
          ListTile(title: Text(r), onTap: () => Navigator.pop(ctx, r)),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (reason == null) return;
  // Le message disparaît tout de suite pour la personne qui l'a signalé.
  await mod.hideComment(c.id);
  try {
    await reportComment(commentId: c.id, visitorId: await Analytics.visitorId(), reason: reason);
    messenger?.showSnackBar(const SnackBar(content: Text('Merci. Le message est signalé à la régie et masqué pour vous.')));
  } catch (_) {
    messenger?.showSnackBar(const SnackBar(content: Text('Message masqué. Le signalement n’a pas pu partir : vérifiez votre connexion.')));
  }
}

/// Avant le tout premier commentaire : les règles, à accepter une fois.
Future<bool> ensureCommentRules(BuildContext context) async {
  final p = await SharedPreferences.getInstance();
  if (p.getBool('comment_rules_ok') == true) return true;
  if (!context.mounted) return false;
  final ok = await showCommentRules(context, askAccept: true);
  if (ok) await p.setBool('comment_rules_ok', true);
  return ok;
}

/// Les règles des commentaires (avec « J'accepte » la première fois).
Future<bool> showCommentRules(BuildContext context, {bool askAccept = false}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.navyDeep,
      title: Text('Règles des commentaires', style: AppTheme.title(size: 18, weight: FontWeight.w800)),
      content: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          const Text('Les commentaires sont publics. En publiant, vous acceptez ces règles :', style: TextStyle(color: AppColors.mist, height: 1.4)),
          const SizedBox(height: 10),
          for (final r in kCommentRules)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.only(top: 6, right: 8), child: Icon(Icons.circle, size: 6, color: AppColors.sunGold)),
                Expanded(child: Text(r, style: const TextStyle(color: Colors.white, height: 1.4, fontSize: 13.5))),
              ]),
            ),
          const SizedBox(height: 4),
          GestureDetector(
            onTap: () => launchUrl(Uri.parse(kTermsUrl), mode: LaunchMode.externalApplication),
            child: const Text('Lire les conditions d’utilisation',
                style: TextStyle(color: AppColors.sunYellow, decoration: TextDecoration.underline, decorationColor: AppColors.sunYellow)),
          ),
        ]),
      ),
      actions: askAccept
          ? [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
              SizedBox(width: 150, child: SunButton(label: 'J’accepte', height: 42, onPressed: () => Navigator.pop(ctx, true))),
            ]
          : [TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Fermer'))],
    ),
  );
  return ok == true;
}

/// Section « À propos de l'appli » (page Contact) : règles, confidentialité, personnes masquées.
class AppAboutSection extends ConsumerWidget {
  const AppAboutSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mod = ref.watch(moderationProvider);
    Widget row(IconData icon, String label, VoidCallback onTap) => ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon, color: AppColors.sunGold),
          title: Text(label, style: const TextStyle(fontSize: 14)),
          trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          onTap: onTap,
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('À propos de l’appli', style: AppTheme.title(size: 18, weight: FontWeight.w800)),
      const SizedBox(height: 4),
      const Text('Conacce Afrique ne demande aucun compte et n’affiche aucune publicité.',
          style: TextStyle(color: AppColors.mist, fontSize: 13, height: 1.5)),
      const SizedBox(height: 6),
      row(Icons.forum_rounded, 'Règles des commentaires', () => showCommentRules(context)),
      row(Icons.privacy_tip_rounded, 'Politique de confidentialité',
          () => launchUrl(Uri.parse(kPrivacyUrl), mode: LaunchMode.externalApplication)),
      row(Icons.description_rounded, 'Conditions d’utilisation',
          () => launchUrl(Uri.parse(kTermsUrl), mode: LaunchMode.externalApplication)),
      if (mod.blockedVisitors.isNotEmpty)
        row(Icons.person_off_rounded, 'Personnes masquées (${mod.blockedVisitors.length})', () => _showBlocked(context)),
    ]);
  }

  void _showBlocked(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        backgroundColor: AppColors.navyDeep,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (_) => Consumer(builder: (context, ref, _) {
          final mod = ref.watch(moderationProvider);
          return SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Text('Personnes masquées', style: AppTheme.title(size: 16)),
              ),
              if (mod.blockedVisitors.isEmpty)
                const Padding(padding: EdgeInsets.all(20), child: Text('Personne n’est masqué.', style: TextStyle(color: AppColors.muted))),
              for (final id in mod.blockedVisitors)
                ListTile(
                  title: Text(mod.blockedNames[id] ?? 'Personne masquée'),
                  trailing: TextButton(
                    onPressed: () => ref.read(moderationProvider.notifier).unblock(id),
                    child: const Text('Réafficher'),
                  ),
                ),
              const SizedBox(height: 8),
            ]),
          );
        }),
      );
}
