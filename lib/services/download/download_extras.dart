import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:PiliPlus/grpc/bilibili/community/service/dm/v1.pb.dart';
import 'package:PiliPlus/grpc/bilibili/main/community/reply/v1.pb.dart';
import 'package:PiliPlus/grpc/dm.dart';
import 'package:PiliPlus/grpc/reply.dart';
import 'package:PiliPlus/http/api.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/video.dart';
import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';
import 'package:PiliPlus/models_new/video/video_play_info/subtitle.dart';
import 'package:PiliPlus/pages/video/reply/local_comments.dart';
import 'package:PiliPlus/services/asr/asr_service.dart';
import 'package:PiliPlus/services/asr/transcript_files.dart';
import 'package:PiliPlus/services/download/comment_files.dart';
import 'package:PiliPlus/services/download/download_progress.dart';
import 'package:PiliPlus/services/download/download_sync.dart';
import 'package:PiliPlus/services/download/preview_sheet.dart';
import 'package:PiliPlus/services/subtitle_cache/subtitle_cache.dart';
import 'package:PiliPlus/utils/extension/string_ext.dart';
import 'package:PiliPlus/utils/atomic_text_file.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/wbi_sign.dart';
import 'package:collection/collection.dart' show IterableExtension;
import 'package:crypto/crypto.dart' show md5;
import 'package:dio/dio.dart' show DioException, Options, ResponseType;
import 'package:fixnum/fixnum.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;

/// LibrePili: extra files written next to a downloaded video. Folder
/// convention, `base` being the video file name without extension:
/// `base.mp4`, `base.danmaku.xml`, `base.danmaku.ass`, `base.LANG.srt`,
/// `base.asr.srt` and `base.asr.json` (the on-device transcript, see
/// TranscriptFiles), `base.comments.json`, `base.intro.json` (the intro
/// page's data, see [introSuffix]), `cover.jpg`, `base.preview.N.jpg` and
/// `base.preview.json` (see PreviewSheet). Every part is best-effort:
/// a failure never affects the video itself.
abstract final class DownloadExtras {
  static const xmlSuffix = '.danmaku.xml';
  static const assSuffix = '.danmaku.ass';
  static const commentsSuffix = '.comments.json';

  /// What the intro page shows of a video, as it was when downloaded
  /// (format `librepili-intro-1`): bilibili's own answers kept as they came
  /// — `view` (the video: title, description, numbers, staff), `tags`,
  /// `card` (the uploader: name, followers, videos) — and `faces`, the
  /// avatars as base64 by their URL, so the offline page shows them without
  /// a request and the folder stays one file per kind.
  static const introSuffix = '.intro.json';
  static const coverName = 'cover.jpg';

  /// The download record, so a folder opened later (local player / drag and
  /// drop) restores title, ids and quality.
  static const infoName = 'librepili.json';

  /// The extras switched on, as [DownloadProgress.planExtras] counts them.
  static Map<String, int> plan() => DownloadProgress.extrasPlan(
    intro: true,
    cover: Pref.dlSaveCover,
    danmaku: Pref.dlSaveDanmakuXml || Pref.dlSaveDanmakuAss,
    subtitles: Pref.dlSaveSubtitle,
    comments: Pref.dlSaveComments ? Pref.dlCommentCount : 0,
    // the frames, as many as there can be: the real count replaces it
    preview: Pref.dlSavePreview ? PreviewSheet.maxFrames : 0,
  );

  /// Writes the enabled extras; returns what was written (for self tests).
  /// [cancelled] is polled between steps and requests: once it returns true
  /// (the entry was deleted) nothing more is fetched or written. [progress]
  /// is told how far each step is. [transcriptKey]: the part's transcript
  /// in the subtitle cache (its platform's `transcriptKey`), written beside
  /// the video with the subtitles.
  static Future<Map<String, Object?>> export({
    required BiliDownloadEntryInfo entry,
    required String folder,
    required String base,
    bool Function()? cancelled,
    DownloadProgress? progress,
    required SubtitleCacheKey transcriptKey,
  }) async {
    final written = <String, Object?>{};
    void check() {
      if (cancelled?.call() ?? false) throw const _Cancelled();
    }

    await writeInfo(entry, folder);
    Future<void> step(String name, Future<Object?> Function() body) async {
      if (cancelled?.call() ?? false) return;
      progress?.extrasStart(name);
      try {
        written[name] = await body();
      } catch (e) {
        written[name] = 'error: $e';
        if (kDebugMode) debugPrint('download extras $name: $e');
      } finally {
        progress?.extrasDone(name);
      }
    }

    // always: it is small, and without it the offline page has no intro
    final season = entry.ugcSeason;
    await step(
      DownloadProgress.stepIntro,
      () => _intro(entry, folder, base, check),
    );
    // the 合集 as the video's own answer has it (the entry's record is saved
    // when the extras are done): the shareable copy too
    if (entry.ugcSeason != season) await writeInfo(entry, folder);

    if (Pref.dlSaveCover) {
      await step(DownloadProgress.stepCover, () async {
        final src = File(path.join(entry.entryDirPath, PathUtils.coverName));
        if (!src.existsSync()) return null;
        await src.copy(path.join(folder, coverName));
        return coverName;
      });
    }

    if (Pref.dlSaveDanmakuXml || Pref.dlSaveDanmakuAss) {
      await step(DownloadProgress.stepDanmaku, () async {
        final pb = File(path.join(entry.entryDirPath, PathUtils.danmakuName));
        if (!pb.existsSync()) return null;
        final elems = DmSegMobileReply.fromBuffer(await pb.readAsBytes()).elems
          ..sort((a, b) => a.progress.compareTo(b.progress));
        final out = <String>[];
        if (Pref.dlSaveDanmakuXml) {
          await writeTextAtomic(
            File(path.join(folder, '$base$xmlSuffix')),
            danmakuToXml(elems, cid: entry.cid),
          );
          out.add(xmlSuffix);
        }
        if (Pref.dlSaveDanmakuAss) {
          await writeTextAtomic(
            File(path.join(folder, '$base$assSuffix')),
            danmakuToAss(elems, title: entry.showTitle),
          );
          out.add(assSuffix);
        }
        return '${elems.length} items -> ${out.join(', ')}';
      });
    }

    if (Pref.dlSaveSubtitle) {
      await step(
        DownloadProgress.stepSubtitles,
        () => _subtitles(entry, folder, base, check, progress, transcriptKey),
      );
    }

    if (Pref.dlSaveComments) {
      await step(
        DownloadProgress.stepComments,
        () => _comments(entry, folder, base, check, cancelled, progress),
      );
    }

    // last: local work, the requests above are not kept waiting for it
    if (Pref.dlSavePreview) {
      await step(DownloadProgress.stepPreview, () async {
        final video = videoIn(folder, base);
        if (video == null) return null;
        return PreviewSheet.write(
          video: video,
          folder: folder,
          base: base,
          cancelled: cancelled,
          progress: (done, total) =>
              progress?.extras(DownloadProgress.stepPreview, done, total),
        );
      });
    }
    return written;
  }

