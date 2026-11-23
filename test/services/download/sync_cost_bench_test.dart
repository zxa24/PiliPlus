// LibrePili: what a sync's comments step costs on a video of 83 parts
// (feature-logs/download-sync, review 2 item 7): 200 comments of 10
// replies each, `pb` included, about 5.6 MB a file, every part with its
// copy and its images. Measured: the whole sync's time, the longest the
// UI thread was held (a timer's late ticks), the process' peak RSS.
//
// A benchmark, not run by default (it writes about 1 GB of temporary
// files): LIBREPILI_BENCH=1 flutter test test/services/download/
// sync_cost_bench_test.dart. LIBREPILI_BENCH_OUT=<file> keeps the numbers.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:PiliPlus/grpc/bilibili/community/service/dm/v1.pb.dart';
import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';
import 'package:PiliPlus/services/download/comment_files.dart';
import 'package:PiliPlus/services/download/download_service.dart';
import 'package:PiliPlus/services/download/download_sync.dart';
import 'package:PiliPlus/utils/atomic_text_file.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

import 'download_test_support.dart';

const _parts = 83;
const _roots = 200;
const _replies = 10;

String _pb(int seed, int length) =>
    base64Encode(List.generate(length * 3 ~/ 4, (i) => (seed + i) & 0xff));

Map<String, Object?> _comment(
  int rpid,
  int pbLength, {
  List<Object?>? replies,
}) {
  final image = 'comments_images/${rpid.toRadixString(16)}.webp';
  return {
    'rpid': rpid,
    'mid': rpid * 7,
    'uname': '用户$rpid',
    'avatar': 'https://i0.hdslb.com/bfs/face/$rpid.jpg',
    'content': '评论内容 $rpid ' * 4,
    'ctime': 1761000000 + rpid,
    'like': rpid % 97,
    'replyCount': replies?.length ?? 0,
    'avatarFile': image,
    'files': {'https://i0.hdslb.com/bfs/face/$rpid.jpg': image},
    'pb': _pb(rpid, pbLength),
    'replies': ?replies,
  };
}

List<Map<String, Object?>> _comments() => [
  for (var i = 0; i < _roots; i++)
    _comment(
      1000000 + i,
      4096,
      replies: [
        for (var j = 0; j < _replies; j++)
          _comment(2000000 + i * 100 + j, 2048),
      ],
    ),
];

class _Net implements SyncNetwork {
  _Net(this.fresh);

  final List<Map<String, Object?>> fresh;

  @override
  Future<DmSegMobileReply> danmaku(
    BiliDownloadEntryInfo entry,
    Future<void> Function() beforeRequest,
  ) async => DmSegMobileReply(
    elems: [DanmakuElem(id: Int64(entry.cid), content: 'd')],
  );

  @override
  Future<List<Map<String, Object?>>> comments(
    BiliDownloadEntryInfo entry,
    String folder,
    void Function() check,
    bool Function() cancelled,
  ) async => fresh;

  @override
  Future<Map<String, dynamic>?> view(BiliDownloadEntryInfo entry) async => {};
}

