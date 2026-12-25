/// Modèles de données Conacce TV (tables Supabase du même nom).
library;

DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String).toLocal();

/// Conacce TV en direct (table live_stream, une seule ligne).
class LiveStream {
  const LiveStream({required this.id, required this.title, required this.isLive, this.hlsUrl, this.speaker, this.messageTitle, this.nextLiveInfo, this.nextLiveAt, this.offlineImageUrl, this.airing = true, this.source = 'obs', this.liveUrl});

  final String id;
  final String title;
  final bool isLive;
  final String? hlsUrl;
  final String? speaker;
  final String? messageTitle;
  final String? nextLiveInfo;
  final DateTime? nextLiveAt;
  final String? offlineImageUrl;

  /// Vrai seulement si OBS envoie réellement l'image (vérifié sur le flux).
  final bool airing;

  /// Source du direct : obs (OBS / vMix vers Cloudflare), youtube, facebook ou tiktok (simple lien).
  final String source;
  final String? liveUrl;

  bool get isLink => source != 'obs';

  /// Lecteur intégré pour un direct YouTube ou Facebook (TikTok n'autorise pas l'intégration d'un direct).
  /// Format de l'image du direct choisi dans la régie (« #format=9:16 » au bout du lien).
  String get liveFormat => RegExp(r'#format=(16:9|9:16|1:1)$').firstMatch(liveUrl ?? '')?.group(1) ?? '16:9';
  double get liveAspect => liveFormat == '9:16' ? 9 / 16 : liveFormat == '1:1' ? 1.0 : 16 / 9;
  String get liveLink => (liveUrl ?? '').replaceFirst(RegExp(r'#format=.*$'), '').trim();

  String? get liveEmbedUrl {
    final url = liveLink;
    if (url.isEmpty) return null;
    if (source == 'youtube') {
      final id = parseYoutubeId(url);
      return id == null ? null : 'https://www.youtube.com/embed/$id?autoplay=1&playsinline=1&rel=0&modestbranding=1';
    }
    // Facebook : démarre seul sans le son (l'iPhone bloque une vidéo d'un autre site qui démarre avec le son) ;
    // le spectateur touche le haut-parleur pour l'activer.
    if (source == 'facebook') {
      final w = liveFormat == '9:16' ? 405 : liveFormat == '1:1' ? 720 : 1280;
      return 'https://www.facebook.com/plugins/video.php?href=${Uri.encodeComponent(url)}&show_text=false&autoplay=true&width=$w&height=720';
    }
    return null;
  }

  bool get canPlay => isLive && (isLink ? (liveUrl?.trim().isNotEmpty ?? false) : airing && (hlsUrl?.isNotEmpty ?? false));

  LiveStream withAiring(bool v) => LiveStream(
        id: id, title: title, isLive: isLive, hlsUrl: hlsUrl, speaker: speaker, messageTitle: messageTitle,
        nextLiveInfo: nextLiveInfo, nextLiveAt: nextLiveAt, offlineImageUrl: offlineImageUrl, airing: v,
        source: source, liveUrl: liveUrl,
      );

  factory LiveStream.fromMap(Map<String, dynamic> m) => LiveStream(
        id: m['id'] as String,
        title: m['title'] as String? ?? 'Conacce TV',
        isLive: m['is_live'] as bool? ?? false,
        hlsUrl: m['hls_url'] as String?,
        speaker: m['speaker'] as String?,
        messageTitle: m['message_title'] as String?,
        nextLiveInfo: m['next_live_info'] as String?,
        nextLiveAt: _date(m['next_live_at']),
        offlineImageUrl: m['offline_image_url'] as String?,
        source: m['source'] as String? ?? 'obs',
        liveUrl: m['live_url'] as String?,
      );
}

/// Radio Dunamis FM (table radio, une seule ligne).
class RadioStation {
  const RadioStation({required this.id, required this.name, required this.isOnAir, this.streamUrl, this.currentShow, this.host, this.coverUrl});

  final String id;
  final String name;
  final bool isOnAir;
  final String? streamUrl;
  final String? currentShow;
  final String? host;
  final String? coverUrl;

  bool get canPlay => isOnAir && (streamUrl?.isNotEmpty ?? false);

  factory RadioStation.fromMap(Map<String, dynamic> m) => RadioStation(
        id: m['id'] as String,
        name: m['name'] as String? ?? 'Radio Dunamis FM',
        isOnAir: m['is_on_air'] as bool? ?? false,
        streamUrl: m['stream_url'] as String?,
        currentShow: m['current_show'] as String?,
        host: m['host'] as String?,
        coverUrl: m['cover_url'] as String?,
      );
}