  /// Writes [infoName] (the record's shareable copy) into [folder]. The
  /// absolute paths of this device (they hold the account / user name) are
  /// left out: the reader ([LocalPlayer]) resolves the video file locally
  /// anyway. A 合集 only inferred is not in it ([toJson] leaves it out).
  ///
  /// A failure is let go, but marked on [entry]
  /// ([BiliDownloadEntryInfo.infoUnwritten]: the next sync writes it
  /// again); [strict] (a sync's) throws it as well, so it is counted
  /// (review 2 item 4).
  static Future<void> writeInfo(
    BiliDownloadEntryInfo entry,
    String folder, {
    bool strict = false,
  }) async {
    try {
      final info = entry.toJson()
        ..remove('merged_path')
        ..remove('merged_parts')
        ..remove('extras_pending')
        ..remove('transcript_pending');
      await writeTextAtomic(
        File(path.join(folder, infoName)),
        const JsonEncoder.withIndent(' ').convert(info),
      );
      entry.infoUnwritten = false;
    } catch (_) {
      entry.infoUnwritten = true;
      if (strict) rethrow;
    }
  }

  /// The 合集 [view] (the video's answer) puts [entry] in, set on it
  /// (feature-logs/download-sync design §3.1) and returned; null when the
  /// answer has none for it. One it is in no more is left as recorded: an
  /// answer without the 合集 says nothing for sure.
  static UgcSeasonRecord? takeSeason(BiliDownloadEntryInfo entry, Map view) {
    if (entry.ep != null) return null;
    final season = UgcSeasonRecord.fromSeasonJson(
      view['ugc_season'],
      entry.avid,
    );
    if (season != null) entry.setSeason(season);
    return season;
  }

  /// The video file of [base] in [folder]: the extensions a merge or a
  /// copy of the streams as they are leaves (DownloadPlatform's sniffing).
  static String? videoIn(String folder, String base) {
    for (final ext in const ['.mp4', '.flv', '.ts', '.mkv', '.m4v']) {
      final file = path.join(folder, '$base$ext');
      if (File(file).existsSync()) return file;
    }
    return null;
  }

  // ------------------------------------------------------------ subtitles

  static Future<List<String>> _subtitles(
    BiliDownloadEntryInfo entry,
    String folder,
    String base,
    void Function() check,
    DownloadProgress? progress,
    SubtitleCacheKey transcriptKey,
  ) async {
    final res = await VideoHttp.playInfo(
      bvid: entry.bvid,
      cid: entry.cid,
      seasonId: entry.seasonId,
      epId: entry.ep?.episodeId,
    );
    var subtitles = <({String lan, String url})>[
      for (final s in res.dataOrNull?.subtitle?.subtitles ?? const <Subtitle>[])
        if (s.subtitleUrl case final url? when url.isNotEmpty)
          (lan: s.lan, url: url),
    ];
    if (subtitles.isEmpty) {
      // anonymous playInfo omits subtitles; the player falls back to DmView
      final view = await DmGrpc.dmView(entry.avid, entry.cid);
      if (view case Success(:final response) when response.hasSubtitle()) {
        subtitles = [
          for (final s in response.subtitle.subtitles)
            if (s.subtitleUrl.isNotEmpty)
              (
                lan: s.lan,
                url: s.subtitleUrl.replaceFirst(RegExp('^https?:'), ''),
              ),
        ];
      }
    }
    final written = <String>[];
    // the list, then one request per language
    for (final (i, s) in subtitles.indexed) {
      check();
      progress?.extras(
        DownloadProgress.stepSubtitles,
        1 + i,
        1 + subtitles.length,
      );
      final srt = await VideoHttp.getSubtitles(s.url, format: .srt);
      if (srt == null) continue;
      final name = '$base.${_safe(s.lan)}.srt';
      await writeTextAtomic(File(path.join(folder, name)), srt);
      written.add(name);
    }
    // what the device transcribed of this part before it was downloaded;
    // what it transcribes later is written as the cache keeps it
    // (DownloadService._keepTranscript)
    try {
      final video = entry.mergedPath ?? path.join(folder, '$base.mp4');
      final kept = await SubtitleCache.instance.open(
        transcriptKey,
        AsrService.recogniserId,
      );
      if (await TranscriptFiles.write(kept, video)) {
        written.add('$base${TranscriptFiles.srtSuffix}');
      }
    } catch (e) {
      if (kDebugMode) debugPrint('download extras transcript: $e');
    }
    return written;
  }

  // ---------------------------------------------------------------- intro

  /// Writes `base.intro.json`. Bangumi episodes have a page of their own
  /// (not this one): none for them yet.
  static Future<String?> _intro(
    BiliDownloadEntryInfo entry,
    String folder,
    String base,
    void Function() check,
  ) async {
    if (entry.ep != null) return null;
    final view = await _data(
      Api.videoIntro,
      await WbiSign.makSign({'bvid': entry.bvid}),
    );
    if (view is! Map<String, dynamic>) throw StateError('view: $view');
    takeSeason(entry, view);
    // the whole season's episodes: large, and not shown offline
    view.remove('ugc_season');
    check();
    final tags = await _data(Api.videoTags, {
      'bvid': entry.bvid,
      'cid': entry.cid,
    });
    final mid = (view['owner'] as Map?)?['mid'];
    final staff = (view['staff'] as List?)?.cast<Map>() ?? const [];
    Object? card;
    if (mid != null && staff.isEmpty) {
      check();
      card = await _data(Api.memberCardInfo, {'mid': mid, 'photo': false});
    }
    final faces = <String, String>{};
    for (final url in {
      if (card case {'card': {'face': final String face}})
        face
      // the card refused: the uploader's face from the video's own answer
      else if (view['owner']
          case {
            'face': final String face,
          }
          when staff.isEmpty)
        face,
      for (final s in staff)
        if (s['face'] case final String face) face,
    }) {
      check();
      try {
        // a thumbnail: the original can be a few hundred KB, shown at 35 px
        final res = await Request.dio.get<List<int>>(
          '${url.http2https}@120w_120h_1c.webp',
          options: Options(responseType: ResponseType.bytes),
        );
        if (res.data case final bytes?) faces[url] = base64Encode(bytes);
      } catch (e) {
        if (kDebugMode) debugPrint('download extras face $url: $e');
      }
    }
    check();
    await writeTextAtomic(
      File(path.join(folder, '$base$introSuffix')),
      jsonEncode({
        'format': 'librepili-intro-1',
        'fetchedAt': DateTime.now().toIso8601String(),
        'view': view,
        'tags': ?tags,
        'card': ?card,
        'faces': faces,
      }),
    );
    return '${faces.length} faces';
  }

