import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:PiliPlus/services/download/download_sync.dart';
import 'package:crypto/crypto.dart' show Digest, md5;
import 'package:flutter/foundation.dart' show compute;

/// LibrePili: a saved comments file (`<base>.comments.json`) handled at the
/// cost of one video, not one per part (feature-logs/download-sync, review
/// 2 item 7): what orders and picks files reads only their heads
/// ([CommentsHead]); files are read, hashed, merged and encoded off the UI
/// thread ([compute]), once, a copy of a content read before passed over
/// only when its hash says so ([contentHash], review 3 item 2); the bytes
/// encoded are written to every part ([EncodedComments]).
abstract final class CommentFiles {
  /// How much of a file [head] reads: the fields before `comments`.
  static const headBytes = 8192;

  /// The fields before `comments` of [file], read from its first
  /// [headBytes] only; null when it cannot be read or holds none of them.
  static CommentsHead? head(File file) {
    try {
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
      return CommentsHead(
        format: format,
        fetchedAt: DateTime.tryParse(value('fetchedAt') ?? ''),
        firstFetchedAt: DateTime.tryParse(value('firstFetchedAt') ?? ''),
        partial: RegExp(r'"partial"\s*:\s*true').hasMatch(text),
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
  ///
  /// A copy is passed over only when its content is that of a file read
  /// before ([contentHash]: the same bytes but for its title; review 3
  /// item 2): copies that only look alike (the same time and size) are
  /// each read and merged.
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
    // a content read before, and whether it read
    final seen = <Digest, bool>{};
    var parsed = 0;
    DateTime? first;
    for (final path in job.files) {
      Uint8List bytes;
      try {
        bytes = File(path).readAsBytesSync();
      } catch (_) {
        unreadable.add(path);
        continue;
      }
      final hash = contentHash(bytes);
      if (seen[hash] case final read?) {
        if (!read) unreadable.add(path);
        continue;
      }
      try {
        parsed++;
        final read = readForMergeBytes(bytes, path);
        merged = DownloadSync.mergeComments(merged, [read.comments]);
        final at = read.firstFetchedAt ?? read.fetchedAt;
        if (at != null && (first == null || at.isBefore(first))) first = at;
        seen[hash] = true;
      } catch (_) {
        seen[hash] = false;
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
      parsed: parsed,
    );
  }

  /// The top-level `"title": "…"` of a comments file, in bytes (as Latin-1:
  /// one character a byte; a UTF-8 sequence never holds `"` or `\`).
  static final _titleBytes = RegExp(r'"title"\s*:\s*"(?:[^"\\]|\\.)*"');

  /// A comments file's content but its title (each part's copy has its
  /// own): two files with the same hash hold the same comments, whichever
  /// layout and title (review 3 item 2). Computed off the UI thread (in
  /// [merge]; [inspect]).
  static Digest contentHash(Uint8List bytes) {
    final head = latin1.decode(
      Uint8List.sublistView(bytes, 0, math.min(bytes.length, headBytes)),
    );
    final list = RegExp(r'"comments"\s*:').firstMatch(head);
    final title = _titleBytes.firstMatch(
      list == null ? head : head.substring(0, list.start),
    );
    final sink = _DigestSink();
    final input = md5.startChunkedConversion(sink);
    if (title == null) {
      input.add(bytes);
    } else {
      input
        ..add(Uint8List.sublistView(bytes, 0, title.start))
        ..add(Uint8List.sublistView(bytes, title.end));
    }
    input.close();
    return sink.value!;
  }

  /// [file]'s [contentHash], and whether it reads whole as a sync merges it
  /// ([readForMergeBytes]): off the UI thread. Not there or not to be
  /// opened: no hash, not readable.
  static Future<({Digest? hash, bool readable})> inspect(String file) =>
      compute((String f) {
        final Uint8List bytes;
        try {
          bytes = File(f).readAsBytesSync();
        } catch (_) {
          return (hash: null, readable: false);
        }
        var readable = true;
        try {
          readForMergeBytes(bytes, f);
        } catch (_) {
          readable = false;
        }
        return (hash: contentHash(bytes), readable: readable);
      }, file);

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
  readForMerge(File file) =>
      readForMergeBytes(file.readAsBytesSync(), file.path);

  /// [readForMerge] of a file's [bytes] ([name] for the errors).
  static ({
    List<Map<String, Object?>> comments,
    DateTime? fetchedAt,
    DateTime? firstFetchedAt,
  })
  readForMergeBytes(Uint8List bytes, String name) {
    final json = jsonDecode(utf8.decode(bytes));
    if (json is! Map ||
        !const {
          'librepili-comments-1',
          'librepili-comments-2',
        }.contains(json['format']) ||
        json['comments'] is! List) {
      throw FormatException('not a comments file: $name');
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
      throw FormatException('a comment without its rpid: $name');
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
  });

  final String format;
  final DateTime? fetchedAt;
  final DateTime? firstFetchedAt;
  final bool partial;
}

/// [CommentFiles.merge]'s result: the file, those that could not be read,
/// and how many were read whole (copies of one content are read once).
typedef MergedComments = ({
  EncodedComments comments,
  List<String> unreadable,
  int parsed,
});

class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}

/// A comments file encoded once, without its title, and the image files it
/// points at: each part's copy is [write]n from the same bytes, its own
/// title in front.
class EncodedComments {
  EncodedComments._(this.body, this.files, this.count) : hash = _hash(body);

  /// [json]'s fields but `title`, as `JsonEncoder.withIndent(' ')` writes
  /// them: `{` first.
  final Uint8List body;

  /// What its comments point at ([DownloadSync.referencedFiles]).
  final Set<String> files;

  /// How many comments.
  final int count;

  /// [CommentFiles.contentHash] of every file [chunks] makes, whatever its
  /// title: `{`, a newline and a space, then the `,` after the title.
  final Digest hash;

  static Digest _hash(Uint8List body) {
    final sink = _DigestSink();
    md5.startChunkedConversion(sink)
      ..add(utf8.encode('{\n ,'))
      ..add(Uint8List.sublistView(body, 1))
      ..close();
    return sink.value!;
  }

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