/// Catégories de cultes.
enum SermonCategory {
  dimanche('Culte du dimanche'),
  enseignement('Enseignement'),
  priere('Prière'),
  special('Culte spécial'),
  tempsForts('Temps forts'),
  spots('Spots'),
  autre('Autre');

  /// Les catégories proposées dans l'appli (les autres restent visibles dans « Tous »).
  static const shown = [tempsForts, special, spots];

  const SermonCategory(this.label);
  final String label;

  static SermonCategory fromDb(String? v) => SermonCategory.values.firstWhere((c) => c.name == v, orElse: () => SermonCategory.autre);
}

/// Culte enregistré, publié par l'église (table sermons).
class Sermon {
  const Sermon({
    required this.id,
    required this.title,
    required this.category,
    required this.createdAt,
    this.description,
    this.speaker,
    this.preachedOn,
    this.videoUrl,
    this.audioUrl,
    this.thumbnailUrl,
    this.duration,
    this.isFeatured = false,
    this.isDownloadable = true,
    this.viewCount = 0,
    this.section = 'cultes',
    this.country,
  });

  final String id;
  final String title;
  final SermonCategory category;
  /// Pays (code ISO, ex. « BJ ») pour CCA et CIU ; vide = International.
  final String? country;
  /// « cultes » (onglet Cultes) ou « conacce » (Vidéos Conacce).
  final String section;
  final String? description;
  final String? speaker;
  final DateTime? preachedOn;
  final String? videoUrl;
  final String? audioUrl;
  final String? thumbnailUrl;
  final Duration? duration;
  final bool isFeatured;
  final bool isDownloadable;
  final int viewCount;
  final DateTime createdAt;

  bool get hasVideo => videoUrl?.isNotEmpty ?? false;

  /// Ce qu'on affiche sous le titre : la catégorie, ou « Louange » pour la musique.
  String get kindLabel => switch (section) {
        'louange' => 'Louange',
        'adoration' => 'Adoration',
        'audio' => 'Audio',
        'conacce' => category == SermonCategory.spots ? 'Spot Conacce' : 'Conacce',
        'ciu' => category == SermonCategory.spots ? 'Spot CIU' : 'CIU',
        _ => category.label,
      };

  /// Nom de la rubrique vidéo, pour les titres.
  static String sectionTitle(String section) => switch (section) { 'conacce' => 'Vidéos Conacce', 'ciu' => 'Vidéos CIU', _ => 'Cultes' };

  /// Identifiant YouTube si la vidéo est un lien YouTube.
  String? get youtubeId => parseYoutubeId(videoUrl);

  /// Lien Facebook (vidéo publique).
  bool get isFacebook {
    final host = Uri.tryParse(videoUrl?.trim() ?? '')?.host ?? '';
    return host.contains('facebook.com') || host.contains('fb.watch');
  }

  /// Vidéo hébergée sur YouTube ou Facebook : lue dans l'appli via le lecteur intégré.
  bool get isEmbed => youtubeId != null || isFacebook;

  /// Adresse du lecteur intégré (YouTube / Facebook).
  String? get embedUrl {
    final id = youtubeId;
    if (id != null) return 'https://www.youtube.com/embed/$id?autoplay=1&playsinline=1&rel=0&modestbranding=1';
    if (isFacebook) return 'https://www.facebook.com/plugins/video.php?href=${Uri.encodeComponent(videoUrl!.trim())}&show_text=false&autoplay=true';
    return null;
  }

  /// Image de la vignette : celle choisie par l'admin, sinon celle de YouTube.
  String? get coverUrl {
    if (thumbnailUrl?.isNotEmpty ?? false) return thumbnailUrl;
    final id = youtubeId;
    return id == null ? null : 'https://i.ytimg.com/vi/$id/hqdefault.jpg';
  }
  bool get hasAudio => audioUrl?.isNotEmpty ?? false;

  String? get durationLabel {
    final d = duration;
    if (d == null) return null;
    final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
    return h > 0 ? '$h h ${m.toString().padLeft(2, '0')}' : '$m:${s.toString().padLeft(2, '0')}';
  }