  /// The `data` of a bilibili API answer; null when it says no.
  static Future<Object?> _data(String url, Map<String, dynamic> query) async {
    final res = await Request().get(url, queryParameters: query);
    if (res.data case {'code': 0, 'data': final data}) return data;
    return null;
  }

  // ------------------------------------------------------------- comments

  static Future<String> _comments(
    BiliDownloadEntryInfo entry,
    String folder,
    String base,
    void Function() check,
    bool Function()? cancelled,
    DownloadProgress? progress,
  ) async {
    // the parts of one video share its comments: another part's, saved
    // lately, are copied instead of asked for again (design §4)
    if (await copyRecentComments(entry, folder, base, check: check)
        case final from?) {
      return 'copied from $from';
    }
    final ({List<Map<String, Object?>> items, int images, bool partial}) got;
    try {
      got = await fetchComments(
        entry,
        folder,
        check: check,
        cancelled: cancelled,
        progress: progress,
      );
    } on CommentsClosed {
      // nothing to save, and nothing failed
      return 'comments closed';
    }
    final (:items, :images, :partial) = got;
    check();
    // encoded off the UI thread (review 2 item 7)
    final encoded = await CommentFiles.encode(
      commentsJson(entry, items, partial: partial),
    );
    check();
    await writeChunksAtomic(
      File(path.join(folder, '$base$commentsSuffix')),
      encoded.chunks(entry.showTitle),
    );
    return '${items.length} comments, $images images${partial ? ', partial' : ''}';
  }

  /// A comments file of [entry]'s video holding [items] (format 2: 1 with
  /// `pb`, `files`, `avatarFile` and `upMid`; readers of 1 read it as
  /// before). [firstFetchedAt]: when the oldest of them was first saved (a
  /// sync's, design §3.2); [partial]: a request failed on the way, so they
  /// are not all there were — not copied for another part (review 1, item
  /// 3). Readers that do not know these pass over them.
  static Map<String, Object?> commentsJson(
    BiliDownloadEntryInfo entry,
    List<Map<String, Object?>> items, {
    String? firstFetchedAt,
    bool partial = false,
  }) => {
    'format': 'librepili-comments-2',
    'oid': entry.avid,
    'bvid': entry.bvid,
    'upMid': ?entry.ownerId,
    'title': entry.showTitle,
    'sort': 'hot',
    'fetchedAt': DateTime.now().toIso8601String(),
    'firstFetchedAt': ?firstFetchedAt,
    if (partial) 'partial': true,
    'count': items.length,
    'comments': items,
  };

  /// bilibili's answers for a video whose comments are closed: the set the
  /// reply panel treats so (pages/common/reply_controller.dart,
  /// pages/dynamics_detail/view.dart). On the first page, [fetchComments]
  /// throws [CommentsClosed] for them (download-sync review 4 item 7).
  static const commentsClosedCodes = {12061, 12002};

  /// Tests only: in place of [ReplyGrpc.mainList] / [ReplyGrpc.detailList].
  @visibleForTesting
  static Future<LoadingState<MainListReply>> Function(Int64? cursorNext)?
  mainListForTest;
  @visibleForTesting
  static Future<LoadingState<DetailListReply>> Function(
    int root,
    String? offset,
  )?
  detailListForTest;

  /// [entry]'s video's hot comments, as many as 下载评论数 says, each with
  /// up to 每条评论保存回复数 replies, their images saved into [folder]
  /// ([CommentImages]).
  ///
  /// [strict] (a sync's, review 1 items 3 and 4): any request that fails
  /// throws — [SyncWall] for a risk-control answer ([DownloadSync.isWall]),
  /// an image's HTTP 412 included — so a sync never takes a part of the
  /// list for all of it. Otherwise (a download's) what came before a failed
  /// request is kept and the result says [partial].
  static Future<({List<Map<String, Object?>> items, int images, bool partial})>
  fetchComments(
    BiliDownloadEntryInfo entry,
    String folder, {
    required void Function() check,
    bool Function()? cancelled,
    DownloadProgress? progress,
    bool strict = false,
  }) async {
    final maxRoots = Pref.dlCommentCount;
    final maxReplies = Pref.dlReplyCount;
    // bangumi episodes are commented on by aid as well
    final oid = entry.avid;
    final roots = <ReplyInfo>[];
    var partial = false;
    Int64? cursorNext;
    var pages = 0;
    final pagesPlanned = (maxRoots / DownloadProgress.commentsPerPage).ceil();
    while (roots.length < maxRoots) {
      check();
      progress?.extras(
        DownloadProgress.stepCommentList,
        pages,
        math.max(pagesPlanned, pages + 1),
      );
      final res =
          await (mainListForTest?.call(cursorNext) ??
              ReplyGrpc.mainList(
                oid: oid,
                mode: Mode.MAIN_LIST_HOT,
                offset: null,
                cursorNext: cursorNext,
              ));
      if (res is! Success<MainListReply>) {
        // closed by the uploader: none, not a failure (review 4 item 7)
        if (pages == 0 &&
            res is Error &&
            commentsClosedCodes.contains(res.code)) {
          throw const CommentsClosed();
        }
        if (strict) {
          SyncWall.check(res);
          throw StateError('comment page ${pages + 1}: $res');
        }
        if (roots.isEmpty) throw StateError('$res');
        partial = true;
        break;
      }
      final page = res.response;
      pages++;
      roots.addAll(page.replies);
      if (page.cursor.isEnd || page.replies.isEmpty) break;
      cursorNext = page.cursor.next;
      await Future.delayed(const Duration(milliseconds: 200));
    }
    if (roots.length > maxRoots) roots.removeRange(maxRoots, roots.length);
    progress?.extrasDone(DownloadProgress.stepCommentList);

    final images = CommentImages(
      folder,
      cancelled: cancelled,
      stopAtWall: strict,
    );
    // before every request from here on (replies included): an image's wall
    // stops the fetch at once (review 2 item 5)
    void guard() {
      check();
      if (images.walled) throw const SyncWall('HTTP 412 (comment image)');
    }

    final List<Map<String, Object?>> items;
    try {
      final pending = <Future<Map<String, Object?>>>[];
      for (final (i, root) in roots.indexed) {
        guard();
        progress?.extras(DownloadProgress.stepComments, i, roots.length);
        var replies = root.replies.toList();
        final wanted = math.min(maxReplies, root.count.toInt());
        if (replies.length < wanted) {
          final fetched = await _replies(
            oid,
            root.id.toInt(),
            wanted,
            guard,
            strict: strict,
          );
          if (!fetched.complete) partial = true;
          // a failed fetch keeps at least the ones shown under it
          if (fetched.replies.length >= replies.length) {
            replies = fetched.replies;
          }
        }
        // its pictures are fetched while the next ones' replies are asked
        pending.add(_withReplies(root, replies.take(maxReplies), images));
      }
      items = await Future.wait(pending);
    } catch (_) {
      // a cancelled export leaves nothing being written into the folder
      await images.settled();
      // a wall met anywhere wins over whatever else went wrong meanwhile
      if (images.walled) throw const SyncWall('HTTP 412 (comment image)');
      rethrow;
    }
    await images.settled();
    if (images.walled) throw const SyncWall('HTTP 412 (comment image)');
    return (items: items, images: images.saved, partial: partial);
  }

