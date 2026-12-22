import 'package:wakelock_plus/wakelock_plus.dart';

import '../device.dart';

/// Garde l'écran du téléphone allumé tant qu'une vidéo est à l'écran
/// (onglet TV, lecteur de vidéo). Plusieurs endroits peuvent le demander
/// en même temps : l'écran se remet en veille seulement quand plus aucun ne le demande.
class ScreenAwake {
  static final Set<String> _holders = {};

  static void hold(String who) {
    if (!_holders.add(who) || _holders.length != 1) return;
    try {
      WakelockPlus.enable();
    } catch (_) {}
  }

  static void release(String who) {
    if (!_holders.remove(who) || _holders.isNotEmpty) return;
    // Téléviseur : l'écran reste toujours allumé (réglé au démarrage).
    if (isTvDevice) return;
    try {
      WakelockPlus.disable();
    } catch (_) {}
  }

  static void set(String who, bool on) => on ? hold(who) : release(who);
}
