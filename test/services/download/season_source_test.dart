// LibrePili: where a download's 合集 record comes from (feature-logs/
// download-sync design §3.1, AC4): the download panel's 合集 — its order
// right even when a section was turned around by 倒序 — and the video's own
// answer, which the extras' intro step reads before dropping it.
import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';
import 'package:PiliPlus/models_new/video/video_detail/episode.dart';
import 'package:PiliPlus/models_new/video/video_detail/section.dart';
import 'package:PiliPlus/models_new/video/video_detail/ugc_season.dart';
import 'package:PiliPlus/pages/video/download_panel/view.dart';
import 'package:PiliPlus/services/download/download_extras.dart';
import 'package:flutter_test/flutter_test.dart';

import 'download_test_support.dart';

void main() {
  UgcSeason season({bool reversed = false}) {
    final second = SectionItem(
      id: 2,
      title: '二',
      episodes: [
        EpisodeItem(aid: 20),
        EpisodeItem(aid: 21),
        EpisodeItem(aid: 22),
      ],
    );
    if (reversed) {
      // as the 倒序 button does (pages/video/view.dart)
      second
        ..isReversed = true
        ..episodes = second.episodes!.reversed.toList();
    }
    return UgcSeason(
      id: 7,
      title: '合集',
      sections: [
        SectionItem(id: 1, title: '一', episodes: [EpisodeItem(aid: 10)]),
        second,
      ],
    );
  }

  test('the panel: order across sections', () {
    expect(
      seasonRecordOf(season(), 21),
      const UgcSeasonRecord(
        id: 7,
        title: '合集',
        sectionId: 2,
        sectionTitle: '二',
        order: 2,
      ),
    );
    expect(seasonRecordOf(season(), 10)!.order, 0);
  });

  test('the panel: a reversed section counts in its own order', () {
    expect(seasonRecordOf(season(reversed: true), 20)!.order, 1);
    expect(seasonRecordOf(season(reversed: true), 22)!.order, 3);
  });

  test('the panel: not in it, no 合集: none', () {
    expect(seasonRecordOf(season(), 99), isNull);
    expect(seasonRecordOf(null, 10), isNull);
  });

  group('the video\'s answer (intro step)', () {
    Map<String, Object?> view(int aid) => {
      'aid': aid,
      'ugc_season': {
        'id': 7,
        'title': '合集',
        'sections': [
          {
            'id': 1,
            'title': '一',
            'episodes': [
              {'aid': 170001},
              {'aid': 3},
            ],
          },
        ],
      },
    };

    test('fills a record and corrects one', () {
      final e = fixtureEntry(listFixtures, fixtureP1);
      DownloadExtras.takeSeason(e, view(e.avid));
      expect(e.ugcSeason!.order, 0);
      e.ugcSeason = const UgcSeasonRecord(id: 7, title: 'old', order: 9);
      DownloadExtras.takeSeason(e, view(e.avid));
      expect(e.ugcSeason!.title, '合集');
      expect(e.ugcSeason!.order, 0);
    });

    test('an answer without it leaves the record; bangumi untouched', () {
      final e = fixtureEntry(listFixtures, fixtureP1)
        ..ugcSeason = const UgcSeasonRecord(id: 7, title: 't', order: 1);
      DownloadExtras.takeSeason(e, {'aid': e.avid});
      expect(e.ugcSeason!.order, 1);
      final pgc = fixtureEntry(listFixtures, fixtureS);
      DownloadExtras.takeSeason(pgc, view(pgc.avid));
      expect(pgc.ugcSeason, isNull);
    });
  });
}