  /// The other downloads of [entry]'s video (its other parts), the download
  /// service's list; null: none known (a test, or no service).
  static Iterable<BiliDownloadEntryInfo> Function(BiliDownloadEntryInfo entry)?
  siblingsOf;

  /// How old another part's comments may be to be copied (user 2026-11-22
  /// D5).
  static const recentComments = Duration(hours: 24);

  /// The comments file of [entry] beside its video; null without a video.
  static File? commentsFileOf(BiliDownloadEntryInfo entry) {
    final merged = entry.mergedPath;
    if (merged == null) return null;
    return File(
      path.join(
        path.dirname(merged),
        '${path.basenameWithoutExtension(merged)}$commentsSuffix',
      ),
    );
  }

  /// A saved comments file as JSON; null when it is not one of format 2
  /// (format 1 has no `pb`: not merged, not copied).
  static Map<String, dynamic>? readComments(File file) {
    try {
      final json = jsonDecode(file.readAsStringSync());
      if (json is Map<String, dynamic> &&
          json['format'] == 'librepili-comments-2' &&
          json['comments'] is List) {
        return json;
      }
    } catch (_) {}
    return null;
  }

  /// A comments file as a sync merges it ([CommentFiles.readForMerge]).
  static ({
    List<Map<String, Object?>> comments,
    DateTime? fetchedAt,
    DateTime? firstFetchedAt,
  })
  readCommentsForMerge(File file) => CommentFiles.readForMerge(file);

  /// Copies the comments another part of [entry]'s video saved within
  /// [recentComments] (the newest whole one: not a `partial` list), and the
  /// files under [CommentImages.dirName] they point at, into [folder] as
  /// [base]'s. Returns the file copied; null when there was none, or when
  /// an image it points at is not there to copy (nothing but images
  /// written then: the comments are asked for instead, review 1 item 4).
  ///
  /// Which one is chosen from the files' heads alone ([CommentFiles.head]);
  /// only that one is read whole, off the UI thread (review 2 item 7: an
  /// 82-part video read every sibling's whole file for each part).
  static Future<String?> copyRecentComments(
    BiliDownloadEntryInfo entry,
    String folder,
    String base, {
    void Function()? check,
  }) async {
    final now = DateTime.now();
    final candidates = <({File file, DateTime at})>[];
    for (final sibling
        in siblingsOf?.call(entry) ?? const <BiliDownloadEntryInfo>[]) {
      if (sibling.avid != entry.avid || sibling.key == entry.key) continue;
      final file = commentsFileOf(sibling);
      if (file == null || path.equals(file.parent.path, folder)) continue;
      final head = CommentFiles.head(file);
      final at = head?.fetchedAt;
      if (head == null ||
          head.format != 'librepili-comments-2' ||
          head.partial ||
          at == null ||
          now.difference(at) > recentComments) {
        continue;
      }
      candidates.add((file: file, at: at));
    }
    candidates.sort((a, b) => b.at.compareTo(a.at));
    for (final (:file, at: _) in candidates) {
      final encoded = await CommentFiles.reencode(file.path);
      // not one after all (changed meanwhile): the next
      if (encoded == null) continue;
      try {
        await writeEncodedComments(
          encoded,
          from: [file.parent.path],
          folder: folder,
          base: base,
          title: entry.showTitle,
          check: check,
          requireAll: true,
        );
      } on MissingCommentImage catch (e) {
        if (kDebugMode) debugPrint('comments not copied: $e');
        return null;
      }
      return file.path;
    }
    return null;
  }

