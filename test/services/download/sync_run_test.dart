// LibrePili: 「同步弹幕和评论」 run by the download service (feature-logs/
// download-sync design §6; AC9–AC14, AC16): both, whatever the settings say;
// one video at a time; a video's comments once for all its parts; a delete
// stops it for that one, a wall for the run; a step that fails leaves its
// files as they were. A fake network: nothing is asked of bilibili.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:PiliPlus/grpc/bilibili/community/service/dm/v1.pb.dart';
import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';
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
import 'yt_download_test_support.dart';

DanmakuElem _dm(int id, int ms) =>
    DanmakuElem(id: Int64(id), progress: ms, content: 'd$id');

Map<String, Object?> _c(int rpid, {int like = 0}) => {
  'rpid': rpid,
  'like': like,
  'pb': '',
};

class _Net implements SyncNetwork {
  /// Each call, in order: `danmaku <cid>`, `comments <aid>`, `view <aid>`.
  final calls = <String>[];

  /// When each danmaku call began and ended.
  final spans = <(DateTime, DateTime)>[];

  /// The danmaku answer of a cid (default: one new danmaku).
  Map<int, List<DanmakuElem>> danmakuOf = {};
  Object? danmakuError;
  int? wallAtCid;
  Completer<void>? gate;
  int? gateCid;

  List<Map<String, Object?>> fresh = [_c(2, like: 2), _c(1, like: 10)];
  Object? commentsError;
  Completer<void>? commentsGate;

  /// The images' cancel check of the last comments call.
  bool Function()? lastCancelled;

  Map<String, dynamic>? viewAnswer = {
    'ugc_season': {
      'id': 88,
      'title': '夹具合集',
      'sections': [
        {
          'id': 1,
          'episodes': [
            {'aid': 1},
            {'aid': 170001},
          ],
        },
      ],
    },
  };

  @override
  Future<DmSegMobileReply> danmaku(
    BiliDownloadEntryInfo entry,
    Future<void> Function() beforeRequest,
  ) async {
    await beforeRequest();
    final begin = DateTime.now();
    calls.add('danmaku ${entry.cid}');
    if (entry.cid == wallAtCid) throw const SyncWall('-352');
    if (entry.cid == gateCid) await gate!.future;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    spans.add((begin, DateTime.now()));
    if (danmakuError case final e?) throw e;
    return DmSegMobileReply(elems: danmakuOf[entry.cid] ?? [_dm(900, 50)]);
  }

  @override
  Future<List<Map<String, Object?>>> comments(
    BiliDownloadEntryInfo entry,
    String folder,
    void Function() check,
    bool Function() cancelled,
  ) async {
    calls.add('comments ${entry.avid}');
    lastCancelled = cancelled;
    if (commentsGate case final gate?) await gate.future;
    if (commentsError case final e?) throw e;
    return fresh;
  }