  factory Sermon.fromMap(Map<String, dynamic> m) => Sermon(
        id: m['id'] as String,
        title: m['title'] as String,
        category: SermonCategory.fromDb(m['category'] as String?),
        description: m['description'] as String?,
        // Vidéos Conacce et CIU : pas d'orateur ni de date de culte.
        speaker: (m['section'] ?? 'cultes') == 'cultes' ? m['speaker'] as String? : null,
        preachedOn: m['preached_on'] == null || (m['section'] ?? 'cultes') != 'cultes' ? null : DateTime.parse(m['preached_on'] as String),
        videoUrl: m['video_url'] as String?,
        audioUrl: m['audio_url'] as String?,
        thumbnailUrl: m['thumbnail_url'] as String?,
        duration: m['duration'] == null ? null : Duration(seconds: (m['duration'] as num).toInt()),
        isFeatured: m['is_featured'] as bool? ?? false,
        isDownloadable: m['is_downloadable'] as bool? ?? true,
        viewCount: (m['view_count'] as num?)?.toInt() ?? 0,
        section: m['section'] as String? ?? 'cultes',
        country: m['country'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String).toLocal(),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'category': category.name,
        'description': description,
        'speaker': speaker,
        'preached_on': preachedOn?.toIso8601String().substring(0, 10),
        'video_url': videoUrl,
        'audio_url': audioUrl,
        'thumbnail_url': thumbnailUrl,
        'duration': duration?.inSeconds,
        'is_featured': isFeatured,
        'is_downloadable': isDownloadable,
        'view_count': viewCount,
        'section': section,
        'country': country,
        'created_at': createdAt.toUtc().toIso8601String(),
      };
}

/// Œuvre d'Or : livre de l'homme de Dieu (table works).
class Work {
  const Work({required this.id, required this.title, this.subtitle, this.description, this.coverUrl, this.pdfUrl, this.pages, this.year, this.isFree = true, this.priceLabel, this.buyUrl, this.isFeatured = false});

  final String id;
  final String title;
  final String? subtitle;
  final String? description;
  final String? coverUrl;
  final String? pdfUrl;
  final int? pages;
  final int? year;
  final bool isFree;
  final String? priceLabel;
  final String? buyUrl;
  final bool isFeatured;

  bool get canRead => isFree && (pdfUrl?.isNotEmpty ?? false);

  factory Work.fromMap(Map<String, dynamic> m) => Work(
        id: m['id'] as String,
        title: m['title'] as String,
        subtitle: m['subtitle'] as String?,
        description: m['description'] as String?,
        coverUrl: m['cover_url'] as String?,
        pdfUrl: m['pdf_url'] as String?,
        pages: (m['pages'] as num?)?.toInt(),
        year: (m['year'] as num?)?.toInt(),
        isFree: m['is_free'] as bool? ?? true,
        priceLabel: m['price_label'] as String?,
        buyUrl: m['buy_url'] as String?,
        isFeatured: m['is_featured'] as bool? ?? false,
      );
}

/// Affiche de l'accueil (table home_banners).
class HomeBanner {
  const HomeBanner({
    required this.id,
    required this.title,
    required this.imageUrl,
    required this.targetType,
    this.subtitle,
    this.ctaLabel,
    this.targetId,
    this.targetUrl,
    this.side = 'none',
    this.tint,
    this.wideUrl,
    this.zone = 'home',
  });

  final String id;
  final String title;

  /// Fondu et textes : right | left | none (juste l'image).
  final String side;

  /// Couleur du fondu « r,g,b » (calculée dans la régie à partir de l'image).
  final String? tint;

  /// Version large 1800 × 500 pour ordinateur et TV.
  final String? wideUrl;

  /// home (accueil) | tv (annonces de la page TV).
  final String zone;
  final String? subtitle;
  final String imageUrl;
  final String? ctaLabel;
  final String targetType; // none | live | radio | sermon | work | url
  final String? targetId;
  final String? targetUrl;

  factory HomeBanner.fromMap(Map<String, dynamic> m) => HomeBanner(
        id: m['id'] as String,
        title: m['title'] as String? ?? '',
        subtitle: m['subtitle'] as String?,
        imageUrl: m['image_url'] as String,
        side: m['side'] as String? ?? 'none',
        tint: m['tint'] as String?,
        wideUrl: m['wide_url'] as String?,
        zone: m['zone'] as String? ?? 'home',
        ctaLabel: m['cta_label'] as String?,
        targetType: m['target_type'] as String? ?? 'none',
        targetId: m['target_id'] as String?,
        targetUrl: m['target_url'] as String?,
      );
}