  /// [encoded] written as [base]'s comments in [folder], [title] its own:
  /// the image files it points at that [folder] lacks are copied over
  /// first, each from the first of the folders [from] that has it; then
  /// the file, whole or not at all. [requireAll] (a copy's): one that none
  /// of [from] has throws [MissingCommentImage] before the file is written
  /// (a sync passes over such: old ones gone missing before it).
  ///
  /// The folders are listed once each, not asked file by file (review 2
  /// item 7: thousands of images times 82 parts); [listings] keeps them
  /// for the parts of one sync.
  static Future<void> writeEncodedComments(
    EncodedComments encoded, {
    required List<String> from,
    required String folder,
    required String base,
    required String title,
    void Function()? check,
    bool requireAll = false,
    Map<String, Set<String>>? listings,
  }) async {
    listings ??= {};
    // the names in <dir>/comments_images, listed once per folder
    Set<String> listed(String dir) =>
        listings![path.normalize(dir)] ??= _imageNames(dir);
    final mine = listed(folder);
    final sources = [
      for (final dir in from)
        if (!path.equals(dir, folder)) dir,
    ];
    for (final rel in encoded.files) {
      final dst = LocalComments.inside(folder, rel);
      if (dst == null) continue;
      final parts = path.split(path.normalize(rel));
      // under comments_images, as written: found in the listings;
      // anything else is asked for file by file
      final name = parts.length == 2 && parts.first == CommentImages.dirName
          ? parts.last
          : null;
      bool has(String dir) {
        if (name != null) return listed(dir).contains(name);
        final f = LocalComments.inside(dir, rel);
        return f != null && File(f).existsSync();
      }

      if (has(folder)) continue;
      final srcDir = sources.firstWhereOrNull(has);
      final src = srcDir == null ? null : LocalComments.inside(srcDir, rel);
      if (src == null) {
        if (requireAll) throw MissingCommentImage(rel);
        continue;
      }
      check?.call();
      final target = File(dst);
      // not recursive above it: the video's folder must be there
      await target.parent.create();
      final part = '$dst.part';
      try {
        await File(src).copy(part);
        await File(part).rename(dst);
        if (name != null) mine.add(name);
      } on FileSystemException catch (e) {
        try {
          await File(part).delete();
        } catch (_) {}
        // gone meanwhile (its part deleted): as if it was not there
        if (requireAll && !File(src).existsSync()) {
          throw MissingCommentImage('$rel ($e)');
        }
        rethrow;
      }
    }
    check?.call();
    await writeChunksAtomic(
      File(path.join(folder, '$base$commentsSuffix')),
      encoded.chunks(title),
    );
  }

  static Set<String> _imageNames(String dir) {
    try {
      return {
        for (final e in Directory(
          path.join(dir, CommentImages.dirName),
        ).listSync())
          if (e is File) path.basename(e.path),
      };
    } on FileSystemException {
      return {};
    }
  }

  static Future<Map<String, Object?>> _withReplies(
    ReplyInfo root,
    Iterable<ReplyInfo> replies,
    CommentImages images,
  ) async {
    final json = replyToJson(root, images);
    final saved = Future.wait([
      for (final r in replies) replyToJson(r, images),
    ]);
    return (await json)..['replies'] = await saved;
  }

  /// [root]'s replies, up to [wanted]; `complete` false when a request
  /// failed on the way ([strict]: it throws instead).
  static Future<({List<ReplyInfo> replies, bool complete})> _replies(
    int oid,
    int root,
    int wanted,
    void Function() check, {
    bool strict = false,
  }) async {
    final out = <ReplyInfo>[];
    String? offset;
    while (out.length < wanted) {
      await Future.delayed(const Duration(milliseconds: 200));
      check();
      final res =
          await (detailListForTest?.call(root, offset) ??
              ReplyGrpc.detailList(
                oid: oid,
                root: root,
                rpid: 0,
                mode: Mode.MAIN_LIST_HOT,
                offset: offset,
              ));
      if (res is! Success<DetailListReply>) {
        if (strict) {
          SyncWall.check(res);
          throw StateError('replies of $root: $res');
        }
        return (replies: out, complete: false);
      }
      final page = res.response;
      out.addAll(page.root.replies);
      offset = page.paginationReply.nextOffset;
      if (page.root.replies.isEmpty || offset.isEmpty) break;
    }
    return (replies: out, complete: true);
  }

  /// [images] saves the comment's avatar (a thumbnail), pictures and emotes
  /// next to the video; their paths (relative to the comments file) are
  /// recorded, so the offline panel shows them without any network request.
  ///
  /// `pb` is the comment as bilibili sent it (ReplyInfo, base64), which the
  /// offline panel shows with the online comment's own widget; `files` maps
  /// the URLs in it to the saved copies. The other fields are the same
  /// comment in plain words, for people and other tools.
  static Future<Map<String, Object?>> replyToJson(
    ReplyInfo r, [
    CommentImages? images,
  ]) async {
    final pictures = <String>[];
    final emotes = <String, String>{};
    final files = <String, String>{};
    String? avatar;
    if (images != null) {
      Future<String?> keep(String url, {String? fetch}) async {
        if (url.isEmpty) return null;
        final local = await images.save(fetch ?? url);
        if (local != null) files[url] = local;
        return local;
      }

      // all asked for at once ([CommentImages.parallel] at a time), then
      // collected in order
      final face = r.member.face;
      // shown at 34 px: the original can be a few hundred KB
      final faceJob = keep(face, fetch: '${face.http2https}@96w_96h_1c.webp');
      final pictureJobs = [for (final p in r.content.pictures) keep(p.imgSrc)];
      final emoteJobs = {
        for (final e in r.content.emotes.entries) e.key: keep(e.value.url),
      };
      // the replies shown under it in the list: their emotes too
      final previewJobs = [
        for (final c in r.replies)
          for (final e in c.content.emotes.values) keep(e.url),
      ];
      avatar = await faceJob;
      for (final job in pictureJobs) {
        if (await job case final local?) pictures.add(local);
      }
      for (final MapEntry(:key, :value) in emoteJobs.entries) {
        if (await value case final local?) emotes[key] = local;
      }
      await Future.wait(previewJobs);
    }
    return {
      'rpid': r.id.toInt(),
      'mid': r.mid.toInt(),
      'uname': r.member.name,
      'avatar': r.member.face,
      'content': r.content.message,
      'ctime': r.ctime.toInt(),
      'like': r.like.toInt(),
      'replyCount': r.count.toInt(),
      if (pictures.isNotEmpty) 'pictures': pictures,
      if (emotes.isNotEmpty) 'emotes': emotes,
      'avatarFile': ?avatar,
      if (files.isNotEmpty) 'files': files,
      'pb': base64Encode(
        (r.deepCopy()
              ..unknownFields.clear()
              ..clearTrackInfo())
            .writeToBuffer(),
      ),
    };
  }

  // ------------------------------------------------------------ danmaku

