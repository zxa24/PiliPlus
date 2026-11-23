// LibrePili: review 5 of 「同步弹幕和评论」 (feature-logs/download-sync),
// one test or more per item: the danmaku XML read as XML (1); a video's
// merged comments let go of whenever its last waiting part leaves (2); a
// run's cleanup takes only its own queue entries (3); the read-back loops
// over a copy of the list (4); the pause between videos kept across runs
// (5); a page folder kept while an entry in it is being made (6); a
// re-download no longer passed over as deleted (7); a 合集 record this
// build cannot read kept (8); unreadable parts no image source (9); a
// folder gone without a delete is a failure (10); the page info without
// its unread folder list (11). Fake networks: no requests.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:PiliPlus/grpc/bilibili/community/service/dm/v1.pb.dart';
import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';
import 'package:PiliPlus/models_new/download/download_info.dart';
import 'package:PiliPlus/services/download/download_extras.dart';
import 'package:PiliPlus/services/download/download_service.dart';
import 'package:PiliPlus/services/download/download_sync.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

import 'download_test_support.dart';

Map<String, dynamic> _season(int aid) => {
  'ugc_season': {
    'id': 88,
    'title': '夹具合集',
    'sections': [
      {
        'id': 1,
        'episodes': [
          {'aid': aid},
        ],
      },
    ],
  },
};

class _Net implements SyncNetwork {
  /// Each call, with when it was made.
  final calls = <({String call, DateTime at})>[];
  Completer<void>? danmakuGate;
  int? gateCid;
  Map<String, dynamic>? viewAnswer = {};

  /// What the comments answer holds.
  List<Map<String, Object?>> answer = [
    {'rpid': 1, 'like': 10, 'pb': ''},
  ];

  Iterable<String> get names => calls.map((c) => c.call);

  @override
  Future<DmSegMobileReply> danmaku(
    BiliDownloadEntryInfo entry,
    Future<void> Function() beforeRequest,
  ) async {
    await beforeRequest();
    calls.add((call: 'danmaku ${entry.cid}', at: DateTime.now()));
    if (entry.cid == gateCid) await danmakuGate!.future;
    return DmSegMobileReply(
      elems: [DanmakuElem(id: Int64(entry.cid), content: 'd')],
    );
  }

  @override
  Future<List<Map<String, Object?>>?> comments(
    BiliDownloadEntryInfo entry,
    String folder,
    void Function() check,
    bool Function() cancelled,
  ) async {
    calls.add((call: 'comments ${entry.avid}', at: DateTime.now()));
    return answer;
  }

  @override
  Future<Map<String, dynamic>?> view(BiliDownloadEntryInfo entry) async {
    calls.add((call: 'view ${entry.avid}', at: DateTime.now()));
    return viewAnswer;
  }
}