/// Réglages (table app_settings, id = 1).
class AppSettings {
  const AppSettings({
    this.manOfGodName,
    this.donationUrl,
    this.whatsappUrl,
    this.facebookUrl,
    this.youtubeUrl,
    this.contactEmail,
    this.websiteUrl,
    this.showCountriesCca = true,
    this.showCountriesCiu = true,
    this.lock = const AppLock(),
    this.homeLayout = const [],
    this.services = const [],
    this.texts = const {},
    this.bannerFx = const BannerFx(),
    this.tvBannerFx = const BannerFx(anim: 'slide', interval: 5, kenburns: false),
    this.bio = Bio.standard,
  });

  /// Biographie du Général (page « Le Général », modifiable dans la régie).
  final Bio bio;

  /// Animation des bannières de l'accueil et des annonces de la page TV.
  final BannerFx bannerFx;
  final BannerFx tvBannerFx;

  /// Verrouillage de l'appli (réglé dans la régie).
  final AppLock lock;

  /// Parties de l'accueil, dans l'ordre choisi par la régie ; vide = ordre d'origine.
  final List<HomePart> homeLayout;

  /// Horaires des cultes (« Nos rendez-vous »).
  final List<ServiceTime> services;

  /// Textes de l'appli modifiés par la régie (clé → texte).
  final Map<String, String> texts;

  /// Texte réglé dans la régie, sinon [fallback].
  String text(String key, String fallback) {
    final v = texts[key]?.trim();
    return v == null || v.isEmpty ? fallback : v;
  }

  /// Parties de l'accueil à afficher, dans l'ordre. Les parties inconnues de la régie gardent l'ordre d'origine.
  List<HomePart> get homeParts {
    final list = <HomePart>[...homeLayout.where((p) => HomePart.keys.contains(p.key))];
    // Partie nouvelle (absente de l'ordre enregistré) : placée juste après sa voisine d'origine.
    for (var j = 0; j < HomePart.keys.length; j++) {
      final k = HomePart.keys[j];
      if (list.any((p) => p.key == k)) continue;
      final prev = j == 0 ? -1 : list.indexWhere((p) => p.key == HomePart.keys[j - 1]);
      list.insert(prev + 1, HomePart(k));
    }
    return list.where((p) => p.on).toList();
  }

  /// Choix de la régie : barre des pays (drapeaux) dans CCA et dans CIU.
  final bool showCountriesCca;
  final bool showCountriesCiu;

  final String? manOfGodName;
  final String? donationUrl;
  final String? whatsappUrl;
  final String? facebookUrl;
  final String? youtubeUrl;
  final String? contactEmail;
  final String? websiteUrl;

  /// Site et e-mail de la CONACCE (valeurs par défaut si non renseignés dans l'admin).
  String get website => (websiteUrl?.trim().isNotEmpty ?? false) ? websiteUrl!.trim() : 'https://conaccechaplainsafrique.com';
  String get email => (contactEmail?.trim().isNotEmpty ?? false) ? contactEmail!.trim() : 'contact@conaccechaplainsafrique.com';

  factory AppSettings.fromMap(Map<String, dynamic> m) => AppSettings(
        manOfGodName: m['man_of_god_name'] as String?,
        showCountriesCca: m['show_countries_cca'] as bool? ?? true,
        showCountriesCiu: m['show_countries_ciu'] as bool? ?? true,
        donationUrl: m['donation_url'] as String?,
        whatsappUrl: m['whatsapp_url'] as String?,
        facebookUrl: m['facebook_url'] as String?,
        youtubeUrl: m['youtube_url'] as String?,
        contactEmail: m['contact_email'] as String?,
        websiteUrl: m['website_url'] as String?,
        lock: m['app_lock'] is Map ? AppLock.fromMap(Map<String, dynamic>.from(m['app_lock'] as Map)) : const AppLock(),
        homeLayout: m['home_layout'] is List
            ? [for (final x in m['home_layout'] as List) if (x is Map && x['k'] is String) HomePart(x['k'] as String, on: x['on'] != false, title: x['title'] as String?)]
            : const [],
        services: m['services'] is List ? [for (final x in m['services'] as List) if (x is Map) ServiceTime.fromMap(Map<String, dynamic>.from(x))] : const [],
        bannerFx: m['banner_fx'] is Map ? BannerFx.fromMap(Map<String, dynamic>.from(m['banner_fx'] as Map)) : const BannerFx(),
        tvBannerFx: m['tv_banner_fx'] is Map
            ? BannerFx.fromMap(Map<String, dynamic>.from(m['tv_banner_fx'] as Map))
            : const BannerFx(anim: 'slide', interval: 5, kenburns: false),
        bio: m['bio'] is Map ? Bio.fromMap(Map<String, dynamic>.from(m['bio'] as Map)) : Bio.standard,
        texts: m['app_texts'] is Map ? {for (final e in (m['app_texts'] as Map).entries) if (e.value is String) e.key.toString(): e.value as String} : const {},
      );
}

