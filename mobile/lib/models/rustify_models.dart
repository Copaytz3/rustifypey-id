class TrackItem {
  final String uri;
  final String title;
  final String artistNames;
  final String? albumName;
  final String? albumUri;
  final String? artworkUrl;
  final int durationMs;
  final bool explicit;
  final bool playable;

  const TrackItem({
    required this.uri,
    required this.title,
    required this.artistNames,
    this.albumName,
    this.albumUri,
    this.artworkUrl,
    required this.durationMs,
    this.explicit = false,
    this.playable = true,
  });

  factory TrackItem.fromJson(Map<String, dynamic> j) => TrackItem(
        uri: (j['uri'] ?? '') as String,
        title: (j['title'] ?? '') as String,
        artistNames: (j['artist_names'] ?? '') as String,
        albumName: j['album_name'] as String?,
        albumUri: j['album_uri'] as String?,
        artworkUrl: j['artwork_url'] as String?,
        durationMs: (j['duration_ms'] as num?)?.toInt() ?? 0,
        explicit: (j['explicit'] as bool?) ?? false,
        playable: (j['playable'] as bool?) ?? true,
      );

  Map<String, dynamic> toJson() => {
        'uri': uri,
        'title': title,
        'artist_names': artistNames,
        'album_name': albumName,
        'album_uri': albumUri,
        'artwork_url': artworkUrl,
        'duration_ms': durationMs,
        'explicit': explicit,
        'playable': playable,
      };
}

class CardItem {
  final String uri;
  final String kind;
  final String title;
  final String subtitle;
  final String? artworkUrl;
  final bool round;
  final TrackItem? track;

  const CardItem({
    required this.uri,
    required this.kind,
    required this.title,
    required this.subtitle,
    this.artworkUrl,
    this.round = false,
    this.track,
  });

  factory CardItem.fromJson(Map<String, dynamic> j) => CardItem(
        uri: (j['uri'] ?? '') as String,
        kind: (j['kind'] ?? 'other') as String,
        title: (j['title'] ?? '') as String,
        subtitle: (j['subtitle'] ?? '') as String,
        artworkUrl: j['artwork_url'] as String?,
        round: (j['round'] as bool?) ?? false,
        track: j['track'] is Map<String, dynamic>
            ? TrackItem.fromJson(j['track'] as Map<String, dynamic>)
            : null,
      );
}

class HomeSectionData {
  final String title;
  final String subtitle;
  final String uri;
  final List<CardItem> cards;

  const HomeSectionData({
    required this.title,
    required this.subtitle,
    required this.uri,
    required this.cards,
  });

