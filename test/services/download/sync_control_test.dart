// LibrePili: a sync's file safety and run control (feature-logs/download-
// sync, review 1 items 1, 2, 6, 7, 8, 10, 12): a comments file it cannot
// read is left alone; a delete takes only what it is asked to and waits for
// a sync writing into that part; a 合集 record known only in memory is
// saved; a delete in a pause, a wall over several runs, a list read again
// and a run that throws are all handled. A fake network: no requests.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:PiliPlus/grpc/bilibili/community/service/dm/v1.pb.dart';
import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';
import 'package:PiliPlus/pages/download/controller.dart';
import 'package:PiliPlus/services/download/download_extras.dart';
import 'package:PiliPlus/services/download/download_service.dart';
import 'package:PiliPlus/services/download/download_sync.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

import 'download_test_support.dart';

Map<String, Object?> _c(int rpid, {int like = 0}) => {
  'rpid': rpid,
  'like': like,
  'pb': '',
};

class _Net implements SyncNetwork {
  final calls = <String>[];
  int? wallAtCid;
  Completer<void>? danmakuGate;
  int? gateCid;
  Future<void> Function()? onDanmaku;

  @override
  Future<DmSegMobileReply> danmaku(
    BiliDownloadEntryInfo entry,
    Future<void> Function() beforeRequest,
  ) async {
    await beforeRequest();
    calls.add('danmaku ${entry.cid}');
    if (entry.cid == wallAtCid) throw const SyncWall('412');
    if (entry.cid == gateCid) await danmakuGate!.future;
    await onDanmaku?.call();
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
    return [_c(2, like: 2), _c(1, like: 10)];
  }

  /// An answer without a 合集 by default (no failure).
  Map<String, dynamic>? viewAnswer = {};

  @override
  Future<Map<String, dynamic>?> view(BiliDownloadEntryInfo entry) async {
    calls.add('view ${entry.avid}');
    return viewAnswer;
  }
}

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