/// Animation d'un carrousel de bannières (réglée dans la régie).
class BannerFx {
  const BannerFx({this.anim = 'fade', this.interval = 6, this.kenburns = true});

  /// fade | slide | up | zoom | wipe | blur | flip | random
  final String anim;
  final int interval;
  final bool kenburns;

  factory BannerFx.fromMap(Map<String, dynamic> m) => BannerFx(
        anim: m['anim'] as String? ?? 'fade',
        interval: ((m['interval'] as num?)?.toInt() ?? 6).clamp(3, 20),
        kenburns: m['kenburns'] != false,
      );
}

/// Verrouillage de l'appli : maintenant, ou entre deux dates.
class AppLock {
  const AppLock({this.on = false, this.at, this.until, this.message});

  final bool on;
  final DateTime? at;
  final DateTime? until;
  final String? message;

  bool activeAt(DateTime now) => on && (at == null || !now.isBefore(at!)) && (until == null || now.isBefore(until!));

  factory AppLock.fromMap(Map<String, dynamic> m) => AppLock(
        on: m['on'] == true,
        at: DateTime.tryParse(m['at'] as String? ?? ''),
        until: DateTime.tryParse(m['until'] as String? ?? ''),
        message: m['msg'] as String?,
      );
}

/// Une partie de l'accueil (clé connue de la régie, visible ou non, titre éventuel).
class HomePart {
  const HomePart(this.key, {this.on = true, this.title});

  final String key;
  final bool on;
  final String? title;

  static const keys = ['banner', 'bio', 'une', 'forts', 'tv', 'radio', 'agenda', 'rdv', 'oeuvres', 'ecouter', 'works', 'contact'];

  String titleOr(String fallback) => (title?.trim().isNotEmpty ?? false) ? title!.trim() : fallback;
}

/// Horaire de culte (jour 1 = lundi … 7 = dimanche).
class ServiceTime {
  const ServiceTime({required this.day, required this.time, required this.label, this.place});

  final int day;
  final String time;
  final String label;
  final String? place;

  static const days = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];
  String get dayLabel => days[(day - 1).clamp(0, 6)];
  String get timeLabel => time.replaceFirst(':', ' h ');

  factory ServiceTime.fromMap(Map<String, dynamic> m) => ServiceTime(
        day: (m['day'] as num?)?.toInt() ?? 7,
        time: m['time'] as String? ?? '09:00',
        label: m['label'] as String? ?? '',
        place: m['place'] as String?,
      );
}

/// Événement ou annonce (table events).
class AppEvent {
  const AppEvent({required this.id, required this.kind, required this.org, required this.title, this.startsAt, this.endsAt, this.place, this.body, this.imageUrl, this.linkUrl});

  final String id;
  final String kind; // evenement | annonce
  final String org; // conacce | ccc | ciu | kanodi
  final String title;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final String? place;
  final String? body;
  final String? imageUrl;
  final String? linkUrl;

  bool get isAnnouncement => kind == 'annonce';
  String get orgLabel => switch (org) { 'ccc' => 'CCC', 'ciu' => 'CIU', 'kanodi' => 'Kanodi', _ => 'Conacce' };

  factory AppEvent.fromMap(Map<String, dynamic> m) => AppEvent(
        id: m['id'] as String,
        kind: m['kind'] as String? ?? 'evenement',
        org: m['org'] as String? ?? 'conacce',
        title: m['title'] as String? ?? '',
        startsAt: DateTime.tryParse(m['starts_at'] as String? ?? '')?.toLocal(),
        endsAt: DateTime.tryParse(m['ends_at'] as String? ?? '')?.toLocal(),
        place: m['place'] as String?,
        body: m['body'] as String?,
        imageUrl: m['image_url'] as String?,
        linkUrl: m['link_url'] as String?,
      );
}

/// Message laissé sous la TV en direct (visible le jour même, puis archivé).
class LiveComment {
  const LiveComment({required this.id, required this.name, required this.body, required this.createdAt});

  final String id;
  final String name;
  final String body;
  final DateTime createdAt;

