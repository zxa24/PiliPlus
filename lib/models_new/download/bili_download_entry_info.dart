import 'dart:io' show File;

import 'package:PiliPlus/models/common/video/video_quality.dart';
import 'package:PiliPlus/models/common/video/video_type.dart';
import 'package:PiliPlus/models_new/download/download_entry.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:get/route_manager.dart';
import 'package:material_ui/material_ui.dart';

export 'package:PiliPlus/models_new/download/download_entry.dart';

class BiliDownloadEntryInfo extends DownloadEntry {
  /// [DownloadEntry.platform] of these.
  static const platformId = 'bilibili';

  int mediaType;
  bool hasDashAudio;
  @override
  bool isCompleted;
  @override
  int totalBytes;
  @override
  int downloadedBytes;
  @override
  final String title;
  String? typeTag;
  @override
  final String cover;
  int? videoQuality;
  int preferedVideoQuality;
  String qualityPithyDescription;
  final int guessedTotalBytes;
  @override
  int totalTimeMilli;

  /// LibrePili: a sync sets it to the danmaku saved (review 1, item 12).
  int danmakuCount;
  @override
  final int timeUpdateStamp;
  final int timeCreateStamp;
  final bool canPlayInAdvance;
  bool interruptTransformTempFile;
  final int avid;
  final int? spid;
  final String bvid;
  final int? ownerId;
  @override
  final String? ownerName;
  PageInfo? pageData;
  final String? seasonId;
  final SourceInfo? source;
  EpInfo? ep;

  /// LibrePili: the 合集 (ugc season) this video is an episode of, with its
  /// place there (feature-logs/download-sync design §3.1); null for a video
  /// outside one and for downloads made before it was recorded (a sync
  /// fills it in). Under a key of its own: `season_id` is the bangumi
  /// season's, to this app and to the other clients that read the record.
  UgcSeasonRecord? ugcSeason;

  /// LibrePili: the 合集 another part of the video has, taken when the list
  /// was built (pages/download controller's `buildDownloadPages`) for a
  /// record without [ugcSeason]: it groups and orders the entry ([season])
  /// but is never written ([toJson], `librepili.json`); a sync puts it in
  /// [ugcSeason] only once the video's own answer has it (review 2 item 3).
  UgcSeasonRecord? inferredSeason;

  /// [ugcSeason], or else [inferredSeason]: what the list groups by.
  UgcSeasonRecord? get season => ugcSeason ?? inferredSeason;

  /// LibrePili: changes this app made to the record in memory
  /// ([recordChanges]: the 合集, the danmaku count) and how many of them a
  /// save that succeeded has written ([recordSaved]): a sync saves again
  /// until they are on disk (review 2 item 4, review 3 item 7). Not saved.
  int recordChanges = 0;
  int recordSaved = 0;
  bool get recordUnsaved => recordChanges != recordSaved;

  /// [ugcSeason] set to [record], counted unsaved when it changes.
  void setSeason(UgcSeasonRecord record) {
    if (record == ugcSeason) return;
    ugcSeason = record;
    recordChanges++;
  }

  /// [danmakuCount] set to [count], counted unsaved when it changes.
  void setDanmakuCount(int count) {
    if (count == danmakuCount) return;
    danmakuCount = count;
    recordChanges++;
  }

  /// LibrePili: `librepili.json` beside the video could not be written; a
  /// sync writes it again (review 2 item 4). Not saved.
  bool infoUnwritten = false;

  /// What this app changed on [other] (the same download, another object:
  /// the list read again meanwhile, review 2 item 13 / review 3 item 4):
  /// its 合集, its danmaku count, and whether they and `librepili.json`
  /// are on disk yet. This one's next save keeps them.
  void takeRecordStateOf(BiliDownloadEntryInfo other) {
    if (identical(other, this)) return;
    ugcSeason = other.ugcSeason;
    danmakuCount = other.danmakuCount;
    recordChanges = other.recordChanges;
    recordSaved = other.recordSaved;
    infoUnwritten = other.infoUnwritten;
  }

  /// Absolute path of the merged single-file video (audio + video), set once
  /// the downloaded DASH streams have been remuxed. Null for legacy entries
  /// that still play from the separate `.m4s` files.
  @override
  String? mergedPath;

  /// The other exported files when the segments of an old (durl) stream had
  /// no common MP4 mapping and were kept as they are: [mergedPath] is then
  /// only the first part, so the entry is complete on disk but not playable
  /// as one video.
  @override
  List<String>? mergedParts;