void main() {
  late Directory storage;
  setUpAll(() async => storage = await initDownloadStorage());
  tearDownAll(() => closeDownloadStorage(storage));

  group('item 1: the danmaku XML read as XML', () {
    const head = '<?xml version="1.0" encoding="UTF-8"?>\n<i>';
    List<DanmakuElem>? read(String body) =>
        DownloadExtras.xmlToDanmakuStrict('$head$body</i>\n');

    test('CDATA: its text as it is', () {
      final got = read(
        '<d p="1.0,1,25,16777215"><![CDATA[<b>hi</b> &amp;]]></d>',
      );
      expect(got!.single.content, '<b>hi</b> &amp;');
    });

    test('a commented-out <d> is no danmaku', () {
      final got = read(
        '<!-- <d p="9.0,1,25,1">old</d> -->'
        '<d p="1.0,1,25,1">kept<!-- a note --></d>',
      );
      expect(got!.map((e) => e.content), ['kept']);
    });

    test('entities and character references; either quote', () {
      final got = read(
        "<d p='1.0,1,25,1'>a&amp;b&lt;&gt;&quot;&apos; &#20013;&#x6587;</d>",
      );
      expect(got!.single.content, 'a&b<>"\' 中文');
    });

    test('our own files read back as they were written', () {
      final elems = [
        DanmakuElem(
          id: Int64(7),
          content: 'x & <y> "z"',
          progress: 1500,
          mode: 1,
          fontsize: 25,
          color: 16777215,
          ctime: Int64(1761000000),
          midHash: 'abc',
        ),
      ];
      final got = DownloadExtras.xmlToDanmakuStrict(
        DownloadExtras.danmakuToXml(elems, cid: 1),
      );
      expect(got!.single.content, 'x & <y> "z"');
      expect(got.single.progress, 1500);
      expect(DownloadSync.danmakuKey(got.single), 'i7');
    });

    test('what it does not understand: not read at all', () {
      for (final body in [
        // a DOCTYPE can make up entities
        '<!DOCTYPE i>',
        // an entity XML does not have
        '<d p="1.0,1,25,1">&nbsp;</d>',
        // an element it does not know
        '<ds><d p="1.0,1,25,1">a</d></ds>',
        // an element inside a danmaku
        '<d p="1.0,1,25,1">a<b>c</b></d>',
        // a processing instruction
        '<?php x ?>',
        // text outside the elements
        'stray',
        // a <d> without p, a p that does not read
        '<d>a</d>',
        '<d p="x,1,25,1">a</d>',
        // cut short
        '<d p="1.0,1,25,1">a',
        // `--` inside a comment
        '<!-- a -- b -->',
      ]) {
        expect(read(body), isNull, reason: body);
      }
      expect(
        DownloadExtras.xmlToDanmakuStrict('$head<d p="1.0,1,25,1">a</d>'),
        isNull,
        reason: 'root not closed',
      );
    });
  });

  test('item 8: a 合集 record this build cannot read stays on disk; one it '
      'reads and the app dropped goes', () {
    final e = fixtureEntry(listFixtures, fixtureP1)..ugcSeason = null;
    final later = {'id': 'from a later build', 'kind': 'v2'};
    expect(
      e.toJsonOver({...e.toJson(), UgcSeasonRecord.jsonKey: later}),
      containsPair(UgcSeasonRecord.jsonKey, later),
    );
    expect(
      e
          .toJsonOver({
            ...e.toJson(),
            UgcSeasonRecord.jsonKey: const UgcSeasonRecord(
              id: 1,
              title: 't',
              order: 0,
            ).toJson(),
          })
          .containsKey(UgcSeasonRecord.jsonKey),
      isFalse,
    );
  });

  test('item 11: a page is its entries; their folders come from them', () {
    final p1 = fixtureEntry(listFixtures, fixtureP1);
    final page = DownloadPageInfo(
      pageId: p1.groupId,
      title: p1.groupTitle,
      cover: '',
      sortKey: 0,
      entries: [p1],
    );
    expect(page.entries.single.pageDirPath, p1.pageDirPath);
  });

  group('the service', () {
    final h = DownloadHarness();
    late _Net net;

    setUp(() async {
      net = _Net();
      DownloadService.syncNetworkForTest = net;
      DownloadService.syncPausesForTest = (
        between: Duration.zero,
        requests: Duration.zero,
      );
      await GStorage.setting.putAll({
        SettingBoxKey.dlSaveDanmakuXml: false,
        SettingBoxKey.dlSaveDanmakuAss: false,
      });
    });
    tearDown(() async {
      await h.stop();
      DownloadService.syncNetworkForTest = null;
      DownloadService.syncPausesForTest = null;
      DownloadService.syncReadBackGateForTest = null;
      DownloadService.createGateForTest = null;
    });

    String exportOf(String name) => path.join(h.root.path, name);
    final p1Name = path.basename(fixtureP1);
    final p2Name = path.basename(fixtureP2);
    File commentsOf(String name) =>
        File(path.join(exportOf(name), '$name.comments.json'));

    Future<void> start({
      Map<String, Object?> Function(String entry, Map<String, dynamic> json)?
      patch,
      void Function(Directory root)? before,
    }) async {
      await h.start(
        patch: (entry, json) {
          if (entry != fixtureS) {
            final name = path.basename(entry);
            json['merged_path'] = path.join(exportOf(name), '$name.mp4');
          }
          return patch?.call(entry, json) ?? json;
        },
        before: (root) {
          for (final name in [p1Name, p2Name]) {
            Directory(exportOf(name)).createSync(recursive: true);
            File(path.join(exportOf(name), '$name.mp4')).writeAsStringSync('v');
          }
          before?.call(root);
        },
      );
      await h.service.knownReadForTest;
    }

    /// A third part of 170001 (cid 279099), its export folder made when
    /// [export].
    void third(Directory root, {bool export = true}) {
      final json = jsonDecode(
        File(
          path.join(root.path, fixtureP1, 'entry.json'),
        ).readAsStringSync(),
      ) as Map<String, dynamic>;
      final dir = Directory(path.join(root.path, '170001', 'c_279099'))
        ..createSync(recursive: true);
      File(
        path.join(dir.path, PathUtils.danmakuName),
      ).writeAsBytesSync(const []);
      File(path.join(dir.path, 'entry.json')).writeAsStringSync(
        jsonEncode({
          ...json,
          'page_data': {...json['page_data'] as Map, 'cid': 279099, 'page': 3},
          'merged_path': path.join(exportOf('c_279099'), 'c_279099.mp4'),
        }),
      );
      if (export) {
        Directory(exportOf('c_279099')).createSync();
        File(
          path.join(exportOf('c_279099'), 'c_279099.mp4'),
        ).writeAsStringSync('v');
      }
    }

    /// Holds the bangumi episode's danmaku: the runs go on meanwhile.
    Completer<void> holdBangumi() {
      final gate = Completer<void>();
      net
        ..gateCid = h.entry(fixtureS).cid
        ..danmakuGate = gate;
      return gate;
    }

    test('item 2: a part without its video folder skips the comments and '
        'still lets them go', () async {
      await start(
        patch: (entry, json) =>
            entry == fixtureP2 ? (json..remove('merged_path')) : json,
      );
      final p1 = h.entry(fixtureP1);
      final s = h.entry(fixtureS);
      final gate = holdBangumi();
      final run = h.service.syncEntries([p1, h.entry(fixtureP2), s]);
      await until(() => net.names.contains('danmaku ${s.cid}'));
      expect(h.service.syncCommentsHeldForTest(p1.avid), isFalse);
      gate.complete();
      await run;
    });

    test('item 2: the last waiting part deleted lets them go', () async {
      await start();
      final p1 = h.entry(fixtureP1);
      final s = h.entry(fixtureS);
      final gate = holdBangumi();
      final run = h.service.syncEntries([p1, s, h.entry(fixtureP2)]);
      await until(() => net.names.contains('danmaku ${s.cid}'));
      expect(h.service.syncCommentsHeldForTest(p1.avid), isTrue);
      await h.service.deleteDownload(
        entry: h.entry(fixtureP2),
        removeList: true,
      );
      expect(h.service.syncCommentsHeldForTest(p1.avid), isFalse);
      gate.complete();
      await run;
    });

    test(
      'item 3: a run\'s cleanup leaves a key another run queued since',
      () async {
        await start(
          patch: (entry, json) => entry == fixtureS
              ? (json..['merged_path'] = path.join(exportOf('s'), 's.mp4'))
              : json,
        );
        final p1 = h.entry(fixtureP1);
        final p2 = h.entry(fixtureP2);
        net
          ..gateCid = p2.cid
          ..danmakuGate = Completer<void>();
        final first = h.service.syncEntries([p1, p2]);
        await until(() => net.names.contains('danmaku ${p2.cid}'));
        // the chain held after the first run, then P1 queued again
        final extras = Completer<void>();
        h.exportGate = (_) => extras.future;
        h.service.queueExtrasForTest(h.entry(fixtureS));
        final second = h.service.syncEntries([h.entry(fixtureP1)]);
        net.danmakuGate!.complete();
        await first;
        expect(h.service.syncState.value.queued, contains(p1.key));
        expect(h.service.syncState.value.pending(p1.key), isTrue);
        extras.complete();
        await second;
        expect(
          net.names.where((c) => c == 'danmaku ${p1.cid}'),
          hasLength(2),
        );
      },
    );

    test('item 4: the list changing while the comments are read back from '
        'the parts', () async {
      await start(before: third);
      Directory(exportOf(p2Name)).renameSync('${exportOf(p2Name)}.away');
      final gate = holdBangumi();
      final first = h.service.syncEntries([h.entry(fixtureP1)]);
      final held = h.service.syncEntries([h.entry(fixtureS)]);
      await first;
      // P1's and the third part's copies changed since: the read-back
      // goes past each of them to the next, and finds none
      for (final name in [p1Name, 'c_279099']) {
        commentsOf(name).writeAsStringSync(
          jsonEncode({
            'format': 'librepili-comments-2',
            'title': name,
            'fetchedAt': '2026-11-22T10:00:00.000',
            'comments': [
              {'rpid': 99, 'pb': ''},
            ],
          }),
        );
      }
      Directory('${exportOf(p2Name)}.away').renameSync(exportOf(p2Name));
      // the first read held while an entry leaves the list
      var reads = 0;
      final bangumi = h.entry(fixtureS);
      DownloadService.syncReadBackGateForTest = () async {
        if (reads++ == 0) h.service.downloadList.remove(bangumi);
      };
      final later = h.service.syncEntries([h.entry(fixtureP2)]);
      gate.complete();
      await held;
      await later;
      expect(reads, 2);
      expect(h.toasts.last, '同步完成');
      // none left as it was: fetched again
      expect(net.names.where((c) => c.startsWith('comments')), hasLength(2));
      expect(commentsOf(p2Name).existsSync(), isTrue);
    });

    test('item 5: the pause between videos also between runs', () async {
      await start();
      DownloadService.syncPausesForTest = (
        between: const Duration(milliseconds: 300),
        requests: Duration.zero,
      );
      final p1 = h.entry(fixtureP1);
      final s = h.entry(fixtureS);
      final first = h.service.syncEntries([p1]);
      final second = h.service.syncEntries([s]);
      await first;
      await second;
      final lastOfFirst = net.calls
          .where((c) => !c.call.endsWith('${s.cid}'))
          .map((c) => c.at)
          .reduce((a, b) => a.isAfter(b) ? a : b);
      final firstOfSecond = net.calls
          .firstWhere((c) => c.call == 'danmaku ${s.cid}')
          .at;
      expect(
        firstOfSecond.difference(lastOfFirst),
        greaterThanOrEqualTo(const Duration(milliseconds: 280)),
      );
    });

    test('item 6: a delete while an entry is made in the page folder keeps '
        'the folder; the entry is made', () async {
      h.onTransport = (_) {};
      await start();
      final p1 = h.entry(fixtureP1);
      final json = readEntryJson(h.root.path, fixtureP1);
      final made = BiliDownloadEntryInfo.fromJson({
        ...json,
        'is_completed': false,
        'downloaded_bytes': 0,
        'page_data': <String, dynamic>{
          ...json['page_data'] as Map,
          'cid': 279050,
          'page': 5,
        },
      });
      final gate = Completer<void>();
      DownloadService.createGateForTest = () => gate.future;
      final create = h.service.createDownloadForTest(made);
      final folder = Directory(path.join(p1.pageDirPath, 'c_279050'));
      await until(folder.existsSync);
      await h.service.deleteGroup([p1, h.entry(fixtureP2)]);
      expect(folder.existsSync(), isTrue);
      gate.complete();
      await create;
      expect(File(path.join(folder.path, 'entry.json')).existsSync(), isTrue);
      expect(hasKey(h.service.waitDownloadQueue, keyOf(made)), isTrue);
    });

    test('item 7: a part deleted and downloaded again during a run is '
        'synced, not passed over', () async {
      await start();
      final p1 = h.entry(fixtureP1);
      net
        ..viewAnswer = _season(p1.avid)
        ..gateCid = p1.cid
        ..danmakuGate = Completer<void>();
      final run = h.service.syncEntries([p1]);
      await until(() => net.names.contains('danmaku ${p1.cid}'));
      final old = h.entry(fixtureP2);
      await h.service.deleteDownload(entry: old, removeList: true);
      final again = fixtureEntry(listFixtures, fixtureP2)
        ..isCompleted = false
        ..downloadedBytes = 0
        ..entryDirPath = old.entryDirPath
        ..pageDirPath = old.pageDirPath
        ..mergedPath = old.mergedPath;
      await h.service.addDownload(again);
      await until(
        () =>
            hasKey(h.service.downloadList, keyOf(again)) &&
            h.entry(fixtureP2).isCompleted,
      );
      net.danmakuGate!.complete();
      await run;
      await settle();
      expect(
        readEntryJson(h.root.path, fixtureP2)[UgcSeasonRecord.jsonKey],
        containsPair('id', 88),
      );
    });

    test('item 9: an unreadable part is no image source for one written '
        'from the kept comments', () async {
      await start(before: (r) => third(r, export: false));
      net.answer = [
        {'rpid': 1, 'pb': '', 'avatarFile': 'comments_images/x.webp'},
      ];
      Directory(exportOf(p2Name)).renameSync('${exportOf(p2Name)}.away');
      final gate = holdBangumi();
      final first = h.service.syncEntries([h.entry(fixtureP1)]);
      final held = h.service.syncEntries([h.entry(fixtureS)]);
      await first;
      // P2 back, its comments not read; its folder holds the image
      Directory('${exportOf(p2Name)}.away').renameSync(exportOf(p2Name));
      commentsOf(p2Name).writeAsStringSync('{not json');
      File(path.join(exportOf(p2Name), 'comments_images', 'x.webp'))
        ..createSync(recursive: true)
        ..writeAsStringSync('img');
      // the third part: a folder now, no comments yet
      Directory(exportOf('c_279099')).createSync();
      File(
        path.join(exportOf('c_279099'), 'c_279099.mp4'),
      ).writeAsStringSync('v');
      final p3 = h.service.downloadList.firstWhere(
        (e) => e.entryDirPath.endsWith('c_279099'),
      );
      final later = h.service.syncEntries([p3]);
      gate.complete();
      await held;
      await later;
      expect(commentsOf('c_279099').existsSync(), isTrue);
      expect(
        File(
          path.join(exportOf('c_279099'), 'comments_images', 'x.webp'),
        ).existsSync(),
        isFalse,
      );
      expect(commentsOf(p2Name).readAsStringSync(), '{not json');
    });

    test('item 10: a folder gone without a delete is a failure', () async {
      await start();
      final p1 = h.entry(fixtureP1);
      Directory(p1.entryDirPath).deleteSync(recursive: true);
      await h.service.syncEntries([p1]);
      await settle();
      expect(h.toasts.last, '同步失败');
    });
  });
}
