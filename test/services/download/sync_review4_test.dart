// LibrePili: review 4 of 「同步弹幕和评论」 (feature-logs/download-sync):
// one fetch for an 83-part video with a part that does not read and one
// whose write fails (1); a page folder kept by any file but named OS
// clutter (2); a `.danmaku.xml` seeded only when it reads whole (3); a 0
// id is none (4); the merged comments let go of once no part is queued
// (5); a 合集 of one entry shown as its group (6); comments closed are no
// failure (7); a video synced again fetches again (8); an empty folder
// keeps no page folder (10). Fake networks: no requests.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:PiliPlus/grpc/bilibili/community/service/dm/v1.pb.dart';
import 'package:PiliPlus/grpc/bilibili/main/community/reply/v1.pb.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';
import 'package:PiliPlus/models_new/download/download_info.dart';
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

class _Net implements SyncNetwork {
  final calls = <String>[];
  Completer<void>? danmakuGate;
  int? gateCid;

  /// The answer: the comments closed.
  bool closed = false;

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
  Future<List<Map<String, Object?>>?> comments(
    BiliDownloadEntryInfo entry,
    String folder,
    void Function() check,
    bool Function() cancelled,
  ) async {
    calls.add('comments ${entry.avid}');
    if (closed) return null;
    return [
      {'rpid': 1, 'like': 10, 'pb': ''},
    ];
  }

  @override
  Future<Map<String, dynamic>?> view(BiliDownloadEntryInfo entry) async => {};
}

DownloadPageInfo _page(List<DownloadEntry> entries) => DownloadPageInfo(
  pageId: entries.first.groupId,
  dirPaths: {for (final e in entries) e.pageDirPath},
  title: entries.first.groupTitle,
  cover: '',
  sortKey: 0,
  entries: entries,
);