  factory HomeSectionData.fromJson(Map<String, dynamic> j) => HomeSectionData(
        title: (j['title'] ?? '') as String,
        subtitle: (j['subtitle'] ?? '') as String,
        uri: (j['uri'] ?? '') as String,
        cards: ((j['cards'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(CardItem.fromJson)
            .toList(),
      );
}

class HomeData {
  final String greeting;
  final List<HomeSectionData> sections;

  const HomeData({required this.greeting, required this.sections});

  factory HomeData.fromJson(Map<String, dynamic> j) => HomeData(
        greeting: (j['greeting'] ?? 'Rustify') as String,
        sections: ((j['sections'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(HomeSectionData.fromJson)
            .toList(),
      );
}

class SearchResults {
  final String query;
  final List<TrackItem> tracks;
  final List<CardItem> albums;
  final List<CardItem> artists;
  final List<CardItem> playlists;

  const SearchResults({
    required this.query,
    required this.tracks,
    required this.albums,
    required this.artists,
    required this.playlists,
  });

  factory SearchResults.fromJson(Map<String, dynamic> j) => SearchResults(
        query: (j['query'] ?? '') as String,
        tracks: ((j['tracks'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(TrackItem.fromJson)
            .toList(),
        albums: ((j['albums'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(CardItem.fromJson)
            .toList(),
        artists: ((j['artists'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(CardItem.fromJson)
            .toList(),
        playlists: ((j['playlists'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(CardItem.fromJson)
            .toList(),
      );
}

class DetailCollection {
  final String uri;
  final String title;
  final String subtitle;
  final String? artworkUrl;
  final List<TrackItem> tracks;

  const DetailCollection({
    required this.uri,
    required this.title,
    required this.subtitle,
    this.artworkUrl,
    required this.tracks,
  });
}

class LyricLineItem {
  final int startMs;
  final String text;

  const LyricLineItem({required this.startMs, required this.text});

  factory LyricLineItem.fromJson(Map<String, dynamic> j) => LyricLineItem(
        startMs: (j['start_ms'] as num?)?.toInt() ?? 0,
        text: (j['text'] ?? '') as String,
      );
}

class LyricsData {
  final bool synced;
  final List<LyricLineItem> lines;

  const LyricsData({required this.synced, required this.lines});

  factory LyricsData.fromJson(Map<String, dynamic> j) => LyricsData(
        synced: (j['synced'] as bool?) ?? false,
        lines: ((j['lines'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(LyricLineItem.fromJson)
            .toList(),
      );
}

class DeviceLoginInfo {
  final String deviceCode;
  final String userCode;
  final String verificationUri;
  final String? verificationUriComplete;
  final int intervalSecs;

  const DeviceLoginInfo({
    required this.deviceCode,
    required this.userCode,
    required this.verificationUri,
    this.verificationUriComplete,
    this.intervalSecs = 5,
  });

  factory DeviceLoginInfo.fromJson(Map<String, dynamic> j) => DeviceLoginInfo(
        deviceCode: (j['device_code'] ?? '') as String,
        userCode: (j['user_code'] ?? '') as String,
        verificationUri: (j['verification_uri'] ?? 'https://spotify.com/pair') as String,
        verificationUriComplete: j['verification_uri_complete'] as String?,
        intervalSecs: (j['interval'] as num?)?.toInt() ?? 5,
      );
}

class PlayerStateSnapshot {
  final TrackItem? nowPlaying;
  final String contextUri;
  final String contextLabel;
  final bool playing;
  final bool paused;
  final bool audioLoading;
  final bool shuffle;
  final String repeat;
  final int positionMs;
  final int durationMs;
  final double volume;
  final String? error;
  final List<TrackItem> upcoming;

  const PlayerStateSnapshot({
    this.nowPlaying,
    this.contextUri = '',
    this.contextLabel = '',
    this.playing = false,
    this.paused = false,
    this.audioLoading = false,
    this.shuffle = false,
    this.repeat = 'off',
    this.positionMs = 0,
    this.durationMs = 0,
    this.volume = 0.8,
    this.error,
    this.upcoming = const [],
  });

  factory PlayerStateSnapshot.fromJson(Map<String, dynamic> j) => PlayerStateSnapshot(
        nowPlaying: j['now_playing'] is Map<String, dynamic>
            ? TrackItem.fromJson(j['now_playing'] as Map<String, dynamic>)
            : null,
        contextUri: (j['context_uri'] ?? '') as String,
        contextLabel: (j['context_label'] ?? '') as String,
        playing: (j['playing'] as bool?) ?? false,
        paused: (j['paused'] as bool?) ?? false,
        audioLoading: (j['audio_loading'] as bool?) ?? false,
        shuffle: (j['shuffle'] as bool?) ?? false,
        repeat: (j['repeat'] ?? 'off') as String,
        positionMs: (j['position_ms'] as num?)?.toInt() ?? 0,
        durationMs: (j['duration_ms'] as num?)?.toInt() ?? 0,
        volume: (j['volume'] as num?)?.toDouble() ?? 0.8,
        error: j['error'] as String?,
        upcoming: ((j['upcoming'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(TrackItem.fromJson)
            .toList(),
      );
}