  /// Bilibili XML danmaku format (as served by comment.bilibili.com).
  static String danmakuToXml(List<DanmakuElem> elems, {required int cid}) {
    final b = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8"?>\n<i>')
      ..write('<chatserver>chat.bilibili.com</chatserver>')
      ..write('<chatid>$cid</chatid><mission>0</mission>')
      ..write('<maxlimit>${elems.length}</maxlimit><state>0</state>')
      ..write('<real_name>0</real_name><source>k-v</source>\n');
    for (final e in elems) {
      final p = [
        (e.progress / 1000).toStringAsFixed(5),
        e.mode,
        e.fontsize,
        e.color,
        e.ctime,
        e.pool,
        e.midHash,
        e.idStr.isNotEmpty ? e.idStr : e.id,
        e.weight,
      ].join(',');
      b.write('<d p="$p">${_xmlEscape(e.content)}</d>\n');
    }
    b.write('</i>\n');
    return b.toString();
  }

  /// `<d ... p="..." ...>text</d>`; other tools may add attributes before
  /// or after `p` and quote it with ' instead of ".
  static final _xmlDanmaku = RegExp(
    r'''<d\s[^>]*?\bp\s*=\s*(?:"([^"]*)"|'([^']*)')[^>]*>([\s\S]*?)</d>''',
  );

  /// Parses Bilibili XML danmaku (as written by [danmakuToXml] or saved by
  /// other tools) back into elements for the player.
  static List<DanmakuElem> xmlToDanmaku(String xml) {
    final out = <DanmakuElem>[];
    for (final m in _xmlDanmaku.allMatches(xml)) {
      final p = (m.group(1) ?? m.group(2)!).split(',');
      if (p.length < 4) continue;
      final seconds = double.tryParse(p[0]);
      if (seconds == null) continue;
      out.add(
        DanmakuElem(
          progress: (seconds * 1000).round(),
          mode: int.tryParse(p[1]) ?? 1,
          fontsize: int.tryParse(p[2]) ?? 25,
          color: int.tryParse(p[3]) ?? 0xFFFFFF,
          ctime: p.length > 4 ? Int64(int.tryParse(p[4]) ?? 0) : null,
          pool: p.length > 5 ? int.tryParse(p[5]) : null,
          midHash: p.length > 6 ? p[6] : null,
          idStr: p.length > 7 ? p[7] : null,
          weight: p.length > 8 ? int.tryParse(p[8]) : null,
          content: _xmlUnescape(m.group(3)!),
        ),
      );
    }
    return out;
  }

  /// [xmlToDanmaku], all or nothing, read as XML (download-sync review 4
  /// item 3, review 5 item 1: a sync keeps what it reads as the old set
  /// and writes it back, so it must read what the file says or fail):
  /// [_StrictDanmakuXml]. Null when anything in it is not understood.
  static List<DanmakuElem>? xmlToDanmakuStrict(String xml) =>
      _StrictDanmakuXml(xml).read();

  static final _xmlEntity = RegExp(r'&(#[0-9]+|#[xX][0-9a-fA-F]+|[a-z]+);');

  /// Named and numeric (`&#39;`, `&#x27;`) entities, in one pass so an
  /// escaped `&amp;lt;` stays `&lt;`.
  static String _xmlUnescape(String s) => s.replaceAllMapped(_xmlEntity, (m) {
    final e = m[1]!;
    if (e.startsWith('#')) {
      final code = e.length > 1 && (e[1] == 'x' || e[1] == 'X')
          ? int.tryParse(e.substring(2), radix: 16)
          : int.tryParse(e.substring(1));
      return code != null && code >= 0 && code <= 0x10FFFF
          ? String.fromCharCode(code)
          : m[0]!;
    }
    return switch (e) {
      'lt' => '<',
      'gt' => '>',
      'quot' => '"',
      'apos' => "'",
      'amp' => '&',
      _ => m[0]!,
    };
  });

  static const _assW = 1920;
  static const _assH = 1080;
  static const _scrollSec = 8.0;
  static const _fixedSec = 4.0;

  /// ASS subtitles with a fixed default style, for external players.
  static String danmakuToAss(List<DanmakuElem> elems, {String title = ''}) {
    final b = StringBuffer()
      ..writeln('[Script Info]')
      ..writeln('Title: ${title.replaceAll('\n', ' ')}')
      ..writeln('ScriptType: v4.00+')
      ..writeln('PlayResX: $_assW')
      ..writeln('PlayResY: $_assH')
      ..writeln('WrapStyle: 2')
      ..writeln('ScaledBorderAndShadow: yes')
      ..writeln()
      ..writeln('[V4+ Styles]')
      ..writeln(
        'Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, '
        'OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, '
        'ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, '
        'Alignment, MarginL, MarginR, MarginV, Encoding',
      )
      ..writeln(
        'Style: Danmaku,Microsoft YaHei,50,&H00FFFFFF,&H00FFFFFF,'
        '&H80000000,&H00000000,0,0,0,0,100,100,0,0,1,2,0,7,0,0,0,1',
      )
      ..writeln()
      ..writeln('[Events]')
      ..writeln(
        'Format: Layer, Start, End, Style, Name, MarginL, MarginR, '
        'MarginV, Effect, Text',
      );

    const lineGap = 6;
    final scrollFree = <double>[]; // per lane: time the lane frees up
    final topFree = <double>[];
    final bottomFree = <double>[];

    int lane(List<double> free, double t, int maxLanes) {
      for (var i = 0; i < free.length; i++) {
        if (free[i] <= t) return i;
      }
      if (free.length < maxLanes) {
        free.add(0);
        return free.length - 1;
      }
      // all busy: reuse the one that frees up first
      var best = 0;
      for (var i = 1; i < free.length; i++) {
        if (free[i] < free[best]) best = i;
      }
      return best;
    }

    for (final e in elems) {
      final text = e.content.trim();
      if (text.isEmpty) continue;
      final mode = e.mode;
      if (mode == 7 || mode == 8 || mode == 9) continue; // scripted/advanced
      final size = _fontPx(e.fontsize);
      final lineH = size + lineGap;
      final maxLanes = math.max(1, (_assH * 0.85 / lineH).floor());
      final w = _textWidth(text, size);
      final t = e.progress / 1000;
      final color = e.color == 0xFFFFFF || e.color == 0
          ? ''
          : '\\c${_assColor(e.color)}';
      final sizeTag = size == 50 ? '' : '\\fs$size';
      final String tags;
      final double end;
      if (mode == 4 || mode == 5) {
        end = t + _fixedSec;
        if (mode == 5) {
          final l = lane(topFree, t, maxLanes);
          topFree[l] = end;
          tags = '\\an8\\pos(${_assW ~/ 2},${l * lineH})';
        } else {
          final l = lane(bottomFree, t, maxLanes);
          bottomFree[l] = end;
          tags = '\\an2\\pos(${_assW ~/ 2},${_assH - l * lineH})';
        }
      } else {
        end = t + _scrollSec;
        final l = lane(scrollFree, t, maxLanes);
        // lane is free again once this item has fully entered the screen
        scrollFree[l] = t + (w + 40) * _scrollSec / (_assW + w);
        tags = '\\move($_assW,${l * lineH},${-w},${l * lineH})';
      }
      b.writeln(
        'Dialogue: 0,${_assTime(t)},${_assTime(end)},Danmaku,,0,0,0,,'
        '{$tags$color$sizeTag}${_assEscape(text)}',
      );
    }
    return b.toString();
  }

