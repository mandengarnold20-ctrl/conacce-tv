import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models.dart';
import 'providers.dart';

/// Adresses publiques des textes légaux (publiés avec le site web).
const kPrivacyUrl = 'https://mandengarnold20-ctrl.github.io/conacce-tv/confidentialite.html';
const kTermsUrl = 'https://mandengarnold20-ctrl.github.io/conacce-tv/conditions.html';

/// Ce que la personne a choisi de ne plus voir sur cet appareil :
/// les personnes masquées et les commentaires qu'elle a signalés.
class ModerationState {
  const ModerationState({this.blockedVisitors = const {}, this.blockedNames = const {}, this.hiddenComments = const {}});

  final Set<String> blockedVisitors;

  /// Prénom affiché de chaque personne masquée (pour la liste « Personnes masquées »).
  final Map<String, String> blockedNames;
  final Set<String> hiddenComments;

  bool hides(WallComment c) =>
      hiddenComments.contains(c.id) || (c.visitorId != null && blockedVisitors.contains(c.visitorId));
}

class ModerationNotifier extends StateNotifier<ModerationState> {
  ModerationNotifier() : super(const ModerationState()) {
    _load();
  }

  static const _kVisitors = 'blocked_visitors';
  static const _kNames = 'blocked_names';
  static const _kComments = 'hidden_comments';

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final names = <String, String>{};
    for (final e in p.getStringList(_kNames) ?? const <String>[]) {
      final i = e.indexOf('|');
      if (i > 0) names[e.substring(0, i)] = e.substring(i + 1);
    }
    state = ModerationState(
      blockedVisitors: {...?p.getStringList(_kVisitors)},
      blockedNames: names,
      hiddenComments: {...?p.getStringList(_kComments)},
    );
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_kVisitors, state.blockedVisitors.toList());
    await p.setStringList(_kNames, [for (final e in state.blockedNames.entries) '${e.key}|${e.value}']);
    // On garde les 500 derniers commentaires signalés.
    final hidden = state.hiddenComments.toList();
    await p.setStringList(_kComments, hidden.length > 500 ? hidden.sublist(hidden.length - 500) : hidden);
  }

  /// « Masquer cette personne » : plus aucun de ses messages ne s'affiche sur cet appareil.
  Future<void> block(WallComment c) async {
    if (c.visitorId == null) return hideComment(c.id);
    state = ModerationState(
      blockedVisitors: {...state.blockedVisitors, c.visitorId!},
      blockedNames: {...state.blockedNames, c.visitorId!: c.name},
      hiddenComments: state.hiddenComments,
    );
    await _save();
  }

  Future<void> unblock(String visitorId) async {
    state = ModerationState(
      blockedVisitors: {...state.blockedVisitors}..remove(visitorId),
      blockedNames: {...state.blockedNames}..remove(visitorId),
      hiddenComments: state.hiddenComments,
    );
    await _save();
  }

  Future<void> hideComment(String id) async {
    state = ModerationState(
      blockedVisitors: state.blockedVisitors,
      blockedNames: state.blockedNames,
      hiddenComments: {...state.hiddenComments, id},
    );
    await _save();
  }
}

final moderationProvider = StateNotifierProvider<ModerationNotifier, ModerationState>((ref) => ModerationNotifier());

/// Le mur de commentaires, sans les personnes masquées ni les messages signalés.
final shownWallCommentsProvider = Provider.autoDispose<AsyncValue<List<WallComment>>>((ref) {
  final mod = ref.watch(moderationProvider);
  return ref.watch(wallCommentsProvider).whenData((list) => list.where((c) => !mod.hides(c)).toList());
});

/// Les commentaires d'une vidéo, sans les personnes masquées ni les messages signalés.
final shownVideoCommentsProvider = Provider.autoDispose.family<AsyncValue<List<WallComment>>, String>((ref, sermonId) {
  final mod = ref.watch(moderationProvider);
  return ref.watch(videoCommentsProvider(sermonId)).whenData((list) => list.where((c) => !mod.hides(c)).toList());
});

/// Signale un commentaire à la régie. À 3 signalements, il est masqué pour tout le monde.
Future<void> reportComment({required String commentId, required String visitorId, String? reason}) async {
  await Supabase.instance.client.rpc('report_comment', params: {
    'p_comment': commentId,
    'p_visitor': visitorId,
    'p_reason': reason,
  });
}

/// Règles affichées avant le premier commentaire (exigées par Google Play et l'App Store).
const kCommentRules = [
  'Respectez chacun : aucune insulte, moquerie, menace ni propos haineux (origine, religion, sexe…).',
  'Aucun contenu sexuel, violent ou choquant.',
  'Pas de publicité, de liens ni de numéros de téléphone : les liens sont refusés automatiquement.',
  'Ne publiez pas d’informations personnelles sur vous ou sur d’autres personnes.',
  'Tolérance zéro : un message contraire à ces règles est supprimé et son auteur peut être exclu définitivement.',
  'Chacun peut signaler un message ou masquer une personne (bouton « … » sur chaque message). La régie traite les signalements sous 24 heures.',
];