void main() {
  late Directory storage;
  setUpAll(() async => storage = await initDownloadStorage());
  tearDownAll(() => closeDownloadStorage(storage));

  test('item 4: danmaku whose id is 0 are told apart by what they say', () {
    final merged = DownloadSync.mergeDanmaku(
      DmSegMobileReply(
        elems: [
          DanmakuElem(idStr: '0', content: 'a', progress: 1),
          DanmakuElem(idStr: '0', content: 'b', progress: 2),
          DanmakuElem(content: 'c', progress: 3),
        ],
      ),
      DmSegMobileReply(),
    );
    expect(merged.elems.map((e) => e.content), ['a', 'b', 'c']);
  });

  group('item 3: the XML read whole or not at all', () {
    const head = '<?xml version="1.0" encoding="UTF-8"?>\n<i>';
    test('whole: read', () {
      expect(
        DownloadExtras.xmlToDanmakuStrict(
          '$head<d p="1.0,1,25,16777215,0,0,h,7,0">a</d>\n</i>\n',
        ),
        hasLength(1),
      );
    });
    test('a malformed element, an element without p, cut short: not', () {
      for (final xml in [
        '$head<d p="1.0,1,25,16777215">a</d><d p="x,1">b</d></i>',
        '$head<d p="1.0,1,25,16777215">a</d><d>b</d></i>',
        '$head<d p="1.0,1,25,16777215">a</d><d p="2.0,1,25,1">b',
        '$head<d p="1.0,1,25,16777215">a</d>',
      ]) {
        expect(DownloadExtras.xmlToDanmakuStrict(xml), isNull, reason: xml);
      }
    });
  });

  test('item 6: a 合集 of one entry is shown as its group', () {
    final alone = fixtureEntry(listFixtures, fixtureP1)
      ..ugcSeason = const UgcSeasonRecord(id: 88, title: '夹具合集', order: 0);
    expect(showsAsGroup(_page([alone])), isTrue);
    expect(_page([alone]).title, '夹具合集');
    expect(
      showsAsGroup(_page([fixtureEntry(listFixtures, fixtureP1)])),
      isFalse,
    );
    expect(
      showsAsGroup(
        _page([
          fixtureEntry(listFixtures, fixtureP1),
          fixtureEntry(listFixtures, fixtureP2),
        ]),
      ),
      isTrue,
    );
  });

  group('item 7: comments closed', () {
    tearDown(() => DownloadExtras.mainListForTest = null);
    for (final code in DownloadExtras.commentsClosedCodes) {
      for (final strict in [true, false]) {
        test('$code on the first page (${strict ? 'a sync' : 'a download'}):'
            ' closed, not a failure', () async {
          DownloadExtras.mainListForTest = (cursor) async =>
              Error('已关闭', code: code);
          await expectLater(
            DownloadExtras.fetchComments(
              fixtureEntry(listFixtures, fixtureP1),
              Directory.systemTemp.path,
              check: () {},
              strict: strict,
            ),
            throwsA(isA<CommentsClosed>()),
          );
        });
      }
    }
    test('another code on the first page is a failure as before', () async {
      DownloadExtras.mainListForTest = (cursor) async =>
          const Error('no', code: 12345);
      await expectLater(
        DownloadExtras.fetchComments(
          fixtureEntry(listFixtures, fixtureP1),
          Directory.systemTemp.path,
          check: () {},
          strict: true,
        ),
        throwsA(isA<StateError>()),
      );
      // the type is still the one the reply list answers with
      expect(MainListReply(), isA<MainListReply>());
    });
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
    });

    String exportOf(String name) => path.join(h.root.path, name);
    final p1Name = path.basename(fixtureP1);
    final p2Name = path.basename(fixtureP2);
    File commentsOf(String name) =>
        File(path.join(exportOf(name), '$name.comments.json'));

    Future<void> start({void Function(Directory root)? before}) async {
      await h.start(
        patch: (entry, json) {
          if (entry != fixtureS) {
            final name = path.basename(entry);
            json['merged_path'] = path.join(exportOf(name), '$name.mp4');
          }
          return json;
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

    Iterable<String> commentCalls() =>
        net.calls.where((c) => c.startsWith('comments'));

    test('item 1: 83 parts, one whose file does not read and one whose '
        'write fails: one comments fetch', () async {
      const parts = 83;
      final names = [p1Name, p2Name];
      await start(
        before: (root) {
          final p1 = jsonDecode(
            File(path.join(root.path, fixtureP1, 'entry.json'))
                .readAsStringSync(),
          ) as Map<String, dynamic>;
          for (var i = 0; i < parts - 2; i++) {
            final cid = 280000 + i;
            final name = 'c_$cid';
            names.add(name);
            final dir = Directory(path.join(root.path, '170001', name))
              ..createSync(recursive: true);
            File(path.join(dir.path, PathUtils.danmakuName))
                .writeAsBytesSync(const []);
            File(path.join(dir.path, 'entry.json')).writeAsStringSync(
              jsonEncode({
                ...p1,
                'page_data': {
                  ...p1['page_data'] as Map,
                  'cid': cid,
                  'page': 3 + i,
                },
                'merged_path': path.join(exportOf(name), '$name.mp4'),
              }),
            );
            Directory(exportOf(name)).createSync();
            File(path.join(exportOf(name), '$name.mp4')).writeAsStringSync('v');
          }
          // part 10's comments do not read; part 20's cannot be written
          File(
            path.join(exportOf(names[10]), '${names[10]}.comments.json'),
          ).writeAsStringSync('{not json');
          Directory(
            path.join(exportOf(names[20]), '${names[20]}.comments.json.part'),
          ).createSync();
        },
      );
      final all = h.service.downloadList
          .whereType<BiliDownloadEntryInfo>()
          .where((e) => e.avid == 170001)
          .toList();
      expect(all, hasLength(parts));
      await h.service.syncEntries(all);
      await settle();
      expect(commentCalls(), hasLength(1));
      expect(h.toasts.last, '同步完成，2项失败');
      expect(
        File(
          path.join(exportOf(names[10]), '${names[10]}.comments.json'),
        ).readAsStringSync(),
        '{not json',
      );
      expect(commentsOf(names[50]).existsSync(), isTrue);
    });

    test('item 2: a hidden file of someone\'s keeps the page folder; named '
        'OS clutter does not', () async {
      await start();
      final page = h.entry(fixtureP1).pageDirPath;
      final notes = File(path.join(page, '.notes'))..writeAsStringSync('mine');
      await h.service.deleteGroup([h.entry(fixtureP1), h.entry(fixtureP2)]);
      expect(notes.readAsStringSync(), 'mine');
      expect(Directory(page).existsSync(), isTrue);
    });

    test('item 2: .DS_Store, Thumbs.db, desktop.ini and ._ files do not keep '
        'it', () async {
      await start();
      final page = h.entry(fixtureP1).pageDirPath;
      for (final name in ['.DS_Store', 'Thumbs.db', 'desktop.ini', '._c']) {
        File(path.join(page, name)).writeAsStringSync('x');
      }
      await h.service.deleteGroup([h.entry(fixtureP1), h.entry(fixtureP2)]);
      expect(Directory(page).existsSync(), isFalse);
    });

    test('item 10: an empty folder keeps no page folder; one with something '
        'in it does', () async {
      await start();
      final page = h.entry(fixtureP1).pageDirPath;
      Directory(path.join(page, 'c_empty')).createSync();
      await h.service.deleteGroup([h.entry(fixtureP1), h.entry(fixtureP2)]);
      expect(Directory(page).existsSync(), isFalse);
    });

    test('item 10 (control): a folder with a file in it keeps it', () async {
      await start();
      final page = h.entry(fixtureP1).pageDirPath;
      final kept = File(path.join(page, 'c_x', 'note.txt'))
        ..createSync(recursive: true);
      await h.service.deleteGroup([h.entry(fixtureP1), h.entry(fixtureP2)]);
      expect(kept.existsSync(), isTrue);
    });

    test('item 3: an XML with a danmaku that does not read is not seeded '
        'from nor written over', () async {
      await start();
      final p1 = h.entry(fixtureP1);
      final pb = File(path.join(p1.entryDirPath, PathUtils.danmakuName))
        ..deleteSync();
      const xmlText =
          '<?xml version="1.0" encoding="UTF-8"?>\n<i>'
          '<d p="1.0,1,25,16777215,0,0,h,5,0">old</d>\n'
          '<d p="garbage">broken</d>\n</i>\n';
      final xml = File(
        path.join(exportOf(p1Name), '$p1Name${DownloadExtras.xmlSuffix}'),
      )..writeAsStringSync(xmlText);
      await h.service.syncEntries([p1]);
      await settle();
      expect(h.toasts.last, '同步完成，1项失败');
      expect(xml.readAsStringSync(), xmlText);
      expect(pb.existsSync(), isFalse);
    });

    test(
      'item 5: the merged comments are held while a part of the video is '
      'queued, let go after, and read back for a part that needs them',
      () async {
        await start();
        Directory(exportOf(p2Name)).renameSync('${exportOf(p2Name)}.away');
        final p1 = h.entry(fixtureP1);
        final s = h.entry(fixtureS);
        net
          ..gateCid = s.cid
          ..danmakuGate = Completer<void>();
        final first = h.service.syncEntries([p1]);
        final held = h.service.syncEntries([s]);
        await first;
        await until(() => net.calls.contains('danmaku ${s.cid}'));
        // the session goes on (the bangumi episode held), the video's parts
        // are all done: only its hash and parts are kept
        expect(h.service.syncCommentsHeldForTest(p1.avid), isFalse);
        Directory('${exportOf(p2Name)}.away').renameSync(exportOf(p2Name));
        final later = h.service.syncEntries([h.entry(fixtureP2)]);
        net.danmakuGate!.complete();
        await held;
        await later;
        expect(commentCalls(), hasLength(1));
        expect(
          CommentFiles.contentHash(commentsOf(p2Name).readAsBytesSync()),
          CommentFiles.contentHash(commentsOf(p1Name).readAsBytesSync()),
        );
      },
    );

    test('item 5: held while another part of the video is queued', () async {
      await start();
      final p1 = h.entry(fixtureP1);
      final p2 = h.entry(fixtureP2);
      final s = h.entry(fixtureS);
      net
        ..gateCid = s.cid
        ..danmakuGate = Completer<void>();
      final run = h.service.syncEntries([p1, s, p2]);
      await until(() => net.calls.contains('danmaku ${s.cid}'));
      expect(h.service.syncCommentsHeldForTest(p1.avid), isTrue);
      net.danmakuGate!.complete();
      await run;
      expect(commentCalls(), hasLength(1));
    });

    test('item 7: comments closed: nothing written, nothing failed, asked '
        'once', () async {
      await start(
        before: (root) => File(
          path.join(exportOf(p1Name), '$p1Name.comments.json'),
        ).writeAsStringSync('saved before'),
      );
      net.closed = true;
      await h.service.syncEntries([h.entry(fixtureP1), h.entry(fixtureP2)]);
      await settle();
      expect(h.toasts.last, '同步完成');
      expect(commentCalls(), hasLength(1));
      expect(commentsOf(p1Name).readAsStringSync(), 'saved before');
      expect(commentsOf(p2Name).existsSync(), isFalse);
    });

    test('item 8: a part synced again fetches again', () async {
      await start();
      final p1 = h.entry(fixtureP1);
      final s = h.entry(fixtureS);
      net
        ..gateCid = s.cid
        ..danmakuGate = Completer<void>();
      final first = h.service.syncEntries([p1]);
      final held = h.service.syncEntries([s]);
      await first;
      final again = h.service.syncEntries([h.entry(fixtureP1)]);
      net.danmakuGate!.complete();
      await held;
      await again;
      expect(commentCalls(), hasLength(2));
    });
  });
}
