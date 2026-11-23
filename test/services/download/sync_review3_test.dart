// LibrePili: review 3 of 「同步弹幕和评论」 (feature-logs/download-sync):
// a group delete leaves a record the list does not hold (1); comment
// copies collapsed only when their content is the same (2); every part's
// images a source (3); the running entry followed through a re-read of
// the list (4); a fetch into another part's folder known to its delete
// (5); the merged comments kept for parts that have not got them, a
// failed step not (6); a danmaku count saved until it is (7); danmaku
// saved only in the XML kept (9); a wall drops only the runs queued
// before it (10); a run that synced nothing says so (11); this app's own
// 合集 record not carried from disk (12); a bangumi season grouped as
// before (13). Fake networks: no requests.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:PiliPlus/grpc/bilibili/community/service/dm/v1.pb.dart';
import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';
import 'package:PiliPlus/pages/download/controller.dart';
import 'package:PiliPlus/services/download/comment_files.dart';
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
  final calls = <String>[];
  final folders = <String>[];
  Completer<void>? commentsGate;
  Completer<void>? danmakuGate;
  int? gateCid;
  int? wallAtCid;

  /// Comment fetches that fail before one succeeds.
  int commentsFailing = 0;

  /// What `cancelled` said once [commentsGate] opened.
  bool? cancelledAfterGate;
  Map<String, dynamic>? viewAnswer = {};

  @override
  Future<DmSegMobileReply> danmaku(
    BiliDownloadEntryInfo entry,
    Future<void> Function() beforeRequest,
  ) async {
    await beforeRequest();
    calls.add('danmaku ${entry.cid}');
    if (entry.cid == wallAtCid) throw const SyncWall('412');
    if (entry.cid == gateCid) await danmakuGate!.future;
    return DmSegMobileReply(
      elems: [DanmakuElem(id: Int64(entry.cid), content: 'd')],
    );
  }

  @override
  Future<List<Map<String, Object?>>> comments(
    BiliDownloadEntryInfo entry,
    String folder,
    void Function() check,
    bool Function() cancelled,
  ) async {
    calls.add('comments ${entry.avid}');
    folders.add(folder);
    if (commentsGate case final gate?) {
      await gate.future;
      cancelledAfterGate = cancelled();
    }
    if (commentsFailing > 0) {
      commentsFailing--;
      throw StateError('comment page 1: no');
    }
    return [
      {'rpid': 1, 'like': 10, 'pb': ''},
    ];
  }

  @override
  Future<Map<String, dynamic>?> view(BiliDownloadEntryInfo entry) async {
    calls.add('view ${entry.avid}');
    return viewAnswer;
  }
}

Map<String, Object?> _c(int rpid, {Map<String, Object?>? more}) => {
  'rpid': rpid,
  'like': 0,
  'pb': '',
  ...?more,
};

/// A comments file as the app writes one.
String _file({
  required String title,
  required String fetchedAt,
  required List<Map<String, Object?>> comments,
}) => const JsonEncoder.withIndent(' ').convert({
  'format': 'librepili-comments-2',
  'oid': 170001,
  'title': title,
  'fetchedAt': fetchedAt,
  'count': comments.length,
  'comments': comments,
});

