// LibrePili: 「同步弹幕和评论」's merges (feature-logs/download-sync design
// §5, AC7 / AC8): the saved danmaku and comments are kept, what comes back
// again is updated, what is new is added, each once.
import 'dart:convert';
import 'dart:io';

import 'package:PiliPlus/grpc/bilibili/community/service/dm/v1.pb.dart';
import 'package:PiliPlus/grpc/bilibili/main/community/reply/v1.pb.dart';
import 'package:PiliPlus/pages/video/reply/local_comments.dart';
import 'package:PiliPlus/services/download/download_sync.dart';
import 'package:PiliPlus/utils/atomic_text_file.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

DanmakuElem _dm(int id, int ms, String text, {String idStr = ''}) =>
    DanmakuElem(
      id: Int64(id),
      idStr: idStr,
      progress: ms,
      content: text,
      ctime: Int64(1700000000),
      midHash: 'h',
    );

Map<String, Object?> _c(
  int rpid, {
  int like = 0,
  List<Map<String, Object?>>? replies,
  Map<String, String>? files,
  String? avatarFile,
}) => {
  'rpid': rpid,
  'like': like,
  'content': 'c$rpid',
  'replies': ?replies,
  'files': ?files,
  'avatarFile': ?avatarFile,
  'pb': base64Encode(
    ReplyInfo(id: Int64(rpid), like: Int64(like)).writeToBuffer(),
  ),
};

void main() {
  group('danmaku (AC7)', () {
    test('old kept, new added, a duplicate once, by time', () {
      final old = DmSegMobileReply(
        elems: [_dm(2, 2000, 'b'), _dm(1, 1000, 'a')],
      );
      final fresh = DmSegMobileReply(
        elems: [_dm(3, 500, 'c'), _dm(2, 2000, 'b')],
        state: 1,
      );
      final merged = DownloadSync.mergeDanmaku(old, fresh);
      expect(merged.elems.map((e) => e.content), ['c', 'a', 'b']);
      expect(merged.state, 1);
      // the inputs are left as they were
      expect(old.elems, hasLength(2));
      expect(fresh.elems, hasLength(2));
    });

    test('without an id: the string id, else what and when', () {
      final old = DmSegMobileReply(
        elems: [
          _dm(0, 100, 'x', idStr: '77'),
          _dm(0, 200, 'same'),
        ],
      );
      final fresh = DmSegMobileReply(
        elems: [
          _dm(0, 100, 'x', idStr: '77'),
          _dm(0, 200, 'same'),
          _dm(0, 200, 'other'),
        ],
      );
      expect(
        DownloadSync.mergeDanmaku(old, fresh).elems.map((e) => e.content),
        ['x', 'same', 'other'],
      );
    });

    test('a reply that drops one keeps it (2A)', () {
      final old = DmSegMobileReply(elems: [_dm(9, 900, 'deleted online')]);
      final merged = DownloadSync.mergeDanmaku(old, DmSegMobileReply());
      expect(merged.elems.single.content, 'deleted online');
    });
  });

  group('comments (AC8)', () {
    test('returned again: updated; new: added; old: kept after', () {
      final saved = [_c(1, like: 1), _c(2, like: 2), _c(3, like: 3)];
      final fresh = [_c(4, like: 40), _c(2, like: 20)];
      final merged = DownloadSync.mergeComments(fresh, [saved]);
      expect(merged.map((c) => c['rpid']), [4, 2, 1, 3]);
      expect(merged[1]['like'], 20);
      expect(
        ReplyInfo.fromBuffer(base64Decode(merged[1]['pb']! as String)).like,
        Int64(20),
      );
      expect(merged[2]['like'], 1);
    });

    test('replies merged the same way, files kept from both', () {
      final saved = [
        _c(
          1,
          files: {'u1': 'comments_images/a.jpg'},
          avatarFile: 'comments_images/face.webp',
          replies: [_c(11, like: 1), _c(12)],
        ),
      ];
      final fresh = [
        _c(
          1,
          like: 5,
          files: {'u2': 'comments_images/b.jpg'},
          replies: [_c(13), _c(11, like: 9)],
        ),
      ];
      final c = DownloadSync.mergeComments(fresh, [saved]).single;
      expect(c['like'], 5);
      expect(c['files'], {
        'u1': 'comments_images/a.jpg',
        'u2': 'comments_images/b.jpg',
      });
      // its avatar failed this time: the saved copy stays
      expect(c['avatarFile'], 'comments_images/face.webp');
      final replies = (c['replies']! as List).cast<Map>();
      expect(replies.map((r) => r['rpid']), [13, 11, 12]);
      expect(replies[1]['like'], 9);
    });

    test('several saved lists: the first (newest) copy of each', () {
      final newer = [_c(1, like: 10)];
      final older = [_c(1, like: 1), _c(2)];
      final merged = DownloadSync.mergeComments(const [], [newer, older]);
      expect(merged.map((c) => c['rpid']), [1, 2]);
      expect(merged.first['like'], 10);
    });

    test('a fresh list with a comment twice: once', () {
      expect(
        DownloadSync.mergeComments([_c(1), _c(1)], const []),
        hasLength(1),
      );
    });

    test('the offline panel reads a merged file', () {
      final merged = DownloadSync.mergeComments(
        [
          _c(2, replies: [_c(21)]),
        ],
        [
          [_c(1)],
        ],
      );
      final local = LocalComments.parse({
        'format': 'librepili-comments-2',
        'comments': merged,
      }, '/x');
      expect(local!.comments.map((c) => c.root.id.toInt()), [2, 1]);
      expect(local.comments.first.replies.single.id.toInt(), 21);
    });

    test('referenced files: avatars, pictures, emotes, files, replies', () {
      final files = DownloadSync.referencedFiles([
        {
          'avatarFile': 'comments_images/a',
          'pictures': ['comments_images/p'],
          'emotes': {'[x]': 'comments_images/e'},
          'files': {'u': 'comments_images/f'},
          'replies': [
            {'avatarFile': 'comments_images/r'},
          ],
        },
      ]);
      expect(files, {
        'comments_images/a',
        'comments_images/p',
        'comments_images/e',
        'comments_images/f',
        'comments_images/r',
      });
    });
  });

  group('writeBytesAtomic', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('atomic-'));
    tearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });

    test('writes and replaces, no .part left', () async {
      final f = File(path.join(dir.path, 'danmaku.pb'));
      await writeBytesAtomic(f, [1, 2]);
      await writeBytesAtomic(f, [3]);
      expect(f.readAsBytesSync(), [3]);
      expect(dir.listSync(), hasLength(1));
    });

    test('a failed write leaves the old file', () async {
      final f = File(path.join(dir.path, 'danmaku.pb'))..writeAsBytesSync([7]);
      // the .part cannot be made: a folder is in its place
      Directory('${f.path}.part').createSync();
      await expectLater(writeBytesAtomic(f, [1]), throwsA(anything));
      expect(f.readAsBytesSync(), [7]);
    });
  });
}