void main() {
  late Directory storage;
  final h = DownloadHarness();
  late _Net net;

  setUpAll(() async => storage = await initDownloadStorage());
  tearDownAll(() => closeDownloadStorage(storage));
  setUp(() async {
    net = _Net();
    DownloadService.syncNetworkForTest = net;
    DownloadService.syncPausesForTest = (
      between: const Duration(milliseconds: 40),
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
    DownloadService.syncPartWriteGateForTest = null;
  });

  // named like its video: the export's own folder, as a delete sees it
  String exportOf(String folder) => path.join(h.root.path, folder);
  final p1Name = path.basename(fixtureP1);
  final p2Name = path.basename(fixtureP2);
  File commentsOf(String name) =>
      File(path.join(exportOf(name), '$name.comments.json'));

  Future<void> copyIn({
    Map<String, Object?> Function(String entry, Map<String, dynamic> json)?
    patch,
  }) => h.start(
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

  /// P1 and P2 each beside its video; [patch] changes their records. Ends
  /// once the transcripts' background read of the list is done: it walks
  /// the live list, and a delete during it is a race of its own (not this
  /// feature's; review 1 report).
  Future<void> start({
    Map<String, Object?> Function(String entry, Map<String, dynamic> json)?
    patch,
  }) async {
    await copyIn(patch: patch);
    await h.service.knownReadForTest;
  }

  group('item 1: an old comments file the merge cannot read', () {
    test('format 1 (with rpids): read into the merge', () async {
      await start();
      commentsOf(p2Name).writeAsStringSync(
        jsonEncode({
          'format': 'librepili-comments-1',
          'fetchedAt': '2025-01-01T00:00:00.000',
          'comments': [
            {'rpid': 7, 'content': 'old', 'like': 1},
          ],
        }),
      );
      await h.service.syncEntries([h.entry(fixtureP1)]);
      for (final name in [p1Name, p2Name]) {
        final json = jsonDecode(commentsOf(name).readAsStringSync()) as Map;
        expect((json['comments'] as List).map((c) => c['rpid']), [2, 1, 7]);
      }
      expect(h.toasts.last, '同步完成');
    });

    test('unreadable: that part left byte for byte, and counted', () async {
      await start();
      commentsOf(p2Name).writeAsStringSync('{"format": "librepili-comm');
      final before = commentsOf(p2Name).readAsBytesSync();
      await h.service.syncEntries([h.entry(fixtureP1)]);
      expect(commentsOf(p2Name).readAsBytesSync(), before);
      expect(commentsOf(p1Name).existsSync(), isTrue);
      expect(h.toasts.last, '同步完成，1项失败');
    });

    test('a comment without its rpid: left, counted', () async {
      await start();
      commentsOf(p2Name).writeAsStringSync(
        jsonEncode({
          'format': 'librepili-comments-2',
          'comments': [
            {'content': 'no id', 'pb': ''},
          ],
        }),
      );
      final before = commentsOf(p2Name).readAsBytesSync();
      await h.service.syncEntries([h.entry(fixtureP1)]);
      expect(commentsOf(p2Name).readAsBytesSync(), before);
      expect(h.toasts.last, '同步完成，1项失败');
    });
  });

  test('item 2: deleting a group\'s last entry leaves a part of its folder '
      'that is listed in another group', () async {
    await start(
      patch: (entry, json) => json
        ..[UgcSeasonRecord.jsonKey] = UgcSeasonRecord(
          id: entry == fixtureP1 ? 1 : 2,
          title: 't',
          order: 0,
        ).toJson(),
    );
    final groups = buildDownloadPages(
      h.service.downloadList.where((e) => e.key != h.entry(fixtureS).key),
      badge: (_) => null,
    );
    expect(groups, hasLength(2));
    final p2 = h.entry(fixtureP2);
    await h.service.deleteGroup([p2]);
    expect(Directory(p2.entryDirPath).existsSync(), isFalse);
    expect(Directory(h.entry(fixtureP1).entryDirPath).existsSync(), isTrue);
  });

  test('item 6: the XML fails, the ASS is still written, the step fails; '
      'the next sync writes the XML', () async {
    await GStorage.setting.putAll({
      SettingBoxKey.dlSaveDanmakuXml: true,
      SettingBoxKey.dlSaveDanmakuAss: true,
    });
    await start();
    final xml = path.join(
      exportOf(p1Name),
      '$p1Name${DownloadExtras.xmlSuffix}',
    );
    final ass = File(
      path.join(exportOf(p1Name), '$p1Name${DownloadExtras.assSuffix}'),
    );
    // its .part cannot be made: a folder in its place
    final blocker = Directory('$xml.part')..createSync();
    await h.service.syncEntries([h.entry(fixtureP1)]);
    expect(ass.existsSync(), isTrue);
    expect(File(xml).existsSync(), isFalse);
    expect(h.toasts.last, '同步完成，1项失败');
    blocker.deleteSync();
    await h.service.syncEntries([h.entry(fixtureP1)]);
    expect(File(xml).existsSync(), isTrue);
  });

  test('item 12: danmaku_count is the danmaku saved', () async {
    await start();
    await h.service.syncEntries([h.entry(fixtureP1)]);
    await settle();
    expect(readEntryJson(h.root.path, fixtureP1)['danmaku_count'], 1);
  });

  test('item 7: a 合集 known only in memory is saved by a sync', () async {
    await start(
      patch: (entry, json) => entry == fixtureP1
          ? (json
              ..[UgcSeasonRecord.jsonKey] = const UgcSeasonRecord(
                id: 88,
                title: '夹具合集',
                order: 0,
              ).toJson())
          : json,
    );
    final p2 = h.entry(fixtureP2);
    buildDownloadPages(h.service.downloadList, badge: (_) => null);
    expect(p2.inferredSeason?.id, 88);
    expect(p2.ugcSeason, isNull);
    expect(
      readEntryJson(
        h.root.path,
        fixtureP2,
      ).containsKey(UgcSeasonRecord.jsonKey),
      isFalse,
    );
    net.viewAnswer = _season(p2.avid);
    await h.service.syncEntries([p2]);
    await settle();
    expect(
      readEntryJson(h.root.path, fixtureP2)[UgcSeasonRecord.jsonKey],
      containsPair('id', 88),
    );
    expect(p2.ugcSeason?.id, 88);
    expect(p2.inferredSeason, isNull);
    final info = jsonDecode(
      File(
        path.join(exportOf(p2Name), DownloadExtras.infoName),
      ).readAsStringSync(),
    ) as Map;
    expect(info[UgcSeasonRecord.jsonKey], containsPair('id', 88));
  });

  test('item 8: deleting a part another part\'s sync is writing into waits '
      'for that write, and nothing more goes in', () async {
    await start();
    final p2 = h.entry(fixtureP2);
    final gate = Completer<void>();
    DownloadService.syncPartWriteGateForTest = (part) async {
      if (part.key == p2.key) await gate.future;
    };
    final run = h.service.syncEntries([h.entry(fixtureP1)]);
    await until(() => net.calls.contains('comments 170001'));
    await settle();
    var deleted = false;
    final deleting = h.service
        .deleteDownload(entry: p2, removeList: true, deleteExported: true)
        .then((_) => deleted = true);
    await settle(60);
    expect(deleted, isFalse, reason: 'waits for the write into P2');
    gate.complete();
    await deleting;
    await run;
    expect(Directory(exportOf(p2Name)).existsSync(), isFalse);
    expect(commentsOf(p1Name).existsSync(), isTrue);
  });

  group('item 10: run control', () {
    test('a delete during the pause is honoured', () async {
      await start();
      final p1 = h.entry(fixtureP1);
      final p2 = h.entry(fixtureP2);
      DownloadService.syncPausesForTest = (
        between: const Duration(milliseconds: 300),
        requests: Duration.zero,
      );
      final run = h.service.syncEntries([p1, p2]);
      // P1 done: the pause before P2 runs
      await until(() => h.service.syncState.value.finished.contains(p1.key));
      await h.service.deleteDownload(entry: p2, removeList: true);
      await run;
      expect(net.calls.where((c) => c.startsWith('danmaku')), [
        'danmaku 279001',
      ]);
    });

    test('a wall stops the runs queued behind it, one toast', () async {
      await start();
      net.wallAtCid = 279001;
      final first = h.service.syncEntries([h.entry(fixtureP1)]);
      final second = h.service.syncEntries([h.entry(fixtureP2)]);
      await Future.wait([first, second]);
      expect(net.calls, ['danmaku 279001']);
      expect(h.toasts.where((t) => t.contains('风控')), hasLength(1));
      expect(h.toasts, hasLength(1));
      expect(h.service.syncState.value.idle, isTrue);
      // once none is left, a new sync tries again
      net.wallAtCid = null;
      await h.service.syncEntries([h.entry(fixtureP2)]);
      expect(net.calls.last, 'view 170001');
    });

    test(
      'the list read again mid-run: the rest found by key and folder',
      () async {
        await start();
        net
          ..gateCid = 279001
          ..danmakuGate = Completer<void>();
        final run = h.service.syncEntries([
          h.entry(fixtureP1),
          h.entry(fixtureP2),
        ]);
        await until(() => net.calls.isNotEmpty);
        final before = h.entry(fixtureP2);
        h.service.initDownloadList();
        await h.service.waitForInitialization;
        expect(identical(h.entry(fixtureP2), before), isFalse);
        net.danmakuGate!.complete();
        await run;
        expect(net.calls, contains('danmaku 279002'));
        expect(h.toasts.last, '同步完成');
      },
    );

    test('a video gone from the list is counted in the toast', () async {
      await start();
      final p2 = h.entry(fixtureP2);
      net.onDanmaku = () async {
        if (net.calls.length == 1) h.service.downloadList.remove(p2);
      };
      await h.service.syncEntries([h.entry(fixtureP1), p2]);
      expect(h.toasts.last, '同步完成，1个已不在列表中');
    });

    test('a run that throws after its videos leaves nothing waiting', () async {
      await start();
      DownloadService.toastForTest = (_) => throw StateError('toast');
      await h.service.syncEntries([h.entry(fixtureP1), h.entry(fixtureP2)]);
      final state = h.service.syncState.value;
      expect(state.idle, isTrue);
      expect(state.queued, isEmpty);
      DownloadService.toastForTest = h.toasts.add;
      // and the next one runs
      await h.service.syncEntries([h.entry(fixtureP1)]);
      expect(h.toasts.last, '同步完成');
    });
  });

  test('item 4: the comment images\' cancel check follows a delete', () async {
    await start();
    final p1 = h.entry(fixtureP1);
    bool Function()? cancelled;
    DownloadService.syncNetworkForTest = _CancelProbe((c) => cancelled = c);
    final run = h.service.syncEntries([p1]);
    await until(() => cancelled != null);
    expect(cancelled!(), isFalse);
    final deleting = h.service.deleteDownload(entry: p1, removeList: true);
    await settle();
    expect(cancelled!(), isTrue);
    _CancelProbe.release.complete();
    await deleting;
    await run;
  });
}

/// Holds its comments call until [release], telling the test the images'
/// cancel check.
class _CancelProbe extends _Net {
  _CancelProbe(this.told);

  final void Function(bool Function() cancelled) told;
  static var release = Completer<void>();

  @override
  Future<List<Map<String, Object?>>> comments(
    BiliDownloadEntryInfo entry,
    String folder,
    void Function() check,
    bool Function() cancelled,
  ) async {
    told(cancelled);
    await release.future;
    release = Completer<void>();
    return const [];
  }
}