void main() {
  late Directory storage;
  setUpAll(() async => storage = await initDownloadStorage());
  tearDownAll(() => closeDownloadStorage(storage));

  group('item 2: copies collapsed only when their content is the same', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('r3-cf-'));
    tearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });

    String write(String name, String text) {
      final file = File(path.join(dir.path, name))..writeAsStringSync(text);
      return file.path;
    }

    const at = '2026-11-22T10:00:00.000';

    test('the same time and size, other comments: both merged', () async {
      final a = write(
        'a.json',
        _file(title: 'P1', fetchedAt: at, comments: [_c(11)]),
      );
      final b = write(
        'b.json',
        _file(title: 'P2', fetchedAt: at, comments: [_c(12)]),
      );
      expect(File(a).lengthSync(), File(b).lengthSync());
      final merged = await CommentFiles.merge(
        fresh: const [],
        files: [a, b],
        fields: {'format': 'librepili-comments-2', 'fetchedAt': at},
      );
      expect(merged.parsed, 2);
      expect(merged.unreadable, isEmpty);
      final json = jsonDecode(utf8.decode(merged.comments.body)) as Map;
      expect((json['comments'] as List).map((c) => (c as Map)['rpid']), [
        11,
        12,
      ]);
    });

    test('copies differing only in their title: read once', () async {
      final a = write(
        'a.json',
        _file(title: 'P1', fetchedAt: at, comments: [_c(11)]),
      );
      final b = write(
        'b.json',
        _file(title: '一个长一些的标题', fetchedAt: at, comments: [_c(11)]),
      );
      final merged = await CommentFiles.merge(
        fresh: const [],
        files: [a, b],
        fields: {'format': 'librepili-comments-2', 'fetchedAt': at},
      );
      expect(merged.parsed, 1);
      expect(merged.unreadable, isEmpty);
    });

    test(
      'a corrupt copy of the same size is not taken for the good one',
      () async {
        final good = _file(title: 'P1', fetchedAt: at, comments: [_c(11)]);
        final a = write('a.json', good);
        // one byte changed inside the list: the size and head are the same
        final i = good.lastIndexOf('"rpid"');
        final b = write(
          'b.json',
          '${good.substring(0, i)}X${good.substring(i + 1)}',
        );
        final merged = await CommentFiles.merge(
          fresh: const [],
          files: [a, b],
          fields: {'format': 'librepili-comments-2', 'fetchedAt': at},
        );
        expect(merged.unreadable, [b]);
      },
    );
  });

  test('item 12: this app\'s own 合集 record is not carried from disk', () {
    final e = fixtureEntry(listFixtures, fixtureP1)
      ..ugcSeason = const UgcSeasonRecord(id: 88, title: 't', order: 0);
    final out = e.toJsonOver({
      ...e.toJson(),
      UgcSeasonRecord.jsonKey: {
        'id': 88,
        'title': 't',
        'section_id': 5,
        'section_title': 'old',
        'order': 0,
      },
    });
    expect(
      (out[UgcSeasonRecord.jsonKey] as Map).containsKey('section_id'),
      isFalse,
    );
  });

  test('item 9 (key): a danmaku read back from the XML is the same as its '
      'id', () {
    expect(
      DownloadSync.danmakuKey(DanmakuElem(idStr: '42')),
      DownloadSync.danmakuKey(DanmakuElem(id: Int64(42))),
    );
  });

  test('item 13: a bangumi season stays in the list\'s order; its cover the '
      'first episode\'s', () {
    final s1 = fixtureEntry(listFixtures, fixtureS);
    final s2 = fixtureEntry(listFixtures, 's_41001/733002');
    final page = buildDownloadPages([s2, s1], badge: (_) => null).single;
    expect(page.entries.first, same(s2));
    final first = s1.sortKey < s2.sortKey ? s1 : s2;
    expect(page.cover, first.cover);
  });

  group('the service', () {
    final h = DownloadHarness();
    late _Net net;

    setUp(() async {
      net = _Net();
      DownloadService.syncNetworkForTest = net;
      DownloadService.syncPausesForTest = (
        between: const Duration(milliseconds: 20),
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

    test('item 1: a group delete leaves a record the list could not read, '
        'and the page folder with it', () async {
      late Directory stranger;
      await start(
        before: (root) {
          stranger = Directory(path.join(root.path, '170001', 'c_279777'))
            ..createSync(recursive: true);
          File(
            path.join(stranger.path, 'entry.json'),
          ).writeAsStringSync('{not json');
        },
      );
      final p1 = h.entry(fixtureP1);
      final p2 = h.entry(fixtureP2);
      // not listed: its record does not read
      expect(
        h.service.downloadList.map((e) => path.normalize(e.entryDirPath)),
        isNot(contains(path.normalize(stranger.path))),
      );
      await h.service.deleteGroup([p1, p2]);
      expect(Directory(p1.entryDirPath).existsSync(), isFalse);
      expect(Directory(p2.entryDirPath).existsSync(), isFalse);
      expect(File(path.join(stranger.path, 'entry.json')).existsSync(), isTrue);
    });

    test('item 1: the page folder goes once nothing else is left', () async {
      await start();
      final p1 = h.entry(fixtureP1);
      await h.service.deleteGroup([p1, h.entry(fixtureP2)]);
      expect(Directory(p1.pageDirPath).existsSync(), isFalse);
    });

    test(
      'item 1: deletePage also leaves what the list does not hold',
      () async {
        late Directory stranger;
        await start(
          before: (root) {
            stranger = Directory(path.join(root.path, '170001', 'c_279777'))
              ..createSync(recursive: true);
            File(path.join(stranger.path, 'entry.json'))
                .writeAsStringSync('[]');
          },
        );
        final p1 = h.entry(fixtureP1);
        await h.service.deletePage(pageDirPath: p1.pageDirPath);
        expect(Directory(p1.entryDirPath).existsSync(), isFalse);
        expect(stranger.existsSync(), isTrue);
      },
    );

    test('item 3: an image only a deduped copy holds is copied', () async {
      final saved = _file(
        title: 'x',
        fetchedAt: '2026-11-22T10:00:00.000',
        comments: [
          _c(5, more: {'avatarFile': 'comments_images/old.webp'}),
        ],
      );
      await start(
        before: (root) {
          for (final name in [p1Name, p2Name]) {
            File(
              path.join(exportOf(name), '$name.comments.json'),
            ).writeAsStringSync(saved.replaceFirst('"x"', '"$name"'));
          }
          Directory(
            path.join(exportOf(p2Name), 'comments_images'),
          ).createSync();
          File(
            path.join(exportOf(p2Name), 'comments_images', 'old.webp'),
          ).writeAsStringSync('img');
        },
      );
      await h.service.syncEntries([h.entry(fixtureP1)]);
      await settle();
      expect(h.toasts.last, '同步完成');
      expect(
        File(
          path.join(exportOf(p1Name), 'comments_images', 'old.webp'),
        ).readAsStringSync(),
        'img',
      );
      final rpids =
          (jsonDecode(commentsOf(p1Name).readAsStringSync()) as Map)['comments']
              as List;
      expect(rpids.map((c) => (c as Map)['rpid']), [1, 5]);
    });

    test('item 4: the list read again during a sync: the listed entry gets '
        'its count and 合集', () async {
      await start();
      final p1 = h.entry(fixtureP1);
      net
        ..viewAnswer = _season(p1.avid)
        ..gateCid = p1.cid
        ..danmakuGate = Completer<void>();
      final run = h.service.syncEntries([p1]);
      await until(() => net.calls.contains('danmaku ${p1.cid}'));
      h.service.reloadDownloadList();
      await h.service.waitForInitialization;
      final listed = h.entry(fixtureP1);
      expect(identical(listed, p1), isFalse);
      net.danmakuGate!.complete();
      await run;
      await settle();
      expect(listed.danmakuCount, 1);
      expect(listed.ugcSeason?.id, 88);
      // its own save writes them, not the old state
      await h.service.saveEntryForTest(listed);
      final json = readEntryJson(h.root.path, fixtureP1);
      expect(json['danmaku_count'], 1);
      expect(json[UgcSeasonRecord.jsonKey], containsPair('id', 88));
    });

    test('item 5: comments fetched into another part\'s folder: its delete '
        'waits for the fetch and stops it; nothing merged then', () async {
      await start();
      Directory(exportOf(p1Name)).deleteSync(recursive: true);
      final p1 = h.entry(fixtureP1);
      final p2 = h.entry(fixtureP2);
      net.commentsGate = Completer<void>();
      final run = h.service.syncEntries([p1]);
      await until(() => net.calls.contains('comments ${p1.avid}'));
      expect(net.folders.single, exportOf(p2Name));
      var deleted = false;
      final delete = h.service
          .deleteDownload(entry: p2, removeList: true)
          .then((_) => deleted = true);
      await settle(60);
      expect(deleted, isFalse);
      net.commentsGate!.complete();
      await delete;
      await run;
      expect(net.cancelledAfterGate, isTrue);
      expect(commentsOf(p2Name).existsSync(), isFalse);
    });

    test('item 6: a part listed since gets the merged comments without a '
        'fetch', () async {
      await start();
      Directory(exportOf(p2Name)).renameSync('${exportOf(p2Name)}.away');
      final p1 = h.entry(fixtureP1);
      final s = h.entry(fixtureS);
      net
        ..gateCid = s.cid
        ..danmakuGate = Completer<void>();
      // the session goes on while the bangumi episode is held
      final first = h.service.syncEntries([p1]);
      final held = h.service.syncEntries([s]);
      await first;
      expect(commentsOf(p1Name).existsSync(), isTrue);
      Directory('${exportOf(p2Name)}.away').renameSync(exportOf(p2Name));
      final later = h.service.syncEntries([h.entry(fixtureP2)]);
      net.danmakuGate!.complete();
      await held;
      await later;
      expect(net.calls.where((c) => c.startsWith('comments')), hasLength(1));
      expect(
        CommentFiles.contentHash(commentsOf(p2Name).readAsBytesSync()),
        CommentFiles.contentHash(commentsOf(p1Name).readAsBytesSync()),
      );
    });

    test(
      'item 6: a failed comment step does not mark the video done',
      () async {
        await start();
        net.commentsFailing = 1;
        await h.service.syncEntries([h.entry(fixtureP1), h.entry(fixtureP2)]);
        await settle();
        expect(net.calls.where((c) => c.startsWith('comments')), hasLength(2));
        expect(h.toasts.last, '同步完成，1项失败');
        expect(commentsOf(p1Name).existsSync(), isTrue);
      },
    );

    test('item 7: a danmaku count whose save failed is saved by the next '
        'sync', () async {
      await start();
      final p1 = h.entry(fixtureP1);
      final blocker = Directory(path.join(p1.entryDirPath, 'entry.json.tmp'))
        ..createSync();
      await h.service.syncEntries([p1]);
      await settle();
      expect(h.toasts.last, '同步完成，1项失败');
      expect(p1.recordUnsaved, isTrue);
      expect(readEntryJson(h.root.path, fixtureP1)['danmaku_count'], 42);
      blocker.deleteSync();
      await h.service.syncEntries([p1]);
      await settle();
      expect(h.toasts.last, '同步完成');
      expect(readEntryJson(h.root.path, fixtureP1)['danmaku_count'], 1);
    });

    test('item 9: no danmaku.pb: the danmaku in the XML are kept', () async {
      await start();
      final p1 = h.entry(fixtureP1);
      File(path.join(p1.entryDirPath, PathUtils.danmakuName)).deleteSync();
      final xml =
          File(
            path.join(exportOf(p1Name), '$p1Name${DownloadExtras.xmlSuffix}'),
          )..writeAsStringSync(
            DownloadExtras.danmakuToXml([
              DanmakuElem(id: Int64(5), content: 'old', progress: 1000),
              // the one the answer has again
              DanmakuElem(id: Int64(p1.cid), content: 'd'),
            ], cid: p1.cid),
          );
      await h.service.syncEntries([p1]);
      await settle();
      expect(h.toasts.last, '同步完成');
      final pb = DmSegMobileReply.fromBuffer(
        File(
          path.join(p1.entryDirPath, PathUtils.danmakuName),
        ).readAsBytesSync(),
      );
      expect(pb.elems.map((e) => e.content).toList()..sort(), ['d', 'old']);
      expect(DownloadExtras.xmlToDanmaku(xml.readAsStringSync()), hasLength(2));
    });

    test('item 9: an XML that does not read is not written over', () async {
      await start();
      final p1 = h.entry(fixtureP1);
      File(path.join(p1.entryDirPath, PathUtils.danmakuName)).deleteSync();
      const broken = '<i><d p="garbage">x</d></i>';
      final xml = File(
        path.join(exportOf(p1Name), '$p1Name${DownloadExtras.xmlSuffix}'),
      )..writeAsStringSync(broken);
      await h.service.syncEntries([p1]);
      await settle();
      expect(h.toasts.last, '同步完成，1项失败');
      expect(xml.readAsStringSync(), broken);
    });

    test('item 10: a wall drops the runs queued before it; one queued after '
        'it runs and says so', () async {
      await start();
      final p1 = h.entry(fixtureP1);
      final s = h.entry(fixtureS);
      net.wallAtCid = p1.cid;
      final walled = h.service.syncEntries([p1]);
      // the chain held after it, so the runs do not all end at once
      final gate = Completer<void>();
      h.exportGate = (_) => gate.future;
      h.service.queueExtrasForTest(h.entry(fixtureP2));
      final before = h.service.syncEntries([s]);
      await walled;
      expect(h.toasts.last, '触发风控，同步已停止（已完成0个）');
      net.wallAtCid = null;
      final after = h.service.syncEntries([h.entry(fixtureP1)]);
      gate.complete();
      await before;
      await after;
      expect(net.calls, isNot(contains('danmaku ${s.cid}')));
      expect(
        net.calls.where((c) => c == 'danmaku ${p1.cid}'),
        hasLength(2),
      );
      expect(h.toasts.last, '同步完成');
    });

    test(
      'item 11: a run whose video was deleted says nothing was synced',
      () async {
        await start();
        final p1 = h.entry(fixtureP1);
        net
          ..gateCid = p1.cid
          ..danmakuGate = Completer<void>();
        final run = h.service.syncEntries([p1]);
        await until(() => net.calls.contains('danmaku ${p1.cid}'));
        final delete = h.service.deleteDownload(entry: p1, removeList: true);
        await settle();
        net.danmakuGate!.complete();
        await delete;
        await run;
        expect(h.toasts.last, '未同步任何视频');
      },
    );
  });
}
