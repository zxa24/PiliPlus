// LibrePili: what a sync and a download fetch of comments keep (feature-
// logs/download-sync, review 1 items 3 and 4): a sync never takes a part of
// the list for all of it — a page or replies that fail fail it, an image's
// HTTP 412 is a wall; a download keeps what it got but marks it `partial`,
// and another part does not copy a partial list, nor one whose images are
// not there to copy. Fake reply lists and a fake image server: no network.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:PiliPlus/grpc/bilibili/main/community/reply/v1.pb.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';
import 'package:PiliPlus/services/download/download_extras.dart';
import 'package:PiliPlus/services/download/download_sync.dart';
import 'package:dio/dio.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

import 'download_test_support.dart';

/// Answers images with [status], counting them.
class _Images implements HttpClientAdapter {
  int status = 200;
  final asked = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    asked.add(options.uri.toString());
    return ResponseBody.fromBytes([1, 2, 3], status);
  }

  @override
  void close({bool force = false}) {}
}

ReplyInfo _root(int id, {int count = 0, String face = ''}) => ReplyInfo(
  id: Int64(id),
  count: Int64(count),
  member: Member(face: face),
  content: Content(message: 'c$id'),
);

void main() {
  late Directory storage;
  late Directory dir;
  final images = _Images();
  final entry = fixtureEntry(listFixtures, fixtureP1);

  setUpAll(() async {
    storage = await initDownloadStorage();
    Request.dio = Dio()..httpClientAdapter = images;
  });
  tearDownAll(() => closeDownloadStorage(storage));
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('sync-fetch-');
    images
      ..status = 200
      ..asked.clear();
  });
  tearDown(() async {
    DownloadExtras.mainListForTest = null;
    DownloadExtras.detailListForTest = null;
    try {
      await dir.delete(recursive: true);
    } catch (_) {}
  });

  /// Page 1 holds [first]; page 2 fails with [second] unless null (then it
  /// is the end).
  void pages(List<ReplyInfo> first, {LoadingState<MainListReply>? second}) {
    DownloadExtras.mainListForTest = (cursor) async => cursor == null
        ? Success(
            MainListReply(
              replies: first,
              cursor: CursorReply(isEnd: second == null, next: Int64(2)),
            ),
          )
        : second!;
  }

  Future<({List<Map<String, Object?>> items, int images, bool partial})> fetch({
    required bool strict,
  }) => DownloadExtras.fetchComments(
    entry,
    dir.path,
    check: () {},
    strict: strict,
  );

  group('item 3: a failure after page one', () {
    test('a sync: fails', () async {
      pages([_root(1)], second: const Error('no'));
      await expectLater(fetch(strict: true), throwsA(isA<StateError>()));
    });

    test('a sync: a wall there is a wall', () async {
      pages([_root(1)], second: const Error('风控', code: -352));
      await expectLater(fetch(strict: true), throwsA(isA<SyncWall>()));
    });

    test('a download: what came is kept, marked partial', () async {
      pages([_root(1)], second: const Error('no'));
      final got = await fetch(strict: false);
      expect(got.items.map((c) => c['rpid']), [1]);
      expect(got.partial, isTrue);
    });

    test('the whole list: not partial', () async {
      pages([_root(1), _root(2)]);
      final got = await fetch(strict: false);
      expect(got.items, hasLength(2));
      expect(got.partial, isFalse);
    });
  });

  group('item 3: replies that fail', () {
    setUp(() {
      pages([
        _root(1, count: 5)..replies.add(_root(11)),
      ]);
      DownloadExtras.detailListForTest = (root, offset) async =>
          const Error('no');
    });

    test('a sync: fails', () async {
      await expectLater(fetch(strict: true), throwsA(isA<StateError>()));
    });

    test('a download: partial, and the replies shown under it kept', () async {
      final got = await fetch(strict: false);
      expect(got.partial, isTrue);
      final replies = (got.items.single['replies']! as List).cast<Map>();
      expect(replies.map((r) => r['rpid']), [11]);
    });
  });

  group('item 4: an image answered with HTTP 412', () {
    test('a sync: a wall, the images after it not asked for', () async {
      images.status = 412;
      pages([
        for (var i = 1; i <= 20; i++)
          _root(i, face: 'https://i0.hdslb.com/bfs/face/$i.jpg'),
      ]);
      await expectLater(fetch(strict: true), throwsA(isA<SyncWall>()));
      // six at a time: the ones waiting behind the first answers are dropped
      expect(images.asked.length, lessThan(20));
    });

    test('a download: as before, an image that failed is let go', () async {
      images.status = 412;
      pages([_root(1, face: 'https://i0.hdslb.com/bfs/face/1.jpg')]);
      final got = await fetch(strict: false);
      expect(got.items.single['avatarFile'], isNull);
    });

    test('CommentImages: cancelled, nothing more fetched', () async {
      var cancelled = false;
      final saving = CommentImages(dir.path, cancelled: () => cancelled);
      cancelled = true;
      expect(await saving.save('https://i0.hdslb.com/x.png'), isNull);
      expect(images.asked, isEmpty);
    });
  });

  group('copies at download time', () {
    late BiliDownloadEntryInfo p1;
    late BiliDownloadEntryInfo p2;
    late String folder1;
    late String folder2;

    setUp(() {
      folder1 = path.join(dir.path, 'P1');
      folder2 = path.join(dir.path, 'P2');
      Directory(path.join(folder1, CommentImages.dirName))
          .createSync(recursive: true);
      Directory(folder2).createSync();
      p1 = fixtureEntry(listFixtures, fixtureP1)
        ..mergedPath = path.join(folder1, 'P1.mp4');
      p2 = fixtureEntry(listFixtures, fixtureP2)
        ..mergedPath = path.join(folder2, 'P2.mp4');
      DownloadExtras.siblingsOf = (e) => [p1, p2];
    });
    tearDown(() => DownloadExtras.siblingsOf = null);

    void saveP1({bool partial = false, bool image = true}) {
      if (image) {
        File(
          path.join(folder1, CommentImages.dirName, 'a.webp'),
        ).writeAsStringSync('A');
      }
      File(path.join(folder1, 'P1.comments.json')).writeAsStringSync(
        jsonEncode({
          'format': 'librepili-comments-2',
          'fetchedAt': DateTime.now().toIso8601String(),
          'partial': ?(partial ? true : null),
          'comments': [
            {'rpid': 1, 'pb': '', 'avatarFile': 'comments_images/a.webp'},
          ],
        }),
      );
    }

    test('item 3: a partial list is not copied', () async {
      saveP1(partial: true);
      expect(
        await DownloadExtras.copyRecentComments(p2, folder2, 'P2'),
        isNull,
      );
      expect(
        File(path.join(folder2, 'P2.comments.json')).existsSync(),
        isFalse,
      );
    });

    test('item 4: an image not there to copy: asked for instead', () async {
      saveP1(image: false);
      expect(
        await DownloadExtras.copyRecentComments(p2, folder2, 'P2'),
        isNull,
      );
      expect(
        File(path.join(folder2, 'P2.comments.json')).existsSync(),
        isFalse,
      );
    });

    test('a whole one with its images: copied', () async {
      saveP1();
      expect(
        await DownloadExtras.copyRecentComments(p2, folder2, 'P2'),
        isNotNull,
      );
      expect(
        File(
          path.join(folder2, CommentImages.dirName, 'a.webp'),
        ).readAsStringSync(),
        'A',
      );
    });
  });

  test('the partial mark is written, and only then', () {
    final e = fixtureEntry(listFixtures, fixtureP1);
    expect(
      DownloadExtras.commentsJson(e, const []).containsKey('partial'),
      isFalse,
    );
    expect(
      DownloadExtras.commentsJson(e, const [], partial: true)['partial'],
      isTrue,
    );
  });
}