  static int _fontPx(int fontsize) => switch (fontsize) {
    <= 18 => 38,
    >= 36 => 68,
    _ => 50,
  };

  static int _textWidth(String s, int size) {
    var w = 0.0;
    for (final r in s.runes) {
      w += r < 0x2E80 ? size * 0.55 : size.toDouble();
    }
    return w.ceil();
  }

  static String _assColor(int rgb) {
    final r = (rgb >> 16) & 0xFF, g = (rgb >> 8) & 0xFF, b = rgb & 0xFF;
    String h(int v) => v.toRadixString(16).padLeft(2, '0').toUpperCase();
    return '&H${h(b)}${h(g)}${h(r)}&';
  }

  static String _assTime(double s) {
    final cs = (s * 100).round();
    final h = cs ~/ 360000;
    final m = (cs % 360000) ~/ 6000;
    final sec = (cs % 6000) ~/ 100;
    final c = cs % 100;
    String two(int v) => v.toString().padLeft(2, '0');
    return '$h:${two(m)}:${two(sec)}.${two(c)}';
  }

  static String _assEscape(String s) => s
      .replaceAll('{', '｛')
      .replaceAll('}', '｝')
      .replaceAll('\\', '＼')
      .replaceAll('\r', '')
      .replaceAll('\n', '\\N');

  static String _xmlEscape(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '');

  static String _safe(String s) => s.replaceAll(RegExp(r'[\\/:*?"<>|\s]'), '_');
}

/// A danmaku XML read strictly ([DownloadExtras.xmlToDanmakuStrict],
/// download-sync review 5 item 1), without an XML package: what such a file
/// can hold is read as XML reads it — comments (skipped, a `<d>` in one
/// too), CDATA sections (their text as it is), the five named entities and
/// character references, attributes in either quote — and anything else
/// (a DOCTYPE, another entity, an element it does not know, a `<d>`
/// without a `p` that reads, text outside the elements) fails the read.
/// Failing is always safe here (the files are left alone); misreading is
/// not.
class _StrictDanmakuXml {
  _StrictDanmakuXml(this._s);

  final String _s;
  int _i = 0;

  /// The elements beside the danmaku in bilibili's files (and ours).
  static const _meta = {
    'chatserver',
    'chatid',
    'mission',
    'maxlimit',
    'state',
    'real_name',
    'source',
  };

  static final _name = RegExp(r'[A-Za-z_][A-Za-z0-9_.\-]*');

  List<DanmakuElem>? read() {
    try {
      return _document();
    } on FormatException {
      return null;
    }
  }

  Never _fail() => throw const FormatException('not understood');

  bool _at(String text) => _s.startsWith(text, _i);

  void _spaces() {
    while (_i < _s.length && ' \t\r\n'.contains(_s[_i])) {
      _i++;
    }
  }

  /// Spaces and comments between elements.
  void _between() {
    while (true) {
      _spaces();
      if (!_at('<!--')) return;
      _comment();
    }
  }

  void _comment() {
    final end = _s.indexOf('-->', _i + 4);
    // `--` is not allowed inside one
    if (end < 0 || _s.substring(_i + 4, end).contains('--')) _fail();
    _i = end + 3;
  }

  List<DanmakuElem> _document() {
    if (_at('﻿')) _i++;
    if (_at('<?xml')) {
      final end = _s.indexOf('?>', _i);
      if (end < 0) _fail();
      _i = end + 2;
    }
    _between();
    final root = _startTag();
    if (root.name != 'i' || root.empty) _fail();
    final out = <DanmakuElem>[];
    while (true) {
      _between();
      if (_at('</')) {
        _endTag('i');
        break;
      }
      final tag = _startTag();
      final text = tag.empty ? '' : _text(tag.name);
      if (tag.name == 'd') {
        out.add(_danmaku(tag.attributes['p'] ?? _fail(), text));
      } else if (!_meta.contains(tag.name)) {
        _fail();
      }
    }
    _between();
    if (_i != _s.length) _fail();
    return out;
  }

  ({String name, Map<String, String> attributes, bool empty}) _startTag() {
    if (!_at('<') || _at('</') || _at('<!') || _at('<?')) _fail();
    _i++;
    final name = _readName();
    final attributes = <String, String>{};
    while (true) {
      final before = _i;
      _spaces();
      if (_at('/>')) {
        _i += 2;
        return (name: name, attributes: attributes, empty: true);
      }
      if (_at('>')) {
        _i++;
        return (name: name, attributes: attributes, empty: false);
      }
      // attributes are set apart by spaces
      if (_i == before) _fail();
      final attribute = _readName();
      _spaces();
      if (!_at('=')) _fail();
      _i++;
      _spaces();
      final quote = _i < _s.length ? _s[_i] : '';
      if (quote != '"' && quote != "'") _fail();
      final end = _s.indexOf(quote, _i + 1);
      if (end < 0) _fail();
      final raw = _s.substring(_i + 1, end);
      if (raw.contains('<') || attributes.containsKey(attribute)) _fail();
      attributes[attribute] = _decode(raw);
      _i = end + 1;
    }
  }

  String _readName() {
    final m = _name.matchAsPrefix(_s, _i);
    if (m == null) _fail();
    _i = m.end;
    return m[0]!;
  }

  void _endTag(String name) {
    _i += 2;
    if (_readName() != name) _fail();
    _spaces();
    if (!_at('>')) _fail();
    _i++;
  }

