import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:PiliPlus/services/download/download_sync.dart';
import 'package:flutter/foundation.dart' show compute;

/// LibrePili: a saved comments file (`<base>.comments.json`) handled at the
/// cost of one video, not one per part (feature-logs/download-sync, review
/// 2 item 7): what picks a file reads only its head ([CommentsHead]); a
/// file is parsed, merged and encoded off the UI thread ([compute]), once;
/// the bytes encoded are written to every part ([EncodedComments]).
abstract final class CommentFiles {
  /// How much of a file [head] reads: the fields before `comments`.
  static const headBytes = 8192;

  /// The fields before `comments` of [file], read from its first
  /// [headBytes] only; null when it cannot be read or holds none of them.
  static CommentsHead? head(File file) {
    try {
      final length = file.lengthSync();
      final raf = file.openSync();
      final Uint8List bytes;
      try {
        bytes = raf.readSync(headBytes);
      } finally {
        raf.closeSync();
      }
      var text = utf8.decode(bytes, allowMalformed: true);
      // the top level only: what comes before the list
      final list = RegExp(r'"comments"\s*:').firstMatch(text);
      if (list != null) text = text.substring(0, list.start);
      String? string(String key) =>
          RegExp('"$key"\\s*:\\s*("(?:[^"\\\\]|\\\\.)*")').firstMatch(text)?[1];
      String? value(String key) => switch (string(key)) {
        final s? => jsonDecode(s) as String,
        null => null,
      };
      final format = value('format');
      if (format == null) return null;
      final title = string('title');
      return CommentsHead(
        format: format,
        fetchedAt: DateTime.tryParse(value('fetchedAt') ?? ''),
        firstFetchedAt: DateTime.tryParse(value('firstFetchedAt') ?? ''),
        partial: RegExp(r'"partial"\s*:\s*true').hasMatch(text),
        length: length,
        titleBytes: title == null ? 0 : utf8.encode(title).length,
        rawFetchedAt: value('fetchedAt'),
      );
    } catch (_) {
      return null;
    }
  }

  /// [files] (one video's parts' copies, read by [readForMerge]) merged
  /// into [fresh] the way [DownloadSync.mergeComments] does, as [fields]
  /// (the file's fields but `title`, `count` and `comments`) say, encoded
  /// once: off the UI thread. [files]: the newest first; one read at a
  /// time, merged as it is read. Those that could not be read are
  /// returned, not merged (their parts are left as they are).
  static Future<MergedComments> merge({
    required List<Map<String, Object?>> fresh,
    required List<String> files,
    required Map<String, Object?> fields,
  }) => compute(_merge, (fresh: fresh, files: files, fields: fields));

  static MergedComments _merge(
    ({
      List<Map<String, Object?>> fresh,
      List<String> files,
      Map<String, Object?> fields,
    })
    job,
  ) {
    var merged = DownloadSync.mergeComments(job.fresh, const []);
    final unreadable = <String>[];
    DateTime? first;
    for (final path in job.files) {
      try {
        final read = readForMerge(File(path));
        merged = DownloadSync.mergeComments(merged, [read.comments]);
        final at = read.firstFetchedAt ?? read.fetchedAt;
        if (at != null && (first == null || at.isBefore(first))) first = at;
      } catch (_) {
        unreadable.add(path);
      }
    }
    final fields = {...job.fields};
    // fetched first by a sync: saved over time from now on (review 2
    // item 9), not 「下载时保存」
    fields['firstFetchedAt'] = first?.toIso8601String() ?? fields['fetchedAt'];
    return (
      comments: EncodedComments.encode({
        ...fields,
        'count': merged.length,
        'comments': merged,
      }),
      unreadable: unreadable,
    );
  }

  /// [file] encoded again without its title (a copy for another part):
  /// off the UI thread; null when it is not a format 2 file.
  static Future<EncodedComments?> reencode(String file) =>
      compute(_reencode, file);

