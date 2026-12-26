import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/data/models/track.dart';
import 'package:luma_audio/data/sources/ytm_innertube_client.dart';

void main() {
  test('YtmInnerTubeClient parses musicResponsiveListItemRenderer entries', () {
    final json = {
      'contents': {
        'tabbedSearchResultsRenderer': {
          'tabs': [
            {
              'tabRenderer': {
                'content': {
                  'sectionListRenderer': {
                    'contents': [
                      {
                        'musicShelfRenderer': {
                          'contents': [
                            {
                              'musicResponsiveListItemRenderer': {
                                'playlistItemData': {'videoId': 'yt_abc123'},
                                'thumbnail': {
                                  'musicThumbnailRenderer': {
                                    'thumbnail': {
                                      'thumbnails': [
                                        {
                                          'url':
                                              'https://lh3.googleusercontent.com/img=w120-h120',
                                          'width': 120,
                                        },
                                      ],
                                    },
                                  },
                                },
                                'flexColumns': [
                                  {
                                    'musicResponsiveListItemFlexColumnRenderer': {
                                      'text': {
                                        'runs': [
                                          {'text': 'Midnight City'},
                                        ],
                                      },
                                    },
                                  },
                                  {
                                    'musicResponsiveListItemFlexColumnRenderer': {
                                      'text': {
                                        'runs': [
                                          {'text': 'M83'},
                                          {'text': ' • '},
                                          {'text': 'Hurry Up, We\'re Dreaming'},
                                          {'text': ' • '},
                                          {'text': '4:03'},
                                        ],
                                      },
                                    },
                                  },
                                ],
                              },
                            },
                          ],
                        },
                      },
                    ],
                  },
                },
              },
            },
          ],
        },
      },
    };

    final tracks = YtmInnerTubeClient.parseSearchResponse(json);
    expect(tracks, hasLength(1));
    expect(tracks.first, isA<TrackModel>());
    expect(tracks.first.id, 'yt_abc123');
    expect(tracks.first.title, 'Midnight City');
    expect(tracks.first.artist, 'M83');
    expect(tracks.first.album, "Hurry Up, We're Dreaming");
    expect(tracks.first.durationMs, 243000);
    expect(tracks.first.thumbnailUrl, contains('=w1080-h1080'));
  });
}
