import 'package:PiliPlus/grpc/bilibili/community/service/dm/v1.pb.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';

/// LibrePili: 「同步弹幕和评论」's merges (feature-logs/download-sync design
/// §5): what was saved is kept, what comes back again is updated, what is
/// new is added. Nothing is ever dropped because it was not returned again
/// (user 2026-11-22 2A / 3A: deleted danmaku and comments stay).
abstract final class DownloadSync {
  /// A risk-control wall (design §6): the HTTP 412 bilibili answers with
  /// (kept as the error's code by GrpcReq), or its API codes for it. Checked
  /// with stand-ins only: a real wall cannot be called up on purpose.
  static bool isWall(int? code) => code == 412 || code == -352 || code == -412;

  /// What a sync waits between two videos (design §1.2).
  static const pauseBetween = Duration(seconds: 1);

  /// And between two requests of one video (as the extras' comments do).
  static const pauseRequests = Duration(milliseconds: 200);

  /// What tells two danmaku apart (design §5.1): the id when there is one,
  /// else its string form (the same as the id when it is a number: a
  /// `.danmaku.xml` keeps the id only as text, review 3 item 9), else what
  /// it says and when. An id or string form that is 0 or empty is none
  /// (review 4 item 4: tools that write dmid 0 for all would make them
  /// one).
  static String danmakuKey(DanmakuElem e) {
    if (e.id != 0) return 'i${e.id}';
    final text = e.idStr.trim();
    if (text.isNotEmpty) {
      switch (int.tryParse(text)) {
        case 0:
          break;
        case final id?:
          return 'i$id';
        case null:
          return 's$text';
      }
    }
    return 'c${e.progress}|${e.mode}|${e.ctime}|${e.midHash}|${e.content}';
  }

  /// [old]'s danmaku and [fresh]'s, each once (a duplicate: [fresh]'s copy),
  /// by time then id. The other fields are [fresh]'s.
  static DmSegMobileReply mergeDanmaku(
    DmSegMobileReply old,
    DmSegMobileReply fresh,
  ) {
    final byKey = <String, DanmakuElem>{
      for (final e in old.elems) danmakuKey(e): e,
    };
    for (final e in fresh.elems) {
      byKey[danmakuKey(e)] = e;
    }
    final elems = byKey.values.toList()
      ..sort((a, b) {
        final t = a.progress.compareTo(b.progress);
        return t != 0 ? t : a.id.compareTo(b.id);
      });
    return fresh.deepCopy()
      ..elems.clear()
      ..elems.addAll(elems);
  }

  /// A saved comment's identity.
  static Object? rpidOf(Map c) => c['rpid'];

  /// Saved comments ([DownloadExtras.replyToJson]'s maps), the ones
  /// [fresh] (just fetched, in their order) first, then those of [olds]
  /// not returned again in the order they had. [olds]: the saved lists,
  /// the newest first (one aid's parts can hold copies of different days).
  ///
  /// A comment in more than one is merged from all of them ([mergeComment],
  /// review 2 item 2): the fields of the newest copy (the fresh one when it
  /// came back), and from every copy the replies (merged the same way, so
  /// a reply only an older copy kept stays) and the saved images (`files`,
  /// `pictures`, `emotes`).
  static List<Map<String, Object?>> mergeComments(
    List<Map<String, Object?>> fresh,
    List<List<Map<String, Object?>>> olds,
  ) {
    var out = _unique(fresh);
    for (final old in olds) {
      out = _union(out, old);
    }
    return out;
  }

  /// [list] with each rpid once (its first).
  static List<Map<String, Object?>> _unique(List<Map<String, Object?>> list) {
    final seen = <Object?>{};
    return [
      for (final c in list)
        if (seen.add(rpidOf(c))) c,
    ];
  }

  /// [newer]'s comments, each merged with [older]'s copy, then [older]'s
  /// others in their order.
  static List<Map<String, Object?>> _union(
    List<Map<String, Object?>> newer,
    List<Map<String, Object?>> older,
  ) {
    final old = <Object?, Map<String, Object?>>{};
    for (final c in older) {
      old.putIfAbsent(rpidOf(c), () => c);
    }
    final out = <Map<String, Object?>>[];
    final seen = <Object?>{};
    for (final c in newer) {
      final id = rpidOf(c);
      seen.add(id);
      out.add(switch (old[id]) {
        final saved? => mergeComment(saved, c),
        null => c,
      });
    }
    for (final c in old.values) {
      if (seen.add(rpidOf(c))) out.add(c);
    }
    return out;
  }

