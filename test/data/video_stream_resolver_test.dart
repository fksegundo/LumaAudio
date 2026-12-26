import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/data/sources/video_stream_resolver.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class _Video implements VideoStreamInfo {
  @override
  final StreamContainer container;
  @override
  final VideoResolution videoResolution;
  @override
  final String videoCodec;
  @override
  final Uri url;
  @override
  final Bitrate bitrate;

  _Video(
    this.container,
    int height,
    this.videoCodec, {
    int kbps = 1000,
    String? id,
  }) : videoResolution = VideoResolution(height * 16 ~/ 9, height),
       bitrate = Bitrate(kbps * 1000),
       url = Uri.parse(
         'https://example.test/video/${id ?? '${container.name}-$height-$videoCodec-$kbps'}',
       );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Muxed extends _Video implements AudioStreamInfo {
  _Muxed(super.container, super.height, super.videoCodec, {super.kbps});
}

class _Audio implements AudioStreamInfo {
  @override
  final StreamContainer container;
  @override
  final Bitrate bitrate;
  @override
  final Uri url;

  _Audio(this.container, {required int kbps})
    : bitrate = Bitrate(kbps * 1000),
      url = Uri.parse('https://example.test/audio/${container.name}-$kbps');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'prefers highest resolution and pairs adaptive desktop streams with best audio',
    () {
      final videoOnly1080 = _Video(
        StreamContainer.mp4,
        1080,
        'avc1',
        kbps: 4000,
      );
      final videoOnly720 = _Video(
        StreamContainer.webM,
        720,
        'vp9',
        kbps: 1200,
      );
      final progressive360 = _Muxed(
        StreamContainer.mp4,
        360,
        'avc1',
        kbps: 600,
      );
      final audioOpus = _Audio(StreamContainer.webM, kbps: 144);
      final audioMp4 = _Audio(StreamContainer.mp4, kbps: 128);

      final built = VideoStreamResolver.buildCandidates(
        videoStreams: [progressive360, videoOnly720, videoOnly1080],
        audioStreams: [audioMp4, audioOpus],
        allowWebm: true,
        allowExternalAudio: true,
      );
      final ranked = VideoStreamResolver.rankCandidates(built);
      expect(ranked.map((c) => c.height), [1080, 720, 360]);
      expect(ranked.first.videoUrl, videoOnly1080.url);
      expect(ranked.first.audioUrl, audioOpus.url);
      expect(ranked.last.isMuxed, isTrue);
      expect(VideoStreamResolver.selectCandidates(ranked), ranked);
    },
  );

  test(
    'excludes unsupported and video-only streams when external audio is disabled',
    () {
      final muxed = _Muxed(StreamContainer.mp4, 360, 'avc1');
      final hls = _Muxed(StreamContainer.m3u8, 480, 'avc1');
      final webm = _Muxed(StreamContainer.webM, 720, 'vp9');
      final silent = _Video(StreamContainer.mp4, 1080, 'avc1');
      final audioMp4 = _Audio(StreamContainer.mp4, kbps: 128);

      final built = VideoStreamResolver.buildCandidates(
        videoStreams: [webm, muxed, hls, silent],
        audioStreams: [audioMp4],
        allowWebm: false,
        allowExternalAudio: false,
      );
      final ranked = VideoStreamResolver.rankCandidates(built);
      expect(ranked.map((c) => c.videoUrl), [hls.url, muxed.url]);
    },
  );

  test('detects YouTube Music art tracks and picks official music video', () {
    expect(
      VideoStreamResolver.isArtTrack(
        author: 'Scorpions - Topic',
        description: 'Provided to YouTube by Universal Music Group',
      ),
      isTrue,
    );
    expect(
      VideoStreamResolver.isArtTrack(
        author: 'Scorpions',
        description: 'Live at Hellfest 2022',
      ),
      isFalse,
    );

    final picked = VideoStreamResolver.pickOfficialVideoId(
      originalId: 'it9bXaOYqVE',
      title: 'Still Loving You',
      artist: 'Scorpions',
      results: const [
        OfficialVideoMatchCandidate(
          id: 'D1wI_W9RFtE',
          title: 'Scorpions - Still Loving You (Lyrics)',
          author: 'DopeMusic',
        ),
        OfficialVideoMatchCandidate(
          id: '7pOr3dBFAeY',
          title: 'Scorpions - Still Loving You (Official Video)',
          author: 'Scorpions',
        ),
        OfficialVideoMatchCandidate(
          id: 'it9bXaOYqVE',
          title: 'Still Loving You',
          author: 'Scorpions - Topic',
        ),
      ],
    );
    expect(picked, '7pOr3dBFAeY');
  });

  test('pairs mobile HLS streams into a master playlist capped at 1080p first', () {
    final hls2160 = _Video(StreamContainer.m3u8, 2160, 'avc1', kbps: 8000);
    final hls1080 = _Video(StreamContainer.m3u8, 1080, 'avc1', kbps: 4000);
    final mp4VideoOnly = _Video(StreamContainer.mp4, 1080, 'avc1', kbps: 4100);
    final hlsAudio = _Audio(StreamContainer.m3u8, kbps: 126);

    final built = VideoStreamResolver.buildCandidates(
      videoStreams: [hls2160, hls1080, mp4VideoOnly],
      audioStreams: [hlsAudio],
      allowWebm: false,
      allowExternalAudio: false,
      allowHlsExternalAudio: true,
    );
    final ranked = VideoStreamResolver.rankCandidates(
      built,
      maxPreferredHeight: 1080,
    );
    expect(ranked.map((c) => c.height), [1080, 2160]);
    expect(ranked.first.audioUrl, hlsAudio.url);
    final master = VideoStreamResolver.buildHlsMasterPlaylist(ranked.first);
    expect(master, contains('#EXT-X-MEDIA:TYPE=AUDIO'));
    expect(master, contains(hlsAudio.url.toString()));
    expect(master, contains(hls1080.url.toString()));
  });
}
