// LibrePili: a downloaded 合集 is one group of the list over its videos'
// folders (feature-logs/download-sync design §3.1, AC2 / AC5): titled with
// the 合集's name, in its order, and deleted folder by folder.
import 'dart:convert';
import 'dart:io';

import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';
import 'package:PiliPlus/pages/download/controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

import 'download_test_support.dart';

const _season = UgcSeasonRecord(id: 88, title: '夹具合集', order: 5);

/// A second video of [_season], earlier in it: `170002/c_279099` (a cid no
/// fixture has: the bangumi episode's is 279003).
const _other = '170002/c_279099';

Map<String, Object?> _inSeason(Map<String, dynamic> json, {int order = 5}) =>
    json
      ..[UgcSeasonRecord.jsonKey] = UgcSeasonRecord(
        id: _season.id,
        title: _season.title,
        order: order,
      ).toJson();

void _writeOther(Directory root, {bool inSeason = true}) {
  final json = readEntryJson(listFixtures, fixtureP2)
    ..['avid'] = 170002
    ..['bvid'] = 'BV1LibrePili02'
    ..['title'] = '合集的另一个视频'
    ..['page_data'] = {
      ...readEntryJson(listFixtures, fixtureP2)['page_data'] as Map,
      'cid': 279099,
      'page': 1,
    };
  if (inSeason) _inSeason(json, order: 2);
  final dir = Directory(path.join(root.path, _other))
    ..createSync(recursive: true);
  File(path.join(dir.path, 'entry.json')).writeAsStringSync(jsonEncode(json));
}

void main() {
  group('buildDownloadPages (AC2)', () {
    BiliDownloadEntryInfo entry(String folder, {UgcSeasonRecord? season}) =>
        fixtureEntry(listFixtures, folder)..ugcSeason = season;

    test('one group per 合集, its title, its order; others as before', () {
      final p1 = entry(fixtureP1, season: _season);
      final p2 = entry(fixtureP2, season: _season);
      final other = entry(fixtureP1, season: _season.copyWithOrder(2))
        ..pageDirPath = '/elsewhere/170002';
      final bangumi = entry(fixtureS);
      final pages = buildDownloadPages([
        p2,
        bangumi,
        p1,
        other,
      ], badge: (_) => null);
      expect(pages.map((p) => p.pageId), ['ugcs_88', bangumi.groupId]);
      final group = pages.first;
      expect(group.title, '夹具合集');
      expect(group.entries, hasLength(3));
      expect({for (final e in group.entries) e.pageDirPath}, hasLength(2));
      final sorted = [...group.entries]
        ..sort((a, b) => a.sortKey.compareTo(b.sortKey));
      expect(sorted.map((e) => identical(e, other)).first, isTrue);
      expect(
        sorted.skip(1).map((e) => (e as BiliDownloadEntryInfo).pageData!.page),
        [1, 2],
      );
    });

    test('a part without the record joins its sibling\'s 合集', () {
      final p1 = entry(fixtureP1, season: _season);
      final p2 = entry(fixtureP2);
      final pages = buildDownloadPages([p2, p1], badge: (_) => null);
      expect(pages, hasLength(1));
      // in memory only (review 2 item 3)
      expect(p2.inferredSeason, _season);
      expect(p2.ugcSeason, isNull);
      expect(p2.toJson().containsKey(UgcSeasonRecord.jsonKey), isFalse);
    });

    test('no records: groups as before', () {
      final pages = buildDownloadPages([
        entry(fixtureP1),
        entry(fixtureP2),
        entry(fixtureS),
      ], badge: (e) => (e as BiliDownloadEntryInfo).ep?.seasonType);
      expect(pages.map((p) => p.pageId), ['170001', '41001']);
      expect(pages.first.title, '夹具：同一视频的两个分P');
      expect(pages.last.seasonType, isNotNull);
    });
  });

  group('deleteGroup (AC5)', () {
    late Directory storage;
    final h = DownloadHarness();

    setUpAll(() async => storage = await initDownloadStorage());
    tearDownAll(() => closeDownloadStorage(storage));
    tearDown(h.stop);

    test('a 合集 over two videos: both folders go, the bangumi stays', () async {
      await h.start(
        patch: (entry, json) => entry == fixtureS ? json : _inSeason(json),
        before: _writeOther,
      );
      final group = buildDownloadPages(
        h.service.downloadList,
        badge: (_) => null,
      ).firstWhere((p) => p.pageId == 'ugcs_88');
      expect(group.entries, hasLength(3));
      await h.service.deleteGroup(group.entries);
      expect(Directory(path.join(h.root.path, '170001')).existsSync(), isFalse);
      expect(Directory(path.join(h.root.path, '170002')).existsSync(), isFalse);
      expect(
        Directory(path.join(h.root.path, fixtureS)).existsSync(),
        isTrue,
      );
      expect(h.service.downloadList, hasLength(1));
    });

    test('a folder that also holds a listed entry outside the group keeps '
        'it', () async {
      await h.start(
        // P2 and the other video in the 合集; P1 in none (as listed, the
        // sibling rule aside: a group made by hand here)
        patch: (entry, json) => entry == fixtureP2 ? _inSeason(json) : json,
        before: _writeOther,
      );
      final p2 = h.entry(fixtureP2);
      final other = h.service.downloadList.firstWhere(
        (e) => (e as BiliDownloadEntryInfo).avid == 170002,
      );
      final bangumi = h.entry(fixtureS);
      await h.service.deleteGroup([p2, other]);
      expect(Directory(p2.entryDirPath).existsSync(), isFalse);
      expect(
        Directory(path.join(h.root.path, fixtureP1)).existsSync(),
        isTrue,
      );
      expect(Directory(path.join(h.root.path, '170002')).existsSync(), isFalse);
      expect(
        h.service.downloadList.map((e) => (e as BiliDownloadEntryInfo).cid),
        unorderedEquals([279001, bangumi.cid]),
      );
    });
  });
}

extension on UgcSeasonRecord {
  UgcSeasonRecord copyWithOrder(int order) => UgcSeasonRecord(
    id: id,
    title: title,
    sectionId: sectionId,
    sectionTitle: sectionTitle,
    order: order,
  );
}
