import 'package:a2ui_kit/src/foundation/url/whatwg_url.dart';

/// How a video URL is shown: CopilotKit's `VideoSource`
/// (standard/media.tsx:619).
enum VideoSource {
  /// A YouTube video: its player, embedded.
  youtube,

  /// A video file: the kit's player.
  file,

  /// A page of a video site: a link.
  page,
}

/// A YouTube id: about 11 characters of `[A-Za-z0-9_-]`; others are refused
/// (standard/media.tsx:574-575).
final RegExp _youTubeId = RegExp(r'^[A-Za-z0-9_-]{6,20}$');

/// `parsed.hostname.replace(/^www\.|^m\./, "")`.
final RegExp _hostPrefix = RegExp(r'^www\.|^m\.');

/// The path of an embed, a short, a live video or an old player.
final RegExp _youTubePath = RegExp('^/(?:embed|shorts|live|v)/([^/]+)');

/// A video file by its extension (`VIDEO_FILE`, standard/media.tsx:601).
final RegExp _videoFile = RegExp(
  r'\.(mp4|m4v|webm|ogv|ogg|mov|m3u8|mpd)$',
  caseSensitive: false,
);

/// Video sites whose pages no player can play (`VIDEO_PAGE_HOSTS`,
/// standard/media.tsx:602-617).
const List<String> _pageHosts = [
  'youtube.com',
  'youtube-nocookie.com',
  'youtu.be',
  'vimeo.com',
  'dailymotion.com',
  'twitch.tv',
  'tiktok.com',
  'loom.com',
  'wistia.com',
  'facebook.com',
  'instagram.com',
  'x.com',
  'twitter.com',
];

/// The id of the YouTube video or short at [url], or null for another URL:
/// CopilotKit's `youTubeIdOf` (standard/media.tsx:577-597). It reads watch,
/// embed, shorts, live and youtu.be links.
String? youTubeIdOf(String url) {
  final parsed = WhatwgUrl.parse(url);
  if (parsed == null) return null;
  final host = parsed.hostname.replaceFirst(_hostPrefix, '');
  final String? id;
  if (host == 'youtu.be') {
    final path = _pathname(parsed);
    id = path.isEmpty ? '' : path.substring(1);
  } else if (host == 'youtube.com' || host == 'youtube-nocookie.com') {
    final match = _youTubePath.firstMatch(_pathname(parsed));
    id = match != null ? match[1] : _searchParam(parsed, 'v');
  } else {
    id = null;
  }
  return id != null && _youTubeId.hasMatch(id) ? id : null;
}

/// How to show the video at [url]: CopilotKit's `videoSourceOf`
/// (standard/media.tsx:621-641). A URL that does not parse is a file: the
/// player reports the failure, and a link takes its place.
VideoSource videoSourceOf(String url) {
  if (youTubeIdOf(url) != null) return VideoSource.youtube;
  final parsed = WhatwgUrl.parse(url);
  if (parsed == null) return VideoSource.file;
  if (_videoFile.hasMatch(_pathname(parsed))) return VideoSource.file;
  final host = parsed.hostname.replaceFirst(_hostPrefix, '');
  final isPage = _pageHosts.any(
    (site) => host == site || host.endsWith('.$site'),
  );
  return isPage ? VideoSource.page : VideoSource.file;
}

/// The picture YouTube shows for the video [id] (standard/media.tsx:791).
String youTubePosterUrl(String id) =>
    'https://i.ytimg.com/vi/$id/hqdefault.jpg';

/// `URL.prototype.pathname`.
String _pathname(WhatwgUrl url) => switch (url.path) {
  final List<String> segments => [
    for (final segment in segments) '/$segment',
  ].join(),
  final path => '$path',
};

/// `url.searchParams.get(name)`: the first value of [name], or null.
String? _searchParam(WhatwgUrl url, String name) {
  for (final pair in (url.query ?? '').split('&')) {
    if (pair.isEmpty) continue;
    final equals = pair.indexOf('=');
    final key = equals < 0 ? pair : pair.substring(0, equals);
    if (_formDecode(key) != name) continue;
    return equals < 0 ? '' : _formDecode(pair.substring(equals + 1));
  }
  return null;
}

/// Decodes a form-urlencoded [value]; one Dart cannot decode is kept as it
/// is (it is then no YouTube id, and no parameter's name).
String _formDecode(String value) {
  try {
    return Uri.decodeQueryComponent(value);
  } on Object {
    return value;
  }
}

// PORT STATUS: confidence=high todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/media.tsx