  /// An element's text up to its end tag: characters, references, CDATA
  /// and comments; no element inside it.
  String _text(String name) {
    final b = StringBuffer();
    while (true) {
      if (_i >= _s.length) _fail();
      if (_at('<![CDATA[')) {
        final end = _s.indexOf(']]>', _i + 9);
        if (end < 0) _fail();
        b.write(_s.substring(_i + 9, end));
        _i = end + 3;
      } else if (_at('<!--')) {
        _comment();
      } else if (_at('</')) {
        _endTag(name);
        return b.toString();
      } else if (_at('<')) {
        _fail();
      } else {
        final next = _s.indexOf('<', _i);
        if (next < 0) _fail();
        final raw = _s.substring(_i, next);
        if (raw.contains(']]>')) _fail();
        b.write(_decode(raw));
        _i = next;
      }
    }
  }

  /// [raw] with its references read; one it does not know fails.
  String _decode(String raw) {
    final b = StringBuffer();
    var j = 0;
    while (true) {
      final amp = raw.indexOf('&', j);
      if (amp < 0) {
        b.write(raw.substring(j));
        return b.toString();
      }
      b.write(raw.substring(j, amp));
      final semi = raw.indexOf(';', amp);
      if (semi < 0) _fail();
      b.write(_reference(raw.substring(amp + 1, semi)));
      j = semi + 1;
    }
  }

  String _reference(String ref) {
    switch (ref) {
      case 'lt':
        return '<';
      case 'gt':
        return '>';
      case 'amp':
        return '&';
      case 'quot':
        return '"';
      case 'apos':
        return "'";
    }
    final code = ref.startsWith('#x')
        ? int.tryParse(ref.substring(2), radix: 16)
        : ref.startsWith('#') && ref.length > 1
        ? int.tryParse(ref.substring(1))
        : null;
    // a character XML allows
    if (code == null ||
        !(code == 0x9 ||
            code == 0xA ||
            code == 0xD ||
            (code >= 0x20 && code <= 0xD7FF) ||
            (code >= 0xE000 && code <= 0xFFFD) ||
            (code >= 0x10000 && code <= 0x10FFFF))) {
      _fail();
    }
    return String.fromCharCode(code);
  }

  /// A `<d>`: its `p` read whole (time a number; mode, size, colour, and
  /// the send time, pool and weight when there, whole numbers).
  DanmakuElem _danmaku(String attribute, String text) {
    final p = attribute.split(',');
    if (p.length < 4) _fail();
    final seconds = double.tryParse(p[0]);
    int whole(String v) => int.tryParse(v) ?? _fail();
    if (seconds == null) _fail();
    return DanmakuElem(
      progress: (seconds * 1000).round(),
      mode: whole(p[1]),
      fontsize: whole(p[2]),
      color: whole(p[3]),
      ctime: p.length > 4 ? Int64(whole(p[4])) : null,
      pool: p.length > 5 ? whole(p[5]) : null,
      midHash: p.length > 6 ? p[6] : null,
      idStr: p.length > 7 ? p[7] : null,
      weight: p.length > 8 ? whole(p[8]) : null,
      content: text,
    );
  }
}

/// The video's comments are closed ([DownloadExtras.commentsClosedCodes]):
/// there are none to save, and nothing failed.
class CommentsClosed implements Exception {
  const CommentsClosed();

  @override
  String toString() => 'comments closed';
}

/// A comment image a copy of comments needs is not there to copy.
class MissingCommentImage implements Exception {
  const MissingCommentImage(this.file);

  final String file;

  @override
  String toString() => 'missing comment image $file';
}

class _Cancelled implements Exception {
  const _Cancelled();

  @override
  String toString() => 'cancelled';
}

/// Pictures and emotes of saved comments, stored once per URL in
/// `comments_images/` next to the comments file.
///
/// [parallel] at a time: they come from bilibili's image servers, not its
/// API (the comment requests themselves stay one at a time), and one after
/// another they were most of the time comments took — hundreds of avatars
/// and emotes for 200 comments.
class CommentImages {
  CommentImages(this.folder, {this.cancelled, this.stopAtWall = false});

  static const dirName = 'comments_images';

  static const parallel = 6;

  final String folder;

  /// Once true (the entry was deleted), the ones still waiting are not
  /// fetched.
  final bool Function()? cancelled;

  /// A sync's (review 1, item 4): an image answered with HTTP 412 is a
  /// risk-control wall — [walled], and the ones still waiting are not
  /// fetched.
  final bool stopAtWall;

  /// An image was answered with HTTP 412 ([stopAtWall] only).
  bool walled = false;

  final _done = <String, Future<String?>>{};
  int saved = 0;

  int _running = 0;
  final _waiting = Queue<Completer<void>>();

  /// Returns the path relative to [folder], or null if it failed.
  Future<String?> save(String url) {
    if (url.isEmpty) return Future.value();
    url = url.http2https;
    return _done[url] ??= _save(url);
  }

  /// Until every save asked for so far is done: nothing is written into the
  /// folder after it.
  Future<void> settled() => Future.wait(_done.values);

  Future<String?> _save(String url) async {
    if (_running < parallel) {
      _running++;
    } else {
      final turn = Completer<void>();
      _waiting.add(turn);
      // [_running] is handed over, not given back
      await turn.future;
    }
    try {
      if (walled || (cancelled?.call() ?? false)) return null;
      return await _fetch(url);
    } finally {
      if (_waiting.isNotEmpty) {
        _waiting.removeFirst().complete();
      } else {
        _running--;
      }
    }
  }

  Future<String?> _fetch(String url) async {
    String? result;
    try {
      var ext = path.extension(Uri.parse(url).path).toLowerCase();
      if (ext.isEmpty || ext.length > 5) ext = '.jpg';
      final name = '${md5.convert(utf8.encode(url))}$ext';
      final file = File(path.join(folder, dirName, name));
      if (!file.existsSync()) {
        // not recursive: if the video folder was deleted meanwhile, fail
        // instead of recreating it as an orphan
        await file.parent.create();
        final part = '${file.path}.part';
        await Request.dio.download(url, part);
        await File(part).rename(file.path);
        saved++;
      }
      result = '$dirName/$name';
    } catch (e) {
      if (stopAtWall &&
          e is DioException &&
          DownloadSync.isWall(e.response?.statusCode)) {
        walled = true;
      }
      if (kDebugMode) debugPrint('comment image $url: $e');
    }
    return result;
  }
}