  factory LiveComment.fromMap(Map<String, dynamic> m) => LiveComment(
        id: m['id'] as String,
        name: (m['name'] as String?)?.trim() ?? '',
        body: (m['body'] as String?)?.trim() ?? '',
        createdAt: DateTime.tryParse(m['created_at'] as String? ?? '')?.toLocal() ?? DateTime.now(),
      );
}

/// Extrait l'identifiant d'une vidéo YouTube (watch, youtu.be, shorts, live, embed).
String? parseYoutubeId(String? url) {
  final u = Uri.tryParse(url?.trim() ?? '');
  if (u == null || u.host.isEmpty) return null;
  final host = u.host.replaceFirst('www.', '').replaceFirst('m.', '');
  if (host == 'youtu.be') return u.pathSegments.isNotEmpty ? u.pathSegments.first : null;
  if (host.endsWith('youtube.com') || host.endsWith('youtube-nocookie.com')) {
    final v = u.queryParameters['v'];
    if (v != null && v.isNotEmpty) return v;
    final seg = u.pathSegments;
    if (seg.length >= 2 && const ['shorts', 'live', 'embed', 'v'].contains(seg[0])) return seg[1];
  }
  return null;
}

/// Photo de la galerie (Conacce Chaplains ou CIU).
class GalleryPhoto {
  const GalleryPhoto({required this.id, required this.album, required this.imageUrl, this.caption, this.takenOn, this.country});

  /// Pays (code ISO) ; vide = International.
  final String? country;

  final String id;
  /// « conacce » (Conacce Chaplains) ou « ciu ».
  final String album;
  final String imageUrl;
  final String? caption;
  final DateTime? takenOn;

  factory GalleryPhoto.fromMap(Map<String, dynamic> m) => GalleryPhoto(
        id: m['id'] as String,
        album: (m['album'] as String?) ?? 'conacce',
        imageUrl: m['image_url'] as String,
        caption: m['caption'] as String?,
        takenOn: m['taken_on'] == null ? null : DateTime.tryParse(m['taken_on'] as String),
        country: m['country'] as String?,
      );
}

/// Message du mur de commentaires (page « Commentaires »).
class WallComment {
  const WallComment({required this.id, required this.name, required this.body, required this.createdAt, this.countryCode, this.visitorId, this.sermonId});

  final String id;
  final String name;
  final String body;
  final String? countryCode;
  final DateTime createdAt;

  /// Identifiant anonyme de l'appareil qui a écrit (pour « Masquer cette personne »).
  final String? visitorId;

  /// Vidéo commentée (absent : commentaire sous la TV).
  final String? sermonId;

  factory WallComment.fromMap(Map<String, dynamic> m) => WallComment(
        id: m['id'] as String,
        name: (m['name'] as String?)?.trim() ?? '',
        body: (m['body'] as String?)?.trim() ?? '',
        countryCode: m['country_code'] as String?,
        createdAt: DateTime.tryParse(m['created_at'] as String? ?? '')?.toLocal() ?? DateTime.now(),
        visitorId: m['visitor_id'] as String?,
        sermonId: m['sermon_id'] as String?,
      );
}

/// Page vitrine d'une entité de la Conacce (CCC, CIU, Kanodi), modifiée dans la régie.
class OrgPage {
  const OrgPage({
    required this.slug,
    required this.name,
    this.fullName,
    this.tagline,
    this.about,
    this.logoUrl,
    this.bannerUrl,
    this.agenda,
    this.phone,
    this.whatsapp,
    this.email,
    this.website,
    this.facebook,
    this.youtube,
    this.address,
    this.mapUrl,
    this.accent,
    this.showVideos = true,
    this.showGallery = true,
  });

  final String slug;
  final String name;
  final String? fullName;
  final String? tagline;
  final String? about;
  final String? logoUrl;
  final String? bannerUrl;
  final String? agenda;
  final String? phone;
  final String? whatsapp;
  final String? email;
  final String? website;
  final String? facebook;
  final String? youtube;
  final String? address;
  final String? mapUrl;
  final String? accent;
  final bool showVideos;
  final bool showGallery;

  /// Rendez-vous de l'agenda : une ligne = un rendez-vous ; « Dimanche 9 h — Culte » → (Dimanche 9 h, Culte).
  List<(String, String)> get agendaItems => (agenda ?? '')
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .map((l) {
        final m = RegExp(r'\s+[—–-]\s+').firstMatch(l);
        return m == null ? ('', l) : (l.substring(0, m.start).trim(), l.substring(m.end).trim());
      })
      .toList();

