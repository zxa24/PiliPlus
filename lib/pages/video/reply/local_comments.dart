import 'dart:convert';

import 'package:PiliPlus/grpc/bilibili/main/community/reply/v1.pb.dart'
    show Content, Member, ReplyInfo;
import 'package:fixnum/fixnum.dart';
import 'package:path/path.dart' as path;

/// A comment saved with a download, and the replies saved with it.
class LocalComment {
  const LocalComment(this.root, this.replies);

  /// As bilibili sent it in the list, with the few replies shown under it.
  final ReplyInfo root;

  /// Those fetched for it when it was saved (up to 每条评论保存回复数).
  final List<ReplyInfo> replies;
}

/// LibrePili: the comments saved with a download (`<base>.comments.json`,
/// format 2: DownloadExtras.replyToJson), as the online list has them —
/// each as bilibili sent it, so the online comment's own widget shows it.
///
/// Every image in them points at its saved copy, by absolute path
/// (ImageUtils.isLocalFile), or at nothing: avatar pendants, fan cards and
/// link icons were not saved, and are dropped rather than fetched.
class LocalComments {
  const LocalComments({
    required this.comments,
    required this.upMid,
    required this.fetchedAt,
    this.firstFetchedAt,
  });

  final List<LocalComment> comments;
  final Int64? upMid;
  final DateTime? fetchedAt;

  /// When the first of them were saved, for a file a sync has merged into
  /// since (feature-logs/download-sync design §3.2); null for one saved
  /// once.
  final DateTime? firstFetchedAt;

  /// Null for a file of format 1, which has the plain words only. A file a
  /// sync merged a format-1 file into (feature-logs/download-sync, review 1
  /// item 1) has some of each: those without `pb` are shown from their
  /// plain words ([_plain]).
  static LocalComments? parse(Map<String, dynamic> json, String dir) {
    final list = (json['comments'] as List?)?.cast<Map>() ?? const [];
    if (list.isEmpty || !list.any((c) => c['pb'] is String)) return null;
    ReplyInfo of(Map c) => c['pb'] is String ? _restore(c, dir) : _plain(c);
    return LocalComments(
      comments: [
        for (final c in list)
          LocalComment(of(c), [
            for (final r in ((c['replies'] as List?) ?? const []).cast<Map>())
              of(r),
          ]),
      ],
      upMid: switch (json['upMid']) {
        final int mid => Int64(mid),
        _ => null,
      },
      fetchedAt: DateTime.tryParse('${json['fetchedAt']}'),
      firstFetchedAt: DateTime.tryParse('${json['firstFetchedAt']}'),
    );
  }

  /// A comment saved without `pb` (format 1), from its plain words; no
  /// images (format 1 saved none).
  static ReplyInfo _plain(Map c) {
    Int64 n(Object? v) => Int64(v is int ? v : 0);
    return ReplyInfo(
      id: n(c['rpid']),
      mid: n(c['mid']),
      ctime: n(c['ctime']),
      like: n(c['like']),
      count: n(c['replyCount']),
      member: Member(mid: n(c['mid']), name: '${c['uname'] ?? ''}'),
      content: Content(message: '${c['content'] ?? ''}'),
    );
  }

  static ReplyInfo _restore(Map saved, String dir) {
    final files = ((saved['files'] as Map?) ?? const {}).cast<String, String>();
    final reply = ReplyInfo.fromBuffer(base64Decode(saved['pb'] as String));
    localize(
      reply,
      (url) => switch (files[url]) {
        final rel? => inside(dir, rel) ?? '',
        _ => '',
      },
    );
    return reply;
  }

  /// [rel] under [dir]; null when it is not (an absolute path, or `..`, in
  /// the file would show any file on the device).
  static String? inside(String dir, String rel) {
    if (path.isAbsolute(rel)) return null;
    final full = path.join(dir, rel);
    return path.isWithin(dir, path.normalize(full)) ? full : null;
  }

  /// Points [reply]'s images, and those of the replies under it, at what
  /// [local] gives for each URL ('' for none).
  static void localize(ReplyInfo reply, String Function(String url) local) {
    // a message not sent is a frozen default: only those there are changed
    if (reply.hasMember()) {
      final member = reply.member;
      if (member.face.isNotEmpty) member.face = local(member.face);
      member.clearGarbPendantImage();
    }
    if (reply.hasMemberV2()) reply.memberV2.clearGarb();
    for (final p in reply.content.pictures) {
      p.imgSrc = local(p.imgSrc);
    }
    for (final e in reply.content.emotes.values) {
      e
        ..url = local(e.url)
        ..clearWebpUrl()
        ..clearGifUrl();
    }
    for (final u in reply.content.urls.values) {
      u.clearPrefixIcon();
    }
    for (final r in reply.replies) {
      localize(r, local);
    }
  }
}
