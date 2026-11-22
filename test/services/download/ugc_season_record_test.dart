// LibrePili: a downloaded 合集 episode's record (feature-logs/download-sync
// design §3.1, AC1 / AC3): under a key of its own, a record without it reads
// as before, and its group can be no other kind's.
import 'dart:convert';

import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';
import 'package:flutter_test/flutter_test.dart';

import 'download_test_support.dart';

void main() {
  const season = UgcSeasonRecord(
    id: 41001,
    title: '合集名',
    sectionId: 9,
    sectionTitle: '正片',
    order: 3,
  );

  BiliDownloadEntryInfo ugc() => fixtureEntry(recordFixtures, recordUgc);

  test('AC1: written under librepili_ugc_season and read back', () {
    final entry = ugc()..ugcSeason = season;
    final json = jsonDecode(jsonEncode(entry.toJson())) as Map<String, dynamic>;
    expect(json[UgcSeasonRecord.jsonKey], {
      'id': 41001,
      'title': '合集名',
      'section_id': 9,
      'section_title': '正片',
      'order': 3,
    });
    // bangumi's key untouched
    expect(json.containsKey('season_id'), isFalse);
    expect(BiliDownloadEntryInfo.fromJson(json).ugcSeason, season);
  });

  test('AC1: a record without it reads and writes as before', () {
    final json = readEntryJson(recordFixtures, recordUgc);
    final entry = BiliDownloadEntryInfo.fromJson(json);
    expect(entry.ugcSeason, isNull);
    expect(entry.toJson().containsKey(UgcSeasonRecord.jsonKey), isFalse);
    expect(entry.groupId, '${entry.avid}');
    expect(entry.groupTitle, entry.title);
    expect(entry.sortKey, entry.pageData!.page);
  });

  test('something else under the key reads as without', () {
    expect(UgcSeasonRecord.tryParse('x'), isNull);
    expect(UgcSeasonRecord.tryParse({'id': 'x', 'order': 1}), isNull);
    expect(UgcSeasonRecord.tryParse({'id': 1}), isNull);
  });

  test('AC3: the same number as a 合集, a bangumi season and an avid', () {
    final video = ugc();
    final inSeason = ugc()
      ..ugcSeason = UgcSeasonRecord(id: video.avid, title: 't', order: 0);
    final bangumi = fixtureEntry(recordFixtures, recordPgc);
    final sameNumber = int.parse(bangumi.seasonId!);
    final inSeason2 = ugc()
      ..ugcSeason = UgcSeasonRecord(id: sameNumber, title: 't', order: 0);
    final ids = {
      video.groupId,
      inSeason.groupId,
      bangumi.groupId,
      inSeason2.groupId,
    };
    expect(ids, hasLength(4));
    expect(inSeason.groupId, 'ugcs_${video.avid}');
  });

  test('a 合集 groups by its title and orders by episode, then part', () {
    final a = ugc()..ugcSeason = season;
    expect(a.groupTitle, '合集名');
    expect(a.sortKey, 3 * 100000 + a.pageData!.page);
    const later = UgcSeasonRecord(id: 41001, title: '合集名', order: 4);
    expect((ugc()..ugcSeason = later).sortKey, greaterThan(a.sortKey));
  });

  test('a bangumi episode keeps its season even with a record', () {
    final e = fixtureEntry(recordFixtures, recordPgc)..ugcSeason = season;
    expect(e.groupId, e.seasonId);
  });

  group('fromSeasonJson', () {
    final view = {
      'id': 5,
      'title': 'S',
      'sections': [
        {
          'id': 51,
          'title': 'one',
          'episodes': [
            {'aid': 100},
            {'aid': 101},
          ],
        },
        {
          'id': 52,
          'title': 'two',
          'episodes': [
            {'aid': 200},
          ],
        },
      ],
    };

    test('order counts across sections', () {
      expect(
        UgcSeasonRecord.fromSeasonJson(view, 200),
        const UgcSeasonRecord(
          id: 5,
          title: 'S',
          sectionId: 52,
          sectionTitle: 'two',
          order: 2,
        ),
      );
      expect(UgcSeasonRecord.fromSeasonJson(view, 101)!.order, 1);
    });

    test('not in it, or no season: null', () {
      expect(UgcSeasonRecord.fromSeasonJson(view, 999), isNull);
      expect(UgcSeasonRecord.fromSeasonJson(null, 100), isNull);
      expect(UgcSeasonRecord.fromSeasonJson({'id': 5}, 100), isNull);
    });
  });
}