  /// [saved] updated by [fresh] (the same comment, a newer copy): [fresh]'s
  /// fields over [saved]'s — one [fresh] lacks (an image that failed this
  /// time) stays as saved —, the saved images of both (`files`, `emotes`:
  /// both maps; `pictures`: [fresh]'s, then those only [saved] has: the
  /// URLs of both `pb`s point at saved copies, review 2 P14), `replies`
  /// merged by [mergeComments].
  static Map<String, Object?> mergeComment(
    Map<String, Object?> saved,
    Map<String, Object?> fresh,
  ) {
    final merged = {...saved, ...fresh};
    for (final key in const ['files', 'emotes']) {
      final both = {
        ...?(saved[key] as Map?)?.cast<String, Object?>(),
        ...?(fresh[key] as Map?)?.cast<String, Object?>(),
      };
      if (both.isNotEmpty) merged[key] = both;
    }
    if (saved['pictures'] is List || fresh['pictures'] is List) {
      final pictures = <Object?>{
        ...?(fresh['pictures'] as List?),
        ...?(saved['pictures'] as List?),
      };
      merged['pictures'] = pictures.toList();
    }
    final savedReplies = _list(saved['replies']);
    final freshReplies = _list(fresh['replies']);
    if (savedReplies != null || freshReplies != null) {
      merged['replies'] = mergeComments(freshReplies ?? const [], [
        ?savedReplies,
      ]);
    }
    return merged;
  }

  static List<Map<String, Object?>>? _list(Object? v) => v is List
      ? [
          for (final e in v)
            if (e is Map) e.cast<String, Object?>(),
        ]
      : null;

  /// Every saved file (`comments_images/...`) [comments] point at: their
  /// avatars, pictures, emotes and `files`, and their replies' (design §4:
  /// what a copy for another part takes along).
  static Set<String> referencedFiles(Iterable<Map> comments) {
    final out = <String>{};
    void add(Object? v) {
      if (v is String && v.isNotEmpty) out.add(v);
    }

    void walk(Map c) {
      add(c['avatarFile']);
      if (c['pictures'] case final List pics) pics.forEach(add);
      if (c['emotes'] case final Map emotes) emotes.values.forEach(add);
      if (c['files'] case final Map files) files.values.forEach(add);
      if (c['replies'] case final List replies) {
        for (final r in replies) {
          if (r is Map) walk(r);
        }
      }
    }

    comments.forEach(walk);
    return out;
  }
}

/// A sync stopped by a risk-control wall ([DownloadSync.isWall]): the rest
/// of the run is not done.
class SyncWall implements Exception {
  const SyncWall(this.message);

  final String message;

  /// Throws one when [state] is an error of a wall.
  static void check(LoadingState<Object?> state) {
    if (state case Error(:final code, :final errMsg)
        when DownloadSync.isWall(code)) {
      throw SyncWall('$code $errMsg');
    }
  }

  @override
  String toString() => 'risk control: $message';
}

/// What a sync asks bilibili for (design §6); a test puts in its own.
abstract class SyncNetwork {
  /// [entry]'s danmaku now, all of its segments, one at a time:
  /// [beforeRequest] awaited before each (the pause; it throws once the sync
  /// is to stop).
  Future<DmSegMobileReply> danmaku(
    BiliDownloadEntryInfo entry,
    Future<void> Function() beforeRequest,
  );

  /// [entry]'s video's comments now (as many as the settings say), all of
  /// them or a throw (never a part of the list), their images saved into
  /// [folder]; [check] throws once the sync is to stop, [cancelled] says so
  /// to the images still waiting. Null: the video's comments are closed.
  Future<List<Map<String, Object?>>?> comments(
    BiliDownloadEntryInfo entry,
    String folder,
    void Function() check,
    bool Function() cancelled,
  );

  /// The video's own answer (`view`, with its `ugc_season`); null when it
  /// says no.
  Future<Map<String, dynamic>?> view(BiliDownloadEntryInfo entry);
}

/// Where the syncs stand (design §6, D3): the videos still to do, the one
/// being done and its step, those done; read by the list's bars.
class SyncState {
  /// Waiting in a run.
  final queued = <String>{};

  /// Done since the runs began (cleared when none is left).
  final finished = <String>{};

  String? current;

  /// What [current] is at: 弹幕 / 评论 / 合集.
  String? step;

  bool get idle => queued.isEmpty && current == null;

  /// Whether [key] is in a run, not done yet.
  bool pending(String key) => key == current || queued.contains(key);

  /// For a group of [keys]: how many of those in a run are done, of how
  /// many; null when none of them is in one.
  ({int done, int total})? of(Iterable<String> keys) {
    var done = 0, total = 0;
    for (final key in keys) {
      if (finished.contains(key)) {
        done++;
        total++;
      } else if (pending(key)) {
        total++;
      }
    }
    return total == 0 ? null : (done: done, total: total);
  }
}
