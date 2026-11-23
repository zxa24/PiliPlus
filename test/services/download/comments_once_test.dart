// LibrePili: a video's comments asked for once (feature-logs/download-sync
// design §4, AC6): a part whose sibling saved them within 24 h gets a copy
// — the file, its own title, and the images it points at — and no request.
import 'dart:convert';
import 'dart:io';

import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';
import 'package:PiliPlus/services/download/download_extras.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

import 'download_test_support.dart';

void main() {
  late Directory dir;
  late BiliDownloadEntryInfo p1;
  late BiliDownloadEntryInfo p2;
  late String folder1;
  late String folder2;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('comments-once-');
    folder1 = path.join(dir.path, 'P1');
    folder2 = path.join(dir.path, 'P2');
    Directory(folder1).createSync();
    Directory(folder2).createSync();
    p1 = fixtureEntry(listFixtures, fixtureP1)
      ..mergedPath = path.join(folder1, 'P1.mp4');
    p2 = fixtureEntry(listFixtures, fixtureP2)
      ..mergedPath = path.join(folder2, 'P2.mp4');
    DownloadExtras.siblingsOf = (e) => [p1, p2];
  });
  tearDown(() async {
    DownloadExtras.siblingsOf = null;
    try {
      await dir.delete(recursive: true);
    } catch (_) {}
  });

  void saveP1({DateTime? at, String format = 'librepili-comments-2'}) {
    Directory(path.join(folder1, 'comments_images')).createSync();
    File(path.join(folder1, 'comments_images', 'a.webp'))
        .writeAsStringSync('A');
    File(path.join(folder1, 'comments_images', 'b.jpg')).writeAsStringSync('B');
    File(path.join(folder1, 'P1.comments.json')).writeAsStringSync(
      jsonEncode({
        'format': format,
        'oid': p1.avid,
        'title': 'P1 title',
        'fetchedAt': (at ?? DateTime.now()).toIso8601String(),
        'count': 1,
        'comments': [
          {
            'rpid': 1,
            'pb': '',
            'avatarFile': 'comments_images/a.webp',
            'replies': [
              {
                'rpid': 2,
                'pb': '',
                'pictures': ['comments_images/b.jpg'],
              },
            ],
          },
        ],
      }),
    );
  }

  test('copied: the file with its own title, and its images', () async {
    saveP1();
    final from = await DownloadExtras.copyRecentComments(p2, folder2, 'P2');
    expect(from, path.join(folder1, 'P1.comments.json'));
    final json = jsonDecode(
      File(path.join(folder2, 'P2.comments.json')).readAsStringSync(),
    ) as Map;
    expect(json['title'], p2.showTitle);
    expect((json['comments'] as List).single['rpid'], 1);
    expect(
      File(path.join(folder2, 'comments_images', 'a.webp')).readAsStringSync(),
      'A',
    );
    expect(
      File(path.join(folder2, 'comments_images', 'b.jpg')).readAsStringSync(),
      'B',
    );
    // no .part left
    expect(
      Directory(path.join(folder2, 'comments_images'))
          .listSync()
          .where((e) => e.path.endsWith('.part')),
      isEmpty,
    );
  });

  test('older than 24 h, format 1, another video, none: asked for', () async {
    saveP1(at: DateTime.now().subtract(const Duration(hours: 25)));
    expect(await DownloadExtras.copyRecentComments(p2, folder2, 'P2'), isNull);
    saveP1(format: 'librepili-comments-1');
    expect(await DownloadExtras.copyRecentComments(p2, folder2, 'P2'), isNull);
    saveP1();
    final stranger = fixtureEntry(listFixtures, fixtureS)
      ..mergedPath = path.join(dir.path, 'S', 'S.mp4');
    expect(
      await DownloadExtras.copyRecentComments(stranger, folder2, 'S'),
      isNull,
    );
    DownloadExtras.siblingsOf = null;
    expect(await DownloadExtras.copyRecentComments(p2, folder2, 'P2'), isNull);
    expect(File(path.join(folder2, 'P2.comments.json')).existsSync(), isFalse);
  });

  test('a file already there is kept', () async {
    saveP1();
    Directory(path.join(folder2, 'comments_images')).createSync();
    File(path.join(folder2, 'comments_images', 'a.webp'))
        .writeAsStringSync('mine');
    await DownloadExtras.copyRecentComments(p2, folder2, 'P2');
    expect(
      File(path.join(folder2, 'comments_images', 'a.webp')).readAsStringSync(),
      'mine',
    );
  });
}