  /// LibrePili: the video is complete, the extras next to it (comments,
  /// subtitles, ...) are not saved yet; they are saved again after a
  /// restart.
  @override
  bool extrasPending;

  /// LibrePili: the video is complete, its transcript is not: transcribed
  /// in the background (DownloadTranscripts), after a restart too.
  @override
  bool transcriptPending;

  /// LibrePili (Android local player): the video is played from this
  /// `content://` URI (system grant, not copied); [mergedPath] then names it
  /// inside a cache folder that holds only the small side files. Not saved.
  String? playUri;

  /// Stable identity of [playUri] (provider + document id), for the resume
  /// position. Not saved.
  String? playKey;

  int get cid => source?.cid ?? pageData!.cid;

  @override
  DownloadKey get key => 'bili:$cid';

  @override
  String get platform => platformId;

  @override
  String get logLabel => '$cid';

  /// [typeTag] names the stream sub-folder; an `entry.json` written by
  /// another client may have none, so every path built from it uses this
  /// fallback (never `typeTag!`, which crashes the playback path).
  @override
  String get streamTypeTag => typeTag ?? '0';

  String get pageId => seasonId ?? avid.toString();

  /// One 合集's episodes are one group (design §3.1): `ugcs_<id>` can be
  /// neither a bangumi season (`seasonId`, a number) nor a video (its avid,
  /// a number) nor a YouTube video (`yt_<id>`).
  @override
  String get groupId => switch (season) {
    final season? when ep == null => UgcSeasonRecord.groupIdOf(season.id),
    _ => pageId,
  };

  @override
  String get groupTitle => switch (season) {
    final season? when ep == null && season.title.isNotEmpty => season.title,
    _ => title,
  };

  /// In a 合集: its order, then the part.
  @override
  int get sortKey {
    final page = pageData?.page ?? 0;
    return switch (season) {
      final season? when ep == null => UgcSeasonRecord.sortKeyOf(
        season.order,
        page,
      ),
      _ => ep?.sortIndex ?? pageData!.page,
    };
  }

  /// The quality downloaded (not the one asked for).
  @override
  String? get qualityLabel => switch (videoQuality) {
    final videoQuality? => VideoQuality.fromCode(videoQuality).shortDesc,
    null => null,
  };

  @override
  String get showTitle {
    if (pageData case PageInfo(:final part)) {
      return part != null && part.isNotEmpty ? part : title;
    }
    if (ep case final ep?) {
      return ep.showTitle ?? '${ep.index} ${ep.indexTitle}';
    }
    return title;
  }

  Widget moreBtn(ColorScheme colorScheme) => SizedBox(
    width: 29,
    height: 29,
    child: PopupMenuButton(
      padding: EdgeInsets.zero,
      position: PopupMenuPosition.under,
      icon: Icon(
        Icons.more_vert_outlined,
        color: colorScheme.outline,
        size: 18,
      ),
      itemBuilder: (_) => [
        PopupMenuItem(
          height: 38,
          child: const Text('查看详情页', style: TextStyle(fontSize: 13)),
          onTap: () {
            if (ep case final ep?) {
              if (ep.from == VideoType.pugv.name) {
                PageUtils.viewPugv(
                  seasonId: seasonId,
                  epId: ep.episodeId,
                );
              } else {
                PageUtils.viewPgc(
                  seasonId: seasonId,
                  epId: ep.episodeId,
                );
              }
              return;
            }
            PageUtils.toVideoPage(
              aid: avid,
              bvid: bvid,
              cid: cid,
              epId: ep?.episodeId,
              title: title,
              cover: cover,
              isVertical: pageData?.isVertical ?? false,
            );
          },
        ),
        if (PlatformUtils.isDesktop)
          PopupMenuItem(
            height: 38,
            child: const Text('打开本地文件夹', style: TextStyle(fontSize: 13)),
            onTap: () => PathUtils.openDir(
              mergedPath != null ? File(mergedPath!).parent.path : entryDirPath,
            ),
          )
        else
          PopupMenuItem(
            height: 38,
            child: Text(
              mergedPath != null ? '复制视频路径' : '复制缓存路径',
              style: const TextStyle(fontSize: 13),
            ),
            onTap: () => Utils.copyText(mergedPath ?? entryDirPath),
          ),
        if (ownerId case final mid?)
          PopupMenuItem(
            height: 38,
            child: Text(
              '访问${ownerName != null ? '：$ownerName' : '用户主页'}',
              style: const TextStyle(fontSize: 13),
            ),
            onTap: () => Get.toNamed('/member?mid=$mid'),
          ),
      ],
    ),
  );

