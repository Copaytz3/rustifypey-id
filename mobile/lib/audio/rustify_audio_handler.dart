import 'package:audio_service/audio_service.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';

class RustifyAudioHandler extends BaseAudioHandler with SeekHandler {
  final RustifyController controller;
  String? _lastMediaUri;
  String? _lastTransportKey;

  RustifyAudioHandler(this.controller) {
    controller.addListener(_syncMediaState);
    _syncMediaState();
  }

  void _syncMediaState() {
    final snap = controller.playerState;
    final track = snap.nowPlaying;

    if (track != null && track.uri != _lastMediaUri) {
      _lastMediaUri = track.uri;
      mediaItem.add(
        MediaItem(
          id: track.uri,
          title: track.title,
          artist: track.artistNames,
          album: track.albumName,
          artUri: track.artworkUrl != null ? Uri.tryParse(track.artworkUrl!) : null,
          duration: Duration(milliseconds: snap.durationMs),
        ),
      );
    }

    final transportKey = '${track?.uri}|${snap.playing}|${snap.audioLoading}|${snap.positionMs ~/ 1000}';
    if (transportKey == _lastTransportKey) return;
    _lastTransportKey = transportKey;

    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          snap.playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: snap.audioLoading
            ? AudioProcessingState.buffering
            : (track == null ? AudioProcessingState.idle : AudioProcessingState.ready),
        playing: snap.playing,
        updatePosition: Duration(milliseconds: snap.positionMs),
      ),
    );
  }

  @override
  Future<void> play() => controller.resume();

  @override
  Future<void> pause() => controller.pause();

  @override
  Future<void> skipToNext() => controller.next();

  @override
  Future<void> skipToPrevious() => controller.previous();

  @override
  Future<void> seek(Duration position) => controller.seek(position.inMilliseconds);

  @override
  Future<void> stop() async {
    await controller.pause();
    await super.stop();
  }
}