void main() {
  final enabled = Platform.environment['LIBREPILI_BENCH'] != null;
  late Directory storage;
  final h = DownloadHarness();
  final results = <String, Object?>{};

  setUpAll(() async => storage = await initDownloadStorage());
  tearDownAll(() async {
    await closeDownloadStorage(storage);
    if (Platform.environment['LIBREPILI_BENCH_OUT'] case final out?) {
      File(out).writeAsStringSync(
        const JsonEncoder.withIndent(' ').convert(results),
      );
    }
  });
  var started = false;
  tearDown(() async {
    if (started) await h.stop();
    started = false;
    DownloadService.syncNetworkForTest = null;
    DownloadService.syncPausesForTest = null;
  });

  /// The 83 parts, each with its export folder, its comments copy (one
  /// [fetchedAt] for all: copies of one file; [distinct]: each its own)
  /// and its images.
  Future<void> start({required bool distinct}) async {
    final saved = _comments();
    final files = DownloadSync.referencedFiles(saved);
    await GStorage.setting.putAll({
      SettingBoxKey.dlSaveDanmakuXml: false,
      SettingBoxKey.dlSaveDanmakuAss: false,
    });
    await h.start(
      entries: const [fixtureP1, fixtureP2],
      patch: (entry, json) => json
        ..['merged_path'] = path.join(
          h.root.path,
          'x${path.basename(entry)}',
          'x${path.basename(entry)}.mp4',
        ),
      before: (root) {
        final p1 = jsonDecode(
          File(path.join(root.path, fixtureP1, 'entry.json'))
              .readAsStringSync(),
        ) as Map<String, dynamic>;
        final names = <String>[
          'xc_279001',
          'xc_279002',
        ];
        for (var i = 0; i < _parts - 2; i++) {
          final cid = 280000 + i;
          final name = 'xc_$cid';
          names.add(name);
          final dir = Directory(path.join(root.path, '170001', 'c_$cid'))
            ..createSync(recursive: true);
          File(path.join(dir.path, 'entry.json')).writeAsStringSync(
            jsonEncode({
              ...p1,
              'page_data': {
                ...p1['page_data'] as Map,
                'cid': cid,
                'page': 3 + i,
                'part': '第${3 + i}部分',
              },
              'merged_path': path.join(root.path, name, '$name.mp4'),
            }),
          );
        }
        final at = DateTime.now().subtract(const Duration(hours: 2));
        for (final (i, name) in names.indexed) {
          final folder = Directory(
            path.join(root.path, name, 'comments_images'),
          )..createSync(recursive: true);
          File(path.join(root.path, name, '$name.mp4')).writeAsStringSync('v');
          for (final rel in files) {
            File(path.join(root.path, name, rel)).writeAsBytesSync(const [1]);
          }
          final fetchedAt = distinct ? at.add(Duration(minutes: i)) : at;
          File(
            path.join(root.path, name, '$name.comments.json'),
          ).writeAsStringSync(
            const JsonEncoder.withIndent(' ').convert({
              'format': 'librepili-comments-2',
              'oid': 170001,
              'title': '第$i部分',
              'fetchedAt': fetchedAt.toIso8601String(),
              'count': saved.length,
              'comments': saved,
            }),
          );
          expect(folder.existsSync(), isTrue);
        }
      },
    );
    started = true;
    await h.service.knownReadForTest;
    DownloadService.syncNetworkForTest = _Net(_comments());
    DownloadService.syncPausesForTest = (
      between: Duration.zero,
      requests: Duration.zero,
    );
  }

  Future<Map<String, Object?>> measure() async {
    final p1 = h.entry(fixtureP1);
    expect(
      h.service.downloadList.whereType<BiliDownloadEntryInfo>().where(
        (e) => e.avid == p1.avid,
      ),
      hasLength(_parts),
    );
    final size = File(
      path.join(h.root.path, 'xc_279001', 'xc_279001.comments.json'),
    ).lengthSync();
    final baseRss = ProcessInfo.currentRss;
    var peakRss = baseRss;
    var longest = Duration.zero;
    var last = DateTime.now();
    final ticker = Timer.periodic(const Duration(milliseconds: 4), (_) {
      final now = DateTime.now();
      final gap = now.difference(last);
      if (gap > longest) longest = gap;
      last = now;
      final rss = ProcessInfo.currentRss;
      if (rss > peakRss) peakRss = rss;
    });
    final watch = Stopwatch()..start();
    await h.service.syncEntries([p1]);
    watch.stop();
    ticker.cancel();
    expect(h.toasts.last, '同步完成');
    // every part holds the merged comments
    for (final e in h.service.downloadList.whereType<BiliDownloadEntryInfo>()) {
      final file = File(
        path.join(
          path.dirname(e.mergedPath!),
          '${path.basenameWithoutExtension(e.mergedPath!)}.comments.json',
        ),
      );
      expect(file.lengthSync(), greaterThan(size ~/ 2));
    }
    return {
      'parts': _parts,
      'comments': _roots,
      'repliesEach': _replies,
      'fileBytes': size,
      'syncMs': watch.elapsedMilliseconds,
      'longestUiStallMs': longest.inMilliseconds,
      'baseRssMB': baseRss ~/ (1 << 20),
      'peakRssMB': peakRss ~/ (1 << 20),
      'maxRssMB': ProcessInfo.maxRss ~/ (1 << 20),
    };
  }

  test(
    '83 parts, copies of one file',
    () async {
      await start(distinct: false);
      final r = results['copies'] = await measure();
      // ignore: avoid_print
      print('copies of one file: $r');
      // again at once: the setup's garbage (some 500 MB of strings made on
      // this isolate just before) collected by then or not
      final again = results['copiesAgain'] = await measure();
      // ignore: avoid_print
      print('copies of one file, synced again: $again');
    },
    skip: enabled ? false : 'LIBREPILI_BENCH not set',
    timeout: Timeout.none,
  );

  test(
    '83 parts, each its own file',
    () async {
      await start(distinct: true);
      final r = results['distinct'] = await measure();
      // ignore: avoid_print
      print('each its own: $r');
    },
    skip: enabled ? false : 'LIBREPILI_BENCH not set',
    timeout: Timeout.none,
  );

  test(
    'probe: which phase holds the UI thread',
    () async {
      final dir = await Directory.systemTemp.createTemp('bench-probe-');
      final fresh = _comments();
      final file = File(path.join(dir.path, 'a.comments.json'))
        ..writeAsStringSync(
          const JsonEncoder.withIndent(' ').convert({
            'format': 'librepili-comments-2',
            'title': 't',
            'fetchedAt': DateTime.now().toIso8601String(),
            'comments': fresh,
          }),
        );
      Future<int> stall(Future<void> Function() body) async {
        var longest = Duration.zero;
        var last = DateTime.now();
        final ticker = Timer.periodic(const Duration(milliseconds: 4), (_) {
          final now = DateTime.now();
          if (now.difference(last) > longest) longest = now.difference(last);
          last = now;
        });
        await body();
        ticker.cancel();
        return longest.inMilliseconds;
      }

      late EncodedComments encoded;
      final probe = <String, int>{
        'mergeOneFile': await stall(() async {
          encoded = (await CommentFiles.merge(
            fresh: fresh,
            files: [file.path],
            fields: {'format': 'librepili-comments-2'},
          )).comments;
        }),
        'mergeNoFile': await stall(() async {
          await CommentFiles.merge(
            fresh: fresh,
            files: const [],
            fields: {
              'format': 'librepili-comments-2',
            },
          );
        }),
        'heads83': await stall(() async {
          for (var i = 0; i < _parts; i++) {
            CommentFiles.head(file);
          }
        }),
        'write83': await stall(() async {
          for (var i = 0; i < _parts; i++) {
            await writeChunksAtomic(
              File(path.join(dir.path, 'out.json')),
              encoded.chunks('t$i'),
            );
          }
        }),
      };
      results['probe'] = probe;
      // ignore: avoid_print
      print('probe: $probe');
      await dir.delete(recursive: true);
    },
    skip: enabled ? false : 'LIBREPILI_BENCH not set',
    timeout: Timeout.none,
  );

  test(
    'for comparison: the round 1 way, on the UI thread (parse each '
    'part\'s copy, encode once per part)',
    () {
      final saved = _comments();
      final text = const JsonEncoder.withIndent(' ').convert({
        'format': 'librepili-comments-2',
        'comments': saved,
      });
      var longest = Duration.zero;
      final watch = Stopwatch()..start();
      for (var i = 0; i < _parts; i++) {
        final one = Stopwatch()..start();
        jsonDecode(text);
        const JsonEncoder.withIndent(' ').convert({
          'format': 'librepili-comments-2',
          'title': '$i',
          'comments': saved,
        });
        one.stop();
        if (one.elapsed > longest) longest = one.elapsed;
      }
      watch.stop();
      results['round1Way'] = {
        'parseAndEncodeAllMs': watch.elapsedMilliseconds,
        'onePartMs': longest.inMilliseconds,
      };
      // ignore: avoid_print
      print('round 1 way: ${results['round1Way']}');
    },
    skip: enabled ? false : 'LIBREPILI_BENCH not set',
    timeout: Timeout.none,
  );
}