  BiliDownloadEntryInfo({
    this.mediaType = 1,
    this.hasDashAudio = false,
    required this.isCompleted,
    required this.totalBytes,
    required this.downloadedBytes,
    required this.title,
    this.typeTag,
    required this.cover,
    this.videoQuality,
    required this.preferedVideoQuality,
    this.qualityPithyDescription = '',
    required this.guessedTotalBytes,
    required this.totalTimeMilli,
    required this.danmakuCount,
    this.timeUpdateStamp = 0,
    this.timeCreateStamp = 0,
    this.canPlayInAdvance = false,
    this.interruptTransformTempFile = false,
    required this.avid,
    this.spid,
    required this.bvid,
    this.ownerId,
    this.ownerName,
    this.pageData,
    this.seasonId,
    this.source,
    this.ep,
    this.mergedPath,
    this.mergedParts,
    this.extrasPending = false,
    this.transcriptPending = false,
    this.ugcSeason,
  });

  factory BiliDownloadEntryInfo.fromJson(
    Map<String, dynamic> json,
  ) => BiliDownloadEntryInfo(
    mediaType: json['media_type'] as int? ?? 1,
    hasDashAudio: json['has_dash_audio'] as bool? ?? false,
    isCompleted: json['is_completed'] as bool,
    totalBytes: json['total_bytes'] as int,
    downloadedBytes: json['downloaded_bytes'] as int,
    title: json['title'] as String,
    typeTag: json['type_tag'] as String?,
    cover: json['cover'] as String,
    videoQuality: json['video_quality'] as int?,
    preferedVideoQuality: json['prefered_video_quality'] as int,
    qualityPithyDescription: json['quality_pithy_description'] as String? ?? '',
    guessedTotalBytes: json['guessed_total_bytes'] as int,
    totalTimeMilli: json['total_time_milli'] as int,
    danmakuCount: json['danmaku_count'] as int,
    timeUpdateStamp: json['time_update_stamp'] as int? ?? 0,
    timeCreateStamp: json['time_create_stamp'] as int? ?? 0,
    canPlayInAdvance: json['can_play_in_advance'] as bool? ?? false,
    interruptTransformTempFile:
        json['interrupt_transform_temp_file'] as bool? ?? false,
    avid: json['avid'] as int,
    spid: json['spid'] as int?,
    bvid: json['bvid'] as String,
    ownerId: json['owner_id'] as int?,
    ownerName: json['owner_name'] as String?,
    pageData: json['page_data'] != null
        ? PageInfo.fromJson(json['page_data'] as Map<String, dynamic>)
        : null,
    seasonId: json['season_id'] as String?,
    source: json['source'] != null
        ? SourceInfo.fromJson(json['source'] as Map<String, dynamic>)
        : null,
    ep: json['ep'] != null
        ? EpInfo.fromJson(json['ep'] as Map<String, dynamic>)
        : null,
    mergedPath: json['merged_path'] as String?,
    mergedParts: (json['merged_parts'] as List?)?.whereType<String>().toList(),
    extrasPending: json['extras_pending'] as bool? ?? false,
    transcriptPending: json['transcript_pending'] as bool? ?? false,
    ugcSeason: UgcSeasonRecord.tryParse(json[UgcSeasonRecord.jsonKey]),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'media_type': mediaType,
    'has_dash_audio': hasDashAudio,
    'is_completed': isCompleted,
    'total_bytes': totalBytes,
    'downloaded_bytes': downloadedBytes,
    'title': title,
    'type_tag': ?typeTag,
    'cover': cover,
    'video_quality': ?videoQuality,
    'prefered_video_quality': preferedVideoQuality,
    'quality_pithy_description': qualityPithyDescription,
    'guessed_total_bytes': guessedTotalBytes,
    'total_time_milli': totalTimeMilli,
    'danmaku_count': danmakuCount,
    'time_update_stamp': timeUpdateStamp,
    'time_create_stamp': timeCreateStamp,
    'can_play_in_advance': canPlayInAdvance,
    'interrupt_transform_temp_file': interruptTransformTempFile,
    'avid': avid,
    'spid': ?spid,
    'bvid': bvid,
    'owner_id': ownerId,
    'owner_name': ownerName,
    'page_data': ?pageData?.toJson(),
    'season_id': ?seasonId,
    'source': ?source?.toJson(),
    'ep': ?ep?.toJson(),
    'merged_path': ?mergedPath,
    'merged_parts': ?mergedParts,
    if (extrasPending) 'extras_pending': true,
    if (transcriptPending) 'transcript_pending': true,
    UgcSeasonRecord.jsonKey: ?ugcSeason?.toJson(),
  };