  bool get hasContact => [phone, whatsapp, email, website, facebook, youtube, address, mapUrl].any((v) => v != null && v.trim().isNotEmpty);

  static String? _s(Object? v) {
    final t = (v as String?)?.trim();
    return t == null || t.isEmpty ? null : t;
  }

  factory OrgPage.fromMap(Map<String, dynamic> m) => OrgPage(
        slug: m['slug'] as String,
        name: _s(m['name']) ?? (m['slug'] as String).toUpperCase(),
        fullName: _s(m['full_name']),
        tagline: _s(m['tagline']),
        about: _s(m['about']),
        logoUrl: _s(m['logo_url']),
        bannerUrl: _s(m['banner_url']),
        agenda: _s(m['agenda']),
        phone: _s(m['phone']),
        whatsapp: _s(m['whatsapp']),
        email: _s(m['email']),
        website: _s(m['website']),
        facebook: _s(m['facebook']),
        youtube: _s(m['youtube']),
        address: _s(m['address']),
        mapUrl: _s(m['map_url']),
        accent: _s(m['accent']),
        showVideos: m['show_videos'] as bool? ?? true,
        showGallery: m['show_gallery'] as bool? ?? true,
      );
}


/// Une étape du parcours (distinction, événement marquant).
class BioStep {
  const BioStep({required this.year, required this.title, this.place = '', this.body = '', this.image});

  final String year;
  final String title;
  final String place;
  final String body;
  final String? image;

  factory BioStep.fromMap(Map<String, dynamic> m) => BioStep(
        year: '${m['year'] ?? ''}',
        title: m['title'] as String? ?? '',
        place: m['place'] as String? ?? '',
        body: m['body'] as String? ?? '',
        image: (m['image'] as String?)?.trim().isEmpty ?? true ? null : (m['image'] as String).trim(),
      );
}

/// Biographie du Général d'Afrique. Les images sont soit des liens (envoyées depuis la régie),
/// soit des images livrées avec l'appli (« assets/… »).
class Bio {
  const Bio({
    required this.kicker,
    required this.name,
    required this.title,
    required this.tagline,
    required this.portrait,
    required this.portrait2,
    required this.paragraphs,
    required this.quote,
    required this.quoteBy,
    required this.stats,
    required this.steps,
    required this.gallery,
    this.on = true,
  });

  final bool on;
  final String kicker;
  final String name;
  final String title;
  final String tagline;
  final String portrait;
  final String portrait2;
  final List<String> paragraphs;
  final String quote;
  final String quoteBy;
  final List<(String, String)> stats;
  final List<BioStep> steps;
  final List<String> gallery;

  static const _a = 'assets/images/bio/';

  static const standard = Bio(
    kicker: 'Le Général d’Afrique',
    name: 'Dieunedort N. Kamdem',
    title: 'Révérend Docteur · Homme de Dieu · Coach en développement personnel',
    tagline: 'Appelé au ministère à 17 ans, honoré au Cameroun, en Haïti et à Dubaï.',
    portrait: '${_a}portrait_blanc.webp',
    portrait2: '${_a}portrait_noir.webp',
    paragraphs: [
      'Le Révérend Docteur Dieunedort Kamdem Nouga, que l’on appelle « le Général de Dieu », est un homme de Dieu camerounais. Il est devenu ministre de Dieu à l’âge de 17 ans.',
      'Pasteur et coach en management du développement personnel, il préside aussi MILAN GROUP au Cameroun. Son ministère et son action lui ont valu plusieurs distinctions, au Cameroun comme à l’étranger.',
      'En mai 2016, Télé Programme Magazine lui consacre sa couverture et le présente comme « le pasteur le plus puissant du Cameroun ».',
    ],
    quote: 'Le Seigneur m’utilise pour manifester sa miséricorde et sa grandeur.',
    quoteBy: 'Télé Programme Magazine, mai 2016',
    stats: [('17 ans', 'Son entrée au ministère'), ('4', 'Distinctions reçues'), ('3', 'Continents où il a été honoré')],
    steps: [
      BioStep(
        year: '2012',
        place: 'Cathédrale de la Foi, Yaoundé',
        title: 'Diplôme d’excellence et prix du Meilleur homme d’Église 2011',
        body: 'Deux journaux camerounais lui remettent ces deux distinctions le 5 février 2012.',
        image: '${_a}cathedrale_2012.webp',
      ),
      BioStep(
        year: '2012',
        place: 'Hilton de Yaoundé',
        title: 'Camer Foundation Awards : meilleur homme de Dieu au Cameroun',
        body: 'Édition Fotso Victor 2012, en présence des autorités politiques, administratives, diplomatiques et sportives.',
        image: '${_a}camer_2012.webp',
      ),
      BioStep(
        year: '2016',
        place: 'Cameroun',
        title: 'À la une de Télé Programme Magazine',
        body: 'Le numéro hors-série de mai 2016 lui consacre sa couverture : « Le pasteur le plus puissant du Cameroun ».',
        image: '${_a}magazine_2016.webp',
      ),
      BioStep(
        year: '2018',
        place: 'Haïti',
        title: 'Distinction honorifique pour l’impact managérial',
        body: 'Remise par les autorités le 2 juillet 2018, en présence du sénateur de la République d’Haïti, l’Honorable Rony Celestin.',
        image: '${_a}haiti_2018.webp',
      ),
      BioStep(
        year: '2021',
        place: 'Crowne Plaza Deira, Dubaï',
        title: 'Dubaï Business Awards : meilleur coach en management du développement personnel en Afrique',
        body: 'Le 9 avril 2021, parmi une trentaine de lauréats venus d’Afrique, d’Europe, du Canada et des Émirats.',
        image: '${_a}dubai_2021.webp',
      ),
    ],
    gallery: [
      '${_a}portrait_violet.webp',
      '${_a}portrait_blanc.webp',
      '${_a}portrait_noir.webp',
      '${_a}dubai_2021.webp',
      '${_a}haiti_2018.webp',
      '${_a}magazine_2016.webp',
      '${_a}camer_2012.webp',
      '${_a}cathedrale_2012.webp',
      ...added2026,
    ],
  );