  static EncodedComments? _reencode(String file) {
    try {
      final json = jsonDecode(File(file).readAsStringSync());
      if (json is Map<String, dynamic> &&
          json['format'] == 'librepili-comments-2' &&
          json['comments'] is List) {
        return EncodedComments.encode(json);
      }
    } catch (_) {}
    return null;
  }

  /// [json] (a whole comments file) encoded: off the UI thread.
  static Future<EncodedComments> encode(Map<String, Object?> json) =>
      compute(EncodedComments.encode, json);

  /// A comments file as a sync merges it (review 1, item 1): format 2, or
  /// format 1 (the plain words, no `pb`), every comment and reply with its
  /// rpid. Throws when [file] cannot be read whole that way (unreadable,
  /// not JSON, another format, a comment without its rpid): that part's
  /// file is then left as it is, not written over by a merge without it.
  static ({
    List<Map<String, Object?>> comments,
    DateTime? fetchedAt,
    DateTime? firstFetchedAt,
  })
  readForMerge(File file) {
    final json = jsonDecode(file.readAsStringSync());
    if (json is! Map ||
        !const {
          'librepili-comments-1',
          'librepili-comments-2',
        }.contains(json['format']) ||
        json['comments'] is! List) {
      throw FormatException('not a comments file: ${file.path}');
    }
    bool identified(Object? list) =>
        list is List &&
        list.every(
          (c) =>
              c is Map &&
              c['rpid'] is int &&
              (c['replies'] == null || identified(c['replies'])),
        );
    if (!identified(json['comments'])) {
      throw FormatException('a comment without its rpid: ${file.path}');
    }
    return (
      comments: [
        for (final c in json['comments'] as List)
          (c as Map).cast<String, Object?>(),
      ],
      fetchedAt: DateTime.tryParse('${json['fetchedAt']}'),
      firstFetchedAt: DateTime.tryParse('${json['firstFetchedAt']}'),
    );
  }
}

/// The fields before `comments` of a saved file ([CommentFiles.head]).
class CommentsHead {
  const CommentsHead({
    required this.format,
    required this.fetchedAt,
    required this.firstFetchedAt,
    required this.partial,
    required this.length,
    required this.titleBytes,
    required this.rawFetchedAt,
  });

  final String format;
  final DateTime? fetchedAt;
  final DateTime? firstFetchedAt;
  final bool partial;

  /// The file's size, and its title's (as written, quotes included).
  final int length;
  final int titleBytes;
  final String? rawFetchedAt;

  /// The same for copies of one file in several parts: they differ only in
  /// their titles (a copy takes its part's). Null without `fetchedAt`
  /// (such a file is read on its own).
  String? get sameAs => switch (rawFetchedAt) {
    final at? => '$at|${length - titleBytes}',
    null => null,
  };
}

typedef MergedComments = ({EncodedComments comments, List<String> unreadable});

/// A comments file encoded once, without its title, and the image files it
/// points at: each part's copy is [write]n from the same bytes, its own
/// title in front.
class EncodedComments {
  EncodedComments._(this.body, this.files, this.count);

  /// [json]'s fields but `title`, as `JsonEncoder.withIndent(' ')` writes
  /// them: `{` first.
  final Uint8List body;

  /// What its comments point at ([DownloadSync.referencedFiles]).
  final Set<String> files;

  /// How many comments.
  final int count;

  static EncodedComments encode(Map<String, Object?> json) {
    final comments = (json['comments'] as List).whereType<Map>();
    final text = const JsonEncoder.withIndent(' ').convert({
      for (final MapEntry(:key, :value) in json.entries)
        if (key != 'title') key: value,
    });
    return EncodedComments._(
      utf8.encode(text),
      DownloadSync.referencedFiles(comments),
      comments.length,
    );
  }

  /// The file with [title]: `{"title": …,` then [body] after its `{`.
  List<Uint8List> chunks(String title) => [
    utf8.encode('{\n "title": ${jsonEncode(title)},'),
    Uint8List.sublistView(body, 1),
  ];
}