  /// Every top-level key [toJson] can write: [toJsonOver] drops these from
  /// the record on disk (one left out now, as `merged_path` of a video
  /// moved, must not come back from there).
  static const ownKeys = {
    'media_type',
    'has_dash_audio',
    'is_completed',
    'total_bytes',
    'downloaded_bytes',
    'title',
    'type_tag',
    'cover',
    'video_quality',
    'prefered_video_quality',
    'quality_pithy_description',
    'guessed_total_bytes',
    'total_time_milli',
    'danmaku_count',
    'time_update_stamp',
    'time_create_stamp',
    'can_play_in_advance',
    'interrupt_transform_temp_file',
    'avid',
    'spid',
    'bvid',
    'owner_id',
    'owner_name',
    'page_data',
    'season_id',
    'source',
    'ep',
    'merged_path',
    'merged_parts',
    'extras_pending',
    'transcript_pending',
    UgcSeasonRecord.jsonKey,
  };

  /// [toJson] over [disk], the record as it is on disk (review 2 item 6):
  /// the keys this model does not know (another client's: PiliPlus, the
  /// official app) are kept, after this model's own; so are the ones it
  /// does not know inside `page_data`, `source` and `ep` (the official
  /// app's objects), not inside this app's own `librepili_ugc_season`. A record without
  /// such keys is written as [toJson] alone writes it.
  Map<String, dynamic> toJsonOver(Map<String, dynamic>? disk) {
    final out = toJson();
    if (disk == null) return out;
    // not `librepili_ugc_season`: this app's own, a field it leaves out
    // there must not come back (review 3 item 12)
    for (final key in const ['page_data', 'source', 'ep']) {
      if ((disk[key], out[key]) case (final Map old, final Map now)) {
        out[key] = {
          ...now,
          for (final MapEntry(key: sub, value: v) in old.entries)
            if (!now.containsKey(sub)) sub: v,
        };
      }
    }
    for (final MapEntry(:key, :value) in disk.entries) {
      if (!ownKeys.contains(key)) out[key] = value;
    }
    // a 合集 record this build cannot read (a later one's): kept as it is,
    // not taken for none (review 5 item 8)
    final record = disk[UgcSeasonRecord.jsonKey];
    if (ugcSeason == null &&
        record != null &&
        UgcSeasonRecord.tryParse(record) == null) {
      out[UgcSeasonRecord.jsonKey] = record;
    }
    return out;
  }
}

/// LibrePili: a video's 合集 and its place there (feature-logs/download-sync
/// design §3.1), as `entry.json` keeps it under [jsonKey].
class UgcSeasonRecord {
  const UgcSeasonRecord({
    required this.id,
    required this.title,
    this.sectionId,
    this.sectionTitle,
    required this.order,
  });

  /// A key neither bilibili's own client nor PiliPlus writes.
  static const jsonKey = 'librepili_ugc_season';

  /// The 合集's id (`ugc_season.id`).
  final int id;
  final String title;
  final int? sectionId;
  final String? sectionTitle;

  /// Where the episode is in the 合集: its index once the sections' episodes
  /// are put end to end, in their order (0 first).
  final int order;

  static String groupIdOf(int id) => 'ugcs_$id';

  /// Order first, then the part (parts of one episode stay together; a
  /// video has far fewer than 100000).
  static int sortKeyOf(int order, int page) => order * 100000 + page;

  /// Null for anything that is not a record of this shape: a record written
  /// by a later build with something else under the key reads as without.
  static UgcSeasonRecord? tryParse(Object? json) {
    if (json case {'id': final int id, 'order': final int order}) {
      return UgcSeasonRecord(
        id: id,
        title: json['title'] is String ? json['title'] as String : '',
        sectionId: json['section_id'] is int ? json['section_id'] as int : null,
        sectionTitle: json['section_title'] is String
            ? json['section_title'] as String
            : null,
        order: order,
      );
    }
    return null;
  }