  @override
  Future<Map<String, dynamic>?> view(BiliDownloadEntryInfo entry) async {
    calls.add('view ${entry.avid}');
    return viewAnswer;
  }
}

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
      between: const Duration(milliseconds: 30),
      requests: Duration.zero,
    );
    // the saving switches off: a sync does both anyway (design §1.2)
    await GStorage.setting.putAll({
      SettingBoxKey.dlSaveComments: false,
      SettingBoxKey.dlSaveDanmakuXml: false,
      SettingBoxKey.dlSaveDanmakuAss: false,
    });
  });
  tearDown(() async {
    await h.stop();
    DownloadService.syncNetworkForTest = null;
    DownloadService.syncPausesForTest = null;
  });

  String exportOf(String folder) => path.join(h.root.path, 'export $folder');

  /// P1 and P2 of one video (each beside its video, P1 with saved comments,
  /// danmaku and an XML) and the bangumi episode.
  Future<void> start({bool exported = true}) => h.start(
    patch: (entry, json) {
      if (exported && entry != fixtureS) {
        final name = path.basename(entry);
        json['merged_path'] = path.join(exportOf(name), '$name.mp4');
      }
      return json;
    },
    before: (root) {
      if (!exported) return;
      for (final e in [fixtureP1, fixtureP2]) {
        final name = path.basename(e);
        Directory(exportOf(name)).createSync(recursive: true);
        File(path.join(exportOf(name), '$name.mp4')).writeAsStringSync('v');
      }
      final p1 = path.basename(fixtureP1);
      File(path.join(exportOf(p1), '$p1.comments.json')).writeAsStringSync(
        jsonEncode({
          'format': 'librepili-comments-2',
          'fetchedAt': '2026-01-01T00:00:00.000',
          'comments': [_c(1, like: 1), _c(3)],
        }),
      );
      File(
        path.join(exportOf(p1), '$p1${DownloadExtras.xmlSuffix}'),
      ).writeAsStringSync('old xml');
    },
  );

  List<int> rpids(String folder) {
    final file = File(path.join(exportOf(folder), '$folder.comments.json'));
    return [
      for (final c in jsonDecode(file.readAsStringSync())['comments'] as List)
        c['rpid'] as int,
    ];
  }

  test('AC9 / AC14: both, settings off; comments once for the two parts, '
      'merged; the 合集 filled in', () async {
    await start();
    final p1 = h.entry(fixtureP1);
    final p2 = h.entry(fixtureP2);
    File(path.join(p1.entryDirPath, PathUtils.danmakuName)).writeAsBytesSync(
      DmSegMobileReply(elems: [_dm(1, 10)]).writeToBuffer(),
    );
    await h.service.syncEntries([p1, p2]);

    expect(net.calls, [
      'danmaku 279001',
      'comments 170001',
      'view 170001',
      'danmaku 279002',
    ]);
    final pb = DmSegMobileReply.fromBuffer(
      File(path.join(p1.entryDirPath, PathUtils.danmakuName)).readAsBytesSync(),
    );
    expect(pb.elems.map((e) => e.id.toInt()), [1, 900]);
    // the XML there is rewritten; none made where the setting is off
    final p1Name = path.basename(fixtureP1);
    final p2Name = path.basename(fixtureP2);
    expect(
      File(
        path.join(exportOf(p1Name), '$p1Name${DownloadExtras.xmlSuffix}'),
      ).readAsStringSync(),
      contains('d900'),
    );
    expect(
      File(
        path.join(exportOf(p2Name), '$p2Name${DownloadExtras.xmlSuffix}'),
      ).existsSync(),
      isFalse,
    );
    // one file for both parts: fetched first, the rest after
    expect(rpids(p1Name), [2, 1, 3]);
    expect(rpids(p2Name), [2, 1, 3]);
    final json = jsonDecode(
      File(
        path.join(exportOf(p2Name), '$p2Name.comments.json'),
      ).readAsStringSync(),
    ) as Map;
    expect(json['title'], p2.showTitle);
    expect(json['firstFetchedAt'], startsWith('2026-01-01'));
    // the 合集, on both, saved
    expect(p1.ugcSeason?.order, 1);
    expect(p2.ugcSeason?.id, 88);
    await settle();
    expect(
      readEntryJson(h.root.path, fixtureP2)[UgcSeasonRecord.jsonKey],
      containsPair('order', 1),
    );
    expect(h.toasts.last, '同步完成');
    expect(h.service.syncState.value.idle, isTrue);
  });

  test('AC10: one video after another, paced', () async {
    await start();
    await h.service.syncEntries([h.entry(fixtureP1), h.entry(fixtureP2)]);
    expect(net.spans, hasLength(2));
    final (_, firstEnd) = net.spans[0];
    final (secondBegin, _) = net.spans[1];
    expect(
      secondBegin.difference(firstEnd),
      greaterThanOrEqualTo(const Duration(milliseconds: 25)),
    );
  });

  test('AC12: a wall stops the run and says so', () async {
    await start();
    net.wallAtCid = 279001;
    await h.service.syncEntries([h.entry(fixtureP1), h.entry(fixtureP2)]);
    expect(net.calls, ['danmaku 279001']);
    expect(h.toasts.last, contains('风控'));
    expect(h.service.syncState.value.idle, isTrue);
  });

  test('AC11: deleted while it syncs: nothing written, nothing made '
      'again; the next one goes on', () async {
    await start();
    final p1 = h.entry(fixtureP1);
    net
      ..gateCid = 279001
      ..gate = Completer<void>();
    final run = h.service.syncEntries([p1, h.entry(fixtureP2)]);
    await until(() => net.calls.isNotEmpty);
    final deleting = h.service.deleteDownload(entry: p1, removeList: true);
    await settle();
    net.gate!.complete();
    await deleting;
    await run;
    expect(Directory(p1.entryDirPath).existsSync(), isFalse);
    // P1 stopped after its danmaku came; P2 does the video's comments
    expect(net.calls, [
      'danmaku 279001',
      'danmaku 279002',
      'comments 170001',
      'view 170001',
    ]);
  });

  test('AC13: a step that fails leaves its file byte for byte', () async {
    await start();
    final p1Name = path.basename(fixtureP1);
    final file = File(path.join(exportOf(p1Name), '$p1Name.comments.json'));
    final before = file.readAsBytesSync();
    net.commentsError = StateError('no answer');
    await h.service.syncEntries([h.entry(fixtureP1)]);
    expect(file.readAsBytesSync(), before);
    expect(h.toasts.last, '同步完成，1项失败');
  });

  test('danmaku only without a video beside it (design §1.3)', () async {
    await start(exported: false);
    await h.service.syncEntries([h.entry(fixtureP1)]);
    expect(net.calls, ['danmaku 279001', 'view 170001']);
  });

  test('AC16: YouTube entries: nothing asked, nothing run', () async {
    await start();
    await h.service.syncEntries([ytEntry(h.root)]);
    expect(net.calls, isEmpty);
    expect(h.toasts, isEmpty);
  });

  test('an unreadable danmaku file is not written over', () async {
    await start();
    final p1 = h.entry(fixtureP1);
    final pb = File(path.join(p1.entryDirPath, PathUtils.danmakuName))
      ..writeAsBytesSync([0xFF, 0xFF, 0xFF]);
    await h.service.syncEntries([p1]);
    expect(pb.readAsBytesSync(), [0xFF, 0xFF, 0xFF]);
    expect(h.toasts.last, '同步完成，1项失败');
  });
}