  /// Photos ajoutées en décembre 2026 (galerie version 2).
  static const added2026 = [
    '${_a}camp_meeting_2026.webp',
    '${_a}portrait_fauteuil.webp',
    '${_a}archeveque.webp',
    '${_a}chancelier.webp',
    '${_a}super_sunday_3.webp',
    '${_a}excellence_summit_1.webp',
    '${_a}predication_rouge.webp',
    '${_a}benediction.webp',
    '${_a}excellence_summit_2.webp',
    '${_a}general_ceremonie.webp',
    '${_a}ceremonie_distinction.webp',
    '${_a}promotion_docteurs.webp',
    '${_a}super_sunday_1.webp',
    '${_a}super_sunday_2.webp',
    '${_a}ministere_au_sol.webp',
  ];

  factory Bio.fromMap(Map<String, dynamic> m) {
    const d = standard;
    String str(String k, String f) {
      final v = m[k];
      return v is String && v.trim().isNotEmpty ? v.trim() : f;
    }

    List<Map<String, dynamic>> maps(String k) =>
        m[k] is List ? [for (final x in m[k] as List) if (x is Map) Map<String, dynamic>.from(x)] : const [];
    final paras = m['paragraphs'] is List ? [for (final x in m['paragraphs'] as List) if (x is String && x.trim().isNotEmpty) x.trim()] : null;
    final stats = maps('stats').where((x) => '${x['value'] ?? ''}'.trim().isNotEmpty).map((x) => ('${x['value']}'.trim(), '${x['label'] ?? ''}'.trim())).toList();
    final steps = maps('steps').map(BioStep.fromMap).where((x) => x.title.isNotEmpty).toList();
    final gallery = m['gallery'] is List ? [for (final x in m['gallery'] as List) if (x is String && x.trim().isNotEmpty) x.trim()] : null;
    if (gallery != null && !((m['gallery_v'] is num) && (m['gallery_v'] as num) >= 2)) {
      for (final u in added2026) {
        if (!gallery.contains(u)) gallery.add(u);
      }
    }
    return Bio(
      on: m['on'] != false,
      kicker: str('kicker', d.kicker),
      name: str('name', d.name),
      title: str('title', d.title),
      tagline: str('tagline', d.tagline),
      portrait: str('portrait', d.portrait),
      portrait2: str('portrait2', d.portrait2),
      paragraphs: paras == null || paras.isEmpty ? d.paragraphs : paras,
      quote: m['quote'] is String ? (m['quote'] as String).trim() : d.quote,
      quoteBy: m['quote_by'] is String ? (m['quote_by'] as String).trim() : d.quoteBy,
      stats: m['stats'] is List ? stats : d.stats,
      steps: m['steps'] is List ? steps : d.steps,
      gallery: gallery ?? d.gallery,
    );
  }
}