  /// The record of [aid] in a 合集 as the video's own answer has it
  /// (`view.ugc_season`, or the download panel's `ugcSeason` as JSON): its
  /// `sections[].episodes[]`, in that order. Null when [aid] is in none.
  static UgcSeasonRecord? fromSeasonJson(Object? season, int aid) {
    if (season is! Map) return null;
    final id = season['id'];
    final sections = season['sections'];
    if (id is! int || sections is! List) return null;
    var order = 0;
    for (final section in sections) {
      if (section is! Map) continue;
      final episodes = section['episodes'];
      if (episodes is! List) continue;
      for (final episode in episodes) {
        if (episode is Map && episode['aid'] == aid) {
          return UgcSeasonRecord(
            id: id,
            title: '${season['title'] ?? ''}',
            sectionId: section['id'] is int ? section['id'] as int : null,
            sectionTitle: section['title'] is String
                ? section['title'] as String
                : null,
            order: order,
          );
        }
        order++;
      }
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'section_id': ?sectionId,
    'section_title': ?sectionTitle,
    'order': order,
  };

  @override
  bool operator ==(Object other) =>
      other is UgcSeasonRecord &&
      other.id == id &&
      other.title == title &&
      other.sectionId == sectionId &&
      other.sectionTitle == sectionTitle &&
      other.order == order;

  @override
  int get hashCode => Object.hash(id, title, sectionId, sectionTitle, order);
}

class PageInfo {
  final int cid;
  final int page;
  final String? from;
  final String? part;
  final String? vid;
  final bool hasAlias;
  final int tid;
  int width;
  int height;
  final int rotate;
  final String? downloadTitle;
  final String? downloadSubtitle;

  bool get cacheWidth => width <= height;

  bool get isVertical => rotate == 1 ? width > height : height > width;

  PageInfo({
    required this.cid,
    required this.page,
    this.from,
    this.part,
    this.vid,
    required this.hasAlias,
    required this.tid,
    this.width = 0,
    this.height = 0,
    this.rotate = 0,
    this.downloadTitle,
    this.downloadSubtitle,
  });

  factory PageInfo.fromJson(Map<String, dynamic> json) => PageInfo(
    cid: json['cid'] as int,
    page: json['page'] as int,
    from: json['from'] as String?,
    part: json['part'] as String?,
    vid: json['vid'] as String?,
    hasAlias: json['has_alias'] as bool,
    tid: json['tid'] as int,
    width: json['width'] as int? ?? 0,
    height: json['height'] as int? ?? 0,
    rotate: json['rotate'] as int? ?? 0,
    downloadTitle: json['download_title'] as String?,
    downloadSubtitle: json['download_subtitle'] as String?,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'cid': cid,
    'page': page,
    'from': ?from,
    'part': ?part,
    'vid': ?vid,
    'has_alias': hasAlias,
    'tid': tid,
    'width': width,
    'height': height,
    'rotate': rotate,
    'download_title': downloadTitle,
    'download_subtitle': downloadSubtitle,
  };
}

class SourceInfo {
  final int avId;
  final int cid;

  SourceInfo({
    required this.avId,
    required this.cid,
  });

  factory SourceInfo.fromJson(Map<String, dynamic> json) => SourceInfo(
    avId: json['av_id'] as int,
    cid: json['cid'] as int,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'av_id': avId,
    'cid': cid,
  };
}

class EpInfo {
  final int avId;
  final int page;
  final int danmaku;
  final String cover;
  final int episodeId;
  final String index;
  final String indexTitle;
  final String? showTitle;
  final String from;
  final int seasonType;
  int width;
  int height;
  final int rotate;
  final String link;
  final String bvid;
  final int sortIndex;

  EpInfo({
    required this.avId,
    required this.page,
    required this.danmaku,
    required this.cover,
    required this.episodeId,
    required this.index,
    required this.indexTitle,
    this.showTitle,
    required this.from,
    required this.seasonType,
    required this.width,
    required this.height,
    required this.rotate,
    this.link = '',
    this.bvid = '',
    this.sortIndex = 0,
  });

  factory EpInfo.fromJson(Map<String, dynamic> json) => EpInfo(
    avId: json['av_id'] as int,
    page: json['page'] as int,
    danmaku: json['danmaku'] as int,
    cover: json['cover'] as String,
    episodeId: json['episode_id'] as int,
    index: json['index'] as String,
    indexTitle: json['index_title'] as String,
    showTitle: json['show_title'] as String?,
    from: json['from'] as String,
    seasonType: json['season_type'] as int,
    width: json['width'] as int,
    height: json['height'] as int,
    rotate: json['rotate'] as int,
    link: json['link'] as String? ?? '',
    bvid: json['bvid'] as String? ?? '',
    sortIndex: json['sort_index'] as int? ?? 0,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'av_id': avId,
    'page': page,
    'danmaku': danmaku,
    'cover': cover,
    'episode_id': episodeId,
    'index': index,
    'index_title': indexTitle,
    'show_title': showTitle,
    'from': from,
    'season_type': seasonType,
    'width': width,
    'height': height,
    'rotate': rotate,
    'link': link,
    'bvid': bvid,
    'sort_index': sortIndex,
  };
}
