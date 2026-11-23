// LibrePili: review 2 of 「同步弹幕和评论」 (feature-logs/download-sync):
// the multi-select carried by entry (1); every saved copy's replies and
// images kept (2); a 合集 only inferred never written (3); failed record
// and `librepili.json` writes written again (4); a wall wins over another
// failure (5); another client's keys kept in `entry.json` (6); comment
// files told apart by their heads and written from one encoding (7); the
// comments step given back when its part is deleted (10); their images
// fetched into a part that has its folder (11); a failed answer counted
// once (12); the 合集 carried to a re-read entry (13); a part still
// queued keeps its folder (14); a group's first entry (15); runs' done
// marks (16); comments once over runs back to back (17). Fake networks: no
// requests.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:PiliPlus/grpc/bilibili/community/service/dm/v1.pb.dart';
import 'package:PiliPlus/grpc/bilibili/main/community/reply/v1.pb.dart';
import 'package:PiliPlus/grpc/bilibili/pagination.pb.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';
import 'package:PiliPlus/models_new/download/download_info.dart';
import 'package:PiliPlus/pages/download/controller.dart';
import 'package:PiliPlus/services/download/comment_files.dart';
import 'package:PiliPlus/services/download/download_extras.dart';
import 'package:PiliPlus/services/download/download_service.dart';
import 'package:PiliPlus/services/download/download_sync.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:crypto/crypto.dart' show Digest;
import 'package:dio/dio.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

import 'download_test_support.dart';

const _record = UgcSeasonRecord(id: 88, title: '夹具合集', order: 0);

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

  /// The folder each comments call saved its images into.
  final folders = <String>[];
  Completer<void>? commentsGate;
  Completer<void>? danmakuGate;
  int? gateCid;
  Map<String, dynamic>? viewAnswer = {};

  @override
  Future<DmSegMobileReply> danmaku(
    BiliDownloadEntryInfo entry,
    Future<void> Function() beforeRequest,
  ) async {
    await beforeRequest();
    calls.add('danmaku ${entry.cid}');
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
    await commentsGate?.future;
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

/// Answers images with [status].
class _Images implements HttpClientAdapter {
  int status = 200;
  final asked = <String>[];

  /// Each answer waits for it, when set.
  Completer<void>? gate;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    asked.add(options.uri.toString());
    await gate?.future;
    return ResponseBody.fromBytes([1, 2, 3], status);
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> _c(
  int rpid, {
  int like = 0,
  List<Map<String, Object?>>? replies,
  List<String>? pictures,
  Map<String, String>? emotes,
  Map<String, String>? files,
}) => {
  'rpid': rpid,
  'like': like,
  'pb': '',
  'pictures': ?pictures,
  'emotes': ?emotes,
  'files': ?files,
  'replies': ?replies,
};

DownloadPageInfo _page(String id, List<DownloadEntry> entries) =>
    DownloadPageInfo(
      pageId: id,
      dirPaths: {for (final e in entries) e.pageDirPath},
      title: id,
      cover: '',
      sortKey: 0,
      entries: entries,
    );

void main() {
  late Directory storage;
  final images = _Images();

  setUpAll(() async {
    storage = await initDownloadStorage();
    Request.dio = Dio()..httpClientAdapter = images;
  });
  tearDownAll(() => closeDownloadStorage(storage));

  group('item 1: the multi-select by entry', () {
    BiliDownloadEntryInfo e(String folder) =>
        fixtureEntry(listFixtures, folder);

    test('a ticked video moved into a 合集 does not tick its other '
        'episodes', () {
      final v = e(fixtureP1);
      final a = e(fixtureP2);
      final b = e(fixtureS);
      final before = [
        _page('170001', [v])..checked = true,
        _page('ugcs_88', [a, b]),
      ];
      final after = [
        _page('ugcs_88', [v, a, b]),
      ];
      expect(carryChecked(before, after), 0);
      expect(after.single.checked, isFalse);
    });

    test('the same group with an entry more is not ticked; one whose '
        'entries were all ticked is', () {
      final p1 = e(fixtureP1);
      final p2 = e(fixtureP2);
      final s = e(fixtureS);
      final before = [
        _page('170001', [p1])..checked = true,
        _page('41001', [s])..checked = true,
      ];
      final after = [
        _page('170001', [p1, p2]),
        _page('41001', [s]),
      ];
      expect(carryChecked(before, after), 1);
      expect(after.map((p) => p.checked), [false, true]);
    });
  });

  group('item 2: every saved copy', () {
    test('the newest fields; replies and images from all of them', () {
      final newer = [
        _c(
          1,
          like: 5,
          replies: [_c(11, like: 1)],
          pictures: ['comments_images/p1.jpg'],
          files: {'u1': 'comments_images/p1.jpg'},
        ),
      ];
      final older = [
        _c(
          1,
          like: 3,
          replies: [_c(12)],
          pictures: ['comments_images/p2.jpg'],
          emotes: {'[a]': 'comments_images/e.png'},
          files: {'u2': 'comments_images/p2.jpg'},
        ),
        _c(2),
      ];
      final merged = DownloadSync.mergeComments(const [], [newer, older]);
      expect(merged.map((c) => c['rpid']), [1, 2]);
      final root = merged.first;
      expect(root['like'], 5);
      expect((root['replies']! as List).map((r) => (r as Map)['rpid']), [
        11,
        12,
      ]);
      expect(root['pictures'], [
        'comments_images/p1.jpg',
        'comments_images/p2.jpg',
      ]);
      expect(root['emotes'], {'[a]': 'comments_images/e.png'});
      expect(root['files'], {
        'u1': 'comments_images/p1.jpg',
        'u2': 'comments_images/p2.jpg',
      });
    });

    test('three copies: a reply only the oldest kept stays; fields from '
        'the newest that has the comment', () {
      final merged = DownloadSync.mergeComments(
        [_c(1, like: 9)],
        [
          [_c(2, like: 7)],
          [
            _c(2, like: 6, replies: [_c(21)]),
          ],
          [
            _c(2, like: 1, replies: [_c(22)]),
          ],
        ],
      );
      expect(merged.map((c) => c['rpid']), [1, 2]);
      expect(merged.last['like'], 7);
      expect(
        (merged.last['replies']! as List).map((r) => (r as Map)['rpid']),
        [21, 22],
      );
    });

    test('a fresh copy with fewer pictures keeps the saved ones (P14)', () {
      final merged = DownloadSync.mergeComment(
        _c(1, pictures: ['a', 'b']),
        _c(1, pictures: ['a']),
      );
      expect(merged['pictures'], ['a', 'b']);
    });
  });

  group('item 5: a wall wins', () {
    late Directory dir;
    final entry = fixtureEntry(listFixtures, fixtureP1);

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('sync-wall2-');
      images
        ..status = 200
        ..asked.clear()
        ..gate = null;
    });
    tearDown(() async {
      images.gate = null;
      DownloadExtras.mainListForTest = null;
      DownloadExtras.detailListForTest = null;
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });

    void roots(List<ReplyInfo> list) =>
        DownloadExtras.mainListForTest = (cursor) async => Success(
          MainListReply(
            replies: list,
            cursor: CursorReply(isEnd: true),
          ),
        );

    ReplyInfo root(int id, {int count = 0, String face = ''}) => ReplyInfo(
      id: Int64(id),
      count: Int64(count),
      member: Member(face: face),
      content: Content(message: 'c$id'),
    );

    test(
      'an image walled while another root\'s replies failed: the wall',
      () async {
        images.status = 412;
        roots([
          root(1, face: 'https://i0.hdslb.com/a.jpg'),
          root(2, count: 5),
        ]);
        // the image's 412 comes while the replies request is out
        images.gate = Completer<void>();
        DownloadExtras.detailListForTest = (r, offset) async {
          images.gate!.complete();
          await settle();
          return const Error('no');
        };
        await expectLater(
          DownloadExtras.fetchComments(
            entry,
            dir.path,
            check: () {},
            strict: true,
          ),
          throwsA(isA<SyncWall>()),
        );
      },
    );

    test('no replies request after the wall', () async {
      images.status = 412;
      roots([
        root(1, face: 'https://i0.hdslb.com/a.jpg'),
        root(2, count: 30),
      ]);
      var asked = 0;
      images.gate = Completer<void>();
      DownloadExtras.detailListForTest = (r, offset) async {
        asked++;
        if (!images.gate!.isCompleted) images.gate!.complete();
        await settle();
        return Success(
          DetailListReply(
            root: ReplyInfo(replies: [root(20 + asked)]),
            paginationReply: FeedPaginationReply(nextOffset: 'more'),
          ),
        );
      };
      await expectLater(
        DownloadExtras.fetchComments(
          entry,
          dir.path,
          check: () {},
          strict: true,
        ),
        throwsA(isA<SyncWall>()),
      );
      expect(asked, 1);
    });
  });

  group('item 6: another client\'s keys', () {
    test('kept; a key this app leaves out now does not come back', () {
      final e = fixtureEntry(listFixtures, fixtureP1)
        ..mergedPath = null
        ..extrasPending = false;
      final disk = {
        ...e.toJson(),
        'merged_path': '/old/place.mp4',
        'extras_pending': true,
        'official_key': {'x': 1},
        'page_data': {
          ...?e.pageData?.toJson(),
          'official_sub': 2,
        },
      };
      final out = e.toJsonOver(disk);
      expect(out['official_key'], {'x': 1});
      expect((out['page_data'] as Map)['official_sub'], 2);
      expect(out.containsKey('merged_path'), isFalse);
      expect(out.containsKey('extras_pending'), isFalse);
      expect(out['danmaku_count'], e.danmakuCount);
    });
  });

  group('item 7: comment files', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('cf-'));
    tearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });

    test(
      'copies of one file differ only in their title: the same content '
      'hash (review 3 item 2)',
      () async {
        final encoded = await CommentFiles.encode({
          'format': 'librepili-comments-2',
          'title': 'x',
          'fetchedAt': '2026-11-22T10:00:00.000',
          'count': 1,
          'comments': [_c(1)],
        });
        File write(String name, String title) {
          final file = File(path.join(dir.path, name));
          final chunks = encoded.chunks(title);
          file.writeAsBytesSync([...chunks[0], ...chunks[1]]);
          return file;
        }

        final a = write('a.json', 'P1');
        final b = write('b.json', '第二个分P，一个长一些的标题');
        expect(jsonDecode(b.readAsStringSync())['title'], '第二个分P，一个长一些的标题');
        Digest hash(File f) => CommentFiles.contentHash(f.readAsBytesSync());
        expect(hash(a), hash(b));
        expect(hash(a), encoded.hash);
        final other = await CommentFiles.encode({
          'format': 'librepili-comments-2',
          'fetchedAt': '2026-11-22T11:00:00.000',
          'comments': [_c(1)],
        });
        final c = File(path.join(dir.path, 'c.json'))
          ..writeAsBytesSync([
            ...other.chunks('P1')[0],
            ...other.chunks('P1')[1],
          ]);
        expect(hash(c), isNot(hash(a)));
      },
    );

    test('a head written by jsonEncode (no indent) and an old layout read '
        'the same', () {
      final file = File(path.join(dir.path, 'old.json'))
        ..writeAsStringSync(
          jsonEncode({
            'format': 'librepili-comments-2',
            'title': 't',
            'fetchedAt': '2026-11-22T10:00:00.000',
            'partial': true,
            'comments': [
              {'rpid': 1, 'title': 'not this', 'fetchedAt': 'nor this'},
            ],
          }),
        );
      final head = CommentFiles.head(file)!;
      expect(head.fetchedAt, DateTime.parse('2026-11-22T10:00:00.000'));
      expect(head.partial, isTrue);
      expect(head.format, 'librepili-comments-2');
    });
  });

  test('item 13: the 合集 carried to the entry a re-read listed', () {
    final from = fixtureEntry(listFixtures, fixtureP1)..setSeason(_record);
    final to = fixtureEntry(listFixtures, fixtureP1)..takeRecordStateOf(from);
    expect(to.ugcSeason, _record);
    expect(to.recordUnsaved, isTrue);
  });

  test('item 15: a group\'s first entry is its first part', () {
    final p1 = fixtureEntry(listFixtures, fixtureP1);
    final p2 = fixtureEntry(listFixtures, fixtureP2);
    final page = buildDownloadPages([p2, p1], badge: (_) => null).single;
    expect(page.entries.first, same(p1));
    expect(page.cover, p1.cover);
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
    File infoOf(String name) =>
        File(path.join(exportOf(name), DownloadExtras.infoName));

    Future<void> start({
      Map<String, Object?> Function(String entry, Map<String, dynamic> json)?
      patch,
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
        },
      );
      await h.service.knownReadForTest;
    }

    test('item 3: a 合集 only inferred reaches neither entry.json nor '
        'librepili.json, the answer having none', () async {
      await start(
        patch: (entry, json) => entry == fixtureP1
            ? (json..[UgcSeasonRecord.jsonKey] = _record.toJson())
            : json,
      );
      final p2 = h.entry(fixtureP2);
      buildDownloadPages(h.service.downloadList, badge: (_) => null);
      expect(p2.groupId, 'ugcs_88');
      net.viewAnswer = {};
      await h.service.syncEntries([p2]);
      await settle();
      final json = readEntryJson(h.root.path, fixtureP2);
      // the danmaku's save happened, without the 合集
      expect(json['danmaku_count'], 1);
      expect(json.containsKey(UgcSeasonRecord.jsonKey), isFalse);
      final info = jsonDecode(infoOf(p2Name).readAsStringSync()) as Map;
      expect(info.containsKey(UgcSeasonRecord.jsonKey), isFalse);
      // still grouped with its sibling
      expect(p2.groupId, 'ugcs_88');
    });

    test(
      'item 4: a record save that failed is saved by the next sync',
      () async {
        await start();
        final p2 = h.entry(fixtureP2);
        final blocker = Directory(path.join(p2.entryDirPath, 'entry.json.tmp'))
          ..createSync();
        net.viewAnswer = _season(p2.avid);
        await h.service.syncEntries([p2]);
        await settle();
        expect(h.toasts.last, '同步完成，2项失败');
        expect(p2.recordUnsaved, isTrue);
        expect(
          readEntryJson(
            h.root.path,
            fixtureP2,
          ).containsKey(UgcSeasonRecord.jsonKey),
          isFalse,
        );
        blocker.deleteSync();
        await h.service.syncEntries([p2]);
        await settle();
        expect(h.toasts.last, '同步完成');
        expect(
          readEntryJson(h.root.path, fixtureP2)[UgcSeasonRecord.jsonKey],
          containsPair('id', 88),
        );
        expect(p2.recordUnsaved, isFalse);
      },
    );

    test('item 4: another part\'s librepili.json that failed is counted and '
        'written by the next sync', () async {
      await start();
      final p1 = h.entry(fixtureP1);
      final p2 = h.entry(fixtureP2);
      final blocker = Directory(infoOf(p2Name).path)..createSync();
      net.viewAnswer = _season(p1.avid);
      await h.service.syncEntries([p1]);
      await settle();
      expect(h.toasts.last, '同步完成，1项失败');
      expect(p2.infoUnwritten, isTrue);
      blocker.deleteSync();
      await h.service.syncEntries([p1]);
      await settle();
      expect(h.toasts.last, '同步完成');
      final info = jsonDecode(infoOf(p2Name).readAsStringSync()) as Map;
      expect(info[UgcSeasonRecord.jsonKey], containsPair('id', 88));
    });

    test('item 6: a sync\'s save keeps another client\'s keys', () async {
      await start(
        patch: (entry, json) => entry == fixtureP1
            ? (json
                ..['official_key'] = 'kept'
                ..['page_data'] = {
                  ...json['page_data'] as Map,
                  'official_sub': 3,
                })
            : json,
      );
      await h.service.syncEntries([h.entry(fixtureP1)]);
      await settle();
      final json = readEntryJson(h.root.path, fixtureP1);
      expect(json['danmaku_count'], 1);
      expect(json['official_key'], 'kept');
      expect((json['page_data'] as Map)['official_sub'], 3);
    });

    test('item 7: every part written from one encoding', () async {
      await start();
      await h.service.syncEntries([h.entry(fixtureP1)]);
      await settle();
      String body(File f) => f.readAsStringSync().split('\n').skip(2).join();
      final a = commentsOf(p1Name);
      final b = commentsOf(p2Name);
      expect(body(a), body(b));
      expect(
        jsonDecode(a.readAsStringSync())['title'],
        isNot(
          jsonDecode(b.readAsStringSync())['title'],
        ),
      );
      expect(
        CommentFiles.contentHash(a.readAsBytesSync()),
        CommentFiles.contentHash(b.readAsBytesSync()),
      );
      // item 9: fetched first by a sync: saved over time from now on
      expect(jsonDecode(a.readAsStringSync())['firstFetchedAt'], isNotNull);
    });

    test('item 10: a part deleted during its comments: another part does '
        'them', () async {
      await start();
      final p1 = h.entry(fixtureP1);
      final p2 = h.entry(fixtureP2);
      net.commentsGate = Completer<void>();
      final run = h.service.syncEntries([p1, p2]);
      await until(() => net.calls.contains('comments ${p1.avid}'));
      final delete = h.service.deleteDownload(entry: p1, removeList: true);
      await settle();
      net.commentsGate!.complete();
      await delete;
      await run;
      await settle();
      expect(net.calls.where((c) => c.startsWith('comments')), hasLength(2));
      expect(commentsOf(p2Name).existsSync(), isTrue);
    });

    test('item 11: images go to a part that has its folder; none fetched '
        'without one', () async {
      await start();
      Directory(exportOf(p1Name)).deleteSync(recursive: true);
      await h.service.syncEntries([h.entry(fixtureP1)]);
      await settle();
      expect(net.folders, [exportOf(p2Name)]);
      expect(commentsOf(p2Name).existsSync(), isTrue);

      Directory(exportOf(p2Name)).deleteSync(recursive: true);
      net.calls.clear();
      await h.service.syncEntries([h.entry(fixtureP1)]);
      await settle();
      expect(net.calls.where((c) => c.startsWith('comments')), isEmpty);
      expect(h.toasts.last, '同步完成');
    });

    test('item 12: a failed answer counts once for the video', () async {
      await start();
      net.viewAnswer = null;
      await h.service.syncEntries([h.entry(fixtureP1), h.entry(fixtureP2)]);
      await settle();
      expect(net.calls.where((c) => c.startsWith('view')), hasLength(1));
      expect(h.toasts.last, '同步完成，1项失败');
    });

    test('item 13: the 合集 an export found reaches the entry the list read '
        'again meanwhile', () async {
      final gate = Completer<void>();
      h.exportGate = (e) {
        e.setSeason(_record);
        return gate.future;
      };
      await start();
      h.service.queueExtrasForTest(h.entry(fixtureP1));
      await until(() => h.exported.isNotEmpty);
      h.service.reloadDownloadList();
      await h.service.waitForInitialization;
      final listed = h.entry(fixtureP1);
      expect(listed.ugcSeason, isNull);
      gate.complete();
      await until(() => listed.ugcSeason != null);
      await settle();
      expect(listed.ugcSeason, _record);
      // its own save keeps it on disk
      await h.service.saveEntryForTest(listed);
      expect(
        readEntryJson(h.root.path, fixtureP1)[UgcSeasonRecord.jsonKey],
        containsPair('id', 88),
      );
    });

    test(
      'item 14: a group delete keeps a part still queued in its folder',
      () async {
        h.onTransport = (_) {};
        await start(
          patch: (entry, json) => entry == fixtureP2
              ? (json
                  ..['is_completed'] = false
                  ..['downloaded_bytes'] = 0)
              : json,
        );
        final p2 = h.entry(fixtureP2);
        h.service.startDownload(p2);
        await until(() => h.transportsOf(p2).isNotEmpty);
        await h.service.saveEntryForTest(p2);
        await h.service.deleteGroup([h.entry(fixtureP1)]);
        expect(h.transportsOf(p2).single.cancels, isEmpty);
        expect(Directory(p2.entryDirPath).existsSync(), isTrue);
        expect(
          Directory(h.entry(fixtureP2).entryDirPath).existsSync(),
          isTrue,
        );
      },
    );

    test('item 16: a run\'s done marks go at its end; item 17: comments '
        'once over runs back to back', () async {
      await start();
      final p1 = h.entry(fixtureP1);
      final p2 = h.entry(fixtureP2);
      final s = h.entry(fixtureS);
      net
        ..gateCid = s.cid
        ..danmakuGate = Completer<void>();
      final first = h.service.syncEntries([p1]);
      final second = h.service.syncEntries([p2]);
      final third = h.service.syncEntries([s]);
      await first;
      await second;
      await until(() => net.calls.contains('danmaku ${s.cid}'));
      final state = h.service.syncState.value;
      expect(state.finished.contains(p1.key), isFalse);
      expect(state.finished.contains(p2.key), isFalse);
      net.danmakuGate!.complete();
      await third;
      expect(
        net.calls.where((c) => c == 'comments ${p1.avid}'),
        hasLength(1),
      );
    });
  });
}
