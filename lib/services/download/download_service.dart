import 'dart:async';
import 'dart:convert' show jsonDecode, jsonEncode;
import 'dart:io'
    show
        Directory,
        File,
        FileMode,
        FileSystemEntity,
        FileSystemException,
        Platform;
import 'dart:isolate' show Isolate;
import 'dart:math' as math;

import 'package:PiliPlus/common/constants.dart';
import 'package:PiliPlus/grpc/bilibili/community/service/dm/v1.pb.dart'
    show DanmakuElem, DmSegMobileReply;
import 'package:PiliPlus/grpc/dm.dart';
import 'package:PiliPlus/grpc/grpc_req.dart';
import 'package:PiliPlus/http/api.dart';
import 'package:PiliPlus/http/download.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/common/video/source_type.dart';
import 'package:PiliPlus/models/common/video/video_quality.dart';
import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';
import 'package:PiliPlus/models_new/download/bili_download_media_file_info.dart';
import 'package:PiliPlus/models_new/pgc/pgc_info_model/episode.dart' as pgc;
import 'package:PiliPlus/models_new/pgc/pgc_info_model/result.dart';
import 'package:PiliPlus/models_new/video/video_detail/data.dart';
import 'package:PiliPlus/models_new/video/video_detail/episode.dart' as ugc;
import 'package:PiliPlus/models_new/video/video_detail/page.dart';
import 'package:PiliPlus/services/event_log.dart';
import 'package:PiliPlus/services/subtitle_cache/subtitle_cache.dart';
import 'package:PiliPlus/services/asr/transcript_files.dart';
import 'package:PiliPlus/services/download/comment_files.dart';
import 'package:PiliPlus/services/download/download_extras.dart';
import 'package:PiliPlus/services/download/download_keepalive.dart';
import 'package:PiliPlus/services/download/download_manager.dart';
import 'package:PiliPlus/services/download/download_platform.dart';
import 'package:PiliPlus/services/download/download_platform_yt.dart';
import 'package:PiliPlus/services/download/download_progress.dart';
import 'package:PiliPlus/services/download/download_sync.dart';
import 'package:PiliPlus/services/download/download_transcripts.dart';
import 'package:PiliPlus/utils/atomic_text_file.dart';
import 'package:PiliPlus/utils/cache_manager.dart';
import 'package:PiliPlus/utils/danmaku_utils.dart';
import 'package:PiliPlus/utils/device_utils.dart';
import 'package:PiliPlus/utils/extension/file_ext.dart';
import 'package:PiliPlus/utils/extension/string_ext.dart';
import 'package:PiliPlus/utils/id_utils.dart';
import 'package:PiliPlus/utils/mp4_remux.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/permission_handler.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/wbi_sign.dart';
import 'package:collection/collection.dart' show IterableExtension;
import 'package:crypto/crypto.dart' show Digest;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleState, WidgetsBinding, WidgetsBindingObserver;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart' show ColorScheme, Widget;
import 'package:path/path.dart' as path;
import 'package:synchronized/synchronized.dart';

part 'download_platform_bili.dart';
part 'download_sync_run.dart';

// ref https://github.com/10miaomiao/bilimiao2/blob/master/bilimiao-download/src/main/java/cn/a10miaomiao/bilimiao/download/DownloadService.kt

/// What [DownloadService.addDownload] came to.
enum DownloadAddResult {
  /// written and queued
  added,

  /// listed, queued or being added already: nothing written
  present,

  /// the record could not be written: nothing queued, its leftovers removed
  failed,
}

class DownloadService extends GetxService with WidgetsBindingObserver {
  static const _entryFile = 'entry.json';

  /// The record of the platforms outside this library (design §2.2).
  static const _recordFile = 'entry.librepili.json';
  static const _indexFile = 'index.json';
  static const _maxDanmakuConcurrency = 4;

  /// Stream folder of [entry]. [BiliDownloadEntryInfo.typeTag] is nullable
  /// (an `entry.json` written by another client may have no `type_tag`) and
  /// `path.join` drops a null part, so joining it directly would give the
  /// entry folder itself — which is deleted recursively below.
  static String _streamDirPath(DownloadEntry entry) =>
      path.join(entry.entryDirPath, entry.streamTypeTag);

  final _lock = Lock();

  final flagNotifier = SetNotifier();
  final waitDownloadQueue = RxList<DownloadEntry>();
  final downloadList = <DownloadEntry>[];

  /// Entries whose video is complete (they are in [downloadList] too) while
  /// their extras — comments, subtitles, ... — are still being saved: they
  /// are listed as downloading until then.
  final extrasQueue = RxList<DownloadEntry>();

  bool isSavingExtras(DownloadEntry entry) =>
      extrasQueue.any((e) => e.key == entry.key);

  DownloadKey? _curKey;

  /// The key of the current download (its name from when it was a cid).
  DownloadKey? get curCid => _curKey;
  final curDownload = Rxn<DownloadEntry>();

  late final _bili = _BiliPlatform(this);

  /// What the platforms outside this library are given of the service
  /// (stage-2 plan §2.2).
  late final DownloadHost _host = _Host(this);

  /// Tests only: [_host].
  @visibleForTesting
  DownloadHost get hostForTest => _host;

  /// Tests only: whether a start holds [_lock] (AC3 variant b: the merge
  /// is not in it).
  @visibleForTesting
  bool get lockedForTest => _lock.locked;

  /// Tests only: the generation of the start under way ([DownloadHost]'s
  /// `gen`).
  @visibleForTesting
  int get startGenForTest => _startGen;

  late final _yt = YtDownloadPlatform(_host);

  /// The platforms, by [DownloadPlatform.id].
  late final Map<String, DownloadPlatform> _platforms = {
    _bili.id: _bili,
    _yt.id: _yt,
  };

  /// Tests only: a platform of the test's own (a fake one, to drive the
  /// service's steps and [DownloadHost] without a real platform).
  @visibleForTesting
  void addPlatformForTest(DownloadPlatform platform) =>
      _platforms[platform.id] = platform;

  /// The platform named [id]; null: none this build knows.
  DownloadPlatform? platformNamed(String id) => _platforms[id];

  /// What [entry]'s platform does its own way (design §3.1). Entries of a
  /// platform this build does not know never get into the list or the
  /// queue: this throwing is an assertion.
  DownloadPlatform platformOf(DownloadEntry entry) =>
      _platforms[entry.platform] ??
      (throw StateError('unknown download platform ${entry.platform}'));
  void _updateCurStatus(DownloadStatus status) {
    if (curDownload.value case final entry?) {
      entry.status = status;
      curDownload.refresh();
      entry.progress.statusChanged();
      if (status.isFailed) _retryLater(entry, status);
    }
  }

  /// LibrePili: a failed download is started again on its own (user
  /// 2026-10-23 「加一个自动重试下载失败的」), after these waits. Each start
  /// asks for a new play URL (an old one expires, a CDN host may be the
  /// trouble) and resumes from the bytes on disk; within one start the
  /// transfer itself already tries [DownloadManager]'s attempts.
  static const _retryWaits = [
    Duration(seconds: 10),
    Duration(seconds: 30),
    Duration(seconds: 90),
  ];

  /// Tests only: in place of [_retryWaits] (a test does not wait 10 s).
  @visibleForTesting
  static List<Duration>? retryWaitsForTest;

  /// Retries made per entry since its download last got anywhere: like the
  /// transfer's own budget, a retry that saved more bytes is not failing,
  /// and the count starts over.
  final _retries = <DownloadKey, int>{};

  /// Bytes on disk per entry when it last failed.
  final _retryBytes = <DownloadKey, int>{};

  /// Entries whose damaged streams were downloaded again: once per start by
  /// the user (the same damage again is not fixed by another 400 MB).
  final _redownloaded = <DownloadKey>{};

  void _forgetRetries(DownloadKey key) {
    _retries.remove(key);
    _retryBytes.remove(key);
    _redownloaded.remove(key);
    _lastFailure.remove(key);
  }

  /// What the last failure of each entry was ([DownloadPlatform.classify]),
  /// for [DownloadPlatform.beforeRetry]: written where a start or a
  /// transfer fails, taken (and so cleared) by [_retryLater]; a failure
  /// that wrote none (a merge's) retries with none.
  final _lastFailure = <DownloadKey, DownloadFailure>{};

  int _bytesOnDisk(DownloadEntry entry) {
    var bytes = 0;
    try {
      final dir = Directory(_streamDirPath(entry));
      if (!dir.existsSync()) return 0;
      for (final f in dir.listSync()) {
        if (f is File &&
            !f.path.endsWith('.json') &&
            !f.path.endsWith('.size')) {
          bytes += f.lengthSync();
        }
      }
    } catch (_) {}
    return bytes;
  }

  void _retryLater(DownloadEntry entry, DownloadStatus status) {
    final key = entry.key;
    // this failure's own, never an earlier one's
    final kind = _lastFailure.remove(key);
    // nothing this app can download: no retry, and the queue goes on —
    // off screen too (design §5)
    if (status == DownloadStatus.failNoFormat) {
      _gaveUp(entry, status, 'no format');
      return;
    }
    // off screen (Android): started again once the app is back, see
    // [_resumeFailedAway]
    if (_away) return;
    if (status == DownloadStatus.failMerge) {
      // only damaged streams that were removed are worth a start again; the
      // bytes it downloads anew are not progress against the budget below
      if (entry.downloadedBytes != 0 || !_redownloaded.add(key)) {
        _gaveUp(entry, status, 'merge');
        return;
      }
    } else {
      final bytes = _bytesOnDisk(entry);
      if (bytes > (_retryBytes[key] ?? -1)) _retries[key] = 0;
      _retryBytes[key] = bytes;
    }
    final retryWaits = retryWaitsForTest ?? _retryWaits;
    final made = _retries[key] ?? 0;
    if (made >= retryWaits.length) {
      _gaveUp(entry, status, '${retryWaits.length} retries');
      return;
    }
    _retries[key] = made + 1;
    final wait = retryWaits[made];
    EventLog.add(
      'download',
      '${entry.logLabel}: ${status.name} (${lastError ?? '-'}), '
          'again in ${wait.inSeconds} s (${made + 1}/${retryWaits.length})',
    );
    entry.status = DownloadStatus.retryWait;
    curDownload.refresh();
    entry.progress.statusChanged();
    platformOf(entry).beforeRetry(entry, kind);
    // a pause, a delete or another start meanwhile bumps the generation
    final gen = _startGen;
    Timer(wait, () {
      if (gen != _startGen ||
          curDownload.value?.key != key ||
          entry.status != DownloadStatus.retryWait) {
        return;
      }
      startDownload(entry, retry: true);
    });
  }

  /// No more retries: it stays failed for the user, and the queue goes on
  /// with the downloads waiting behind it.
  void _gaveUp(DownloadEntry entry, DownloadStatus status, String why) {
    EventLog.add(
      'download',
      '${entry.logLabel}: ${status.name} (${lastError ?? '-'}), '
          'no more retries ($why)',
    );
    _retries.remove(entry.key);
    _retryBytes.remove(entry.key);
    entry.gaveUp = true;
    final gen = _startGen;
    // after the failing start has unwound
    scheduleMicrotask(() {
      if (gen == _startGen && curDownload.value?.key == entry.key) {
        nextDownload();
      }
    });
  }

  DownloadTransfer? _downloadManager;
  DownloadTransfer? _audioDownloadManager;

  /// Bumped by every start, pause and delete: a start still fetching the
  /// danmaku or the play URL when it is paused or deleted has no managers
  /// to cancel yet, and must not go on writing and starting transfers once
  /// its awaits return.
  int _startGen = 0;

  late Future<void> _initialization;

  /// The download list read. Awaited by the download pages and the video
  /// page: the service is in use from then on ([_releaseExtras]).
  Future<void> get waitForInitialization {
    _releaseExtras();
    return _initialization;
  }

  /// Created at start-up by [startInBackground]: only the list, the
  /// transcripts and the subtitle hook run then. Extras an earlier run left
  /// unsaved need requests: they wait in [_heldExtras] until the download
  /// UI or a download action first uses the service, as before it was
  /// created at start-up.
  bool _holdExtras = false;
  final _heldExtras = <DownloadEntry>[];
  static bool _startingInBackground = false;

  /// For the app's start: the background transcription of finished
  /// downloads carries on after a restart, and a transcript made while
  /// watching is written beside the download, without waiting for a
  /// download page to create the service.
  static void startInBackground() {
    _startingInBackground = true;
    try {
      Get.find<DownloadService>();
    } finally {
      _startingInBackground = false;
    }
  }

  void _releaseExtras() {
    if (!_holdExtras) return;
    _holdExtras = false;
    final held = [..._heldExtras];
    _heldExtras.clear();
    held.forEach(_resumeExtras);
  }

  /// Finished downloads transcribed to their end in the background, and
  /// how far each has got.
  late final transcripts = DownloadTranscripts(
    entries: () => downloadList,
    save: _saveEntry,
    platformOf: platformOf,
  );

  @override
  void onInit() {
    super.onInit();
    _holdExtras = _startingInBackground;
    initDownloadList();
    SubtitleCache.onSaved = _keepTranscript;
    // the other parts of a video, whose comments its extras may copy
    DownloadExtras.siblingsOf = _siblingsOf;
    if (Platform.isAndroid) {
      WidgetsBinding.instance.addObserver(this);
      _keepAliveWorkers = [
        ever(curDownload, (_) => _syncKeepAlive()),
        ever(extrasQueue, (_) => _syncKeepAlive()),
      ];
    }
  }

  /// The listed downloads of [entry]'s video but [entry] (its other parts).
  Iterable<BiliDownloadEntryInfo> _siblingsOf(BiliDownloadEntryInfo entry) =>
      downloadList.whereType<BiliDownloadEntryInfo>().where(
        (e) => e.avid == entry.avid && e.key != entry.key,
      );

  @override
  void onClose() {
    if (SubtitleCache.onSaved == _keepTranscript) SubtitleCache.onSaved = null;
    if (DownloadExtras.siblingsOf == _siblingsOf) {
      DownloadExtras.siblingsOf = null;
    }
    transcripts.dispose();
    if (Platform.isAndroid) WidgetsBinding.instance.removeObserver(this);
    for (final worker in _keepAliveWorkers) {
      worker.dispose();
    }
    keepAlive.update(null, visible: !_away);
    for (final timer in _commentTimers.values) {
      timer.cancel();
    }
    _commentTimers.clear();
    super.onClose();
  }

  /// LibrePili (Android): the queue keeps the network with the app off
  /// screen (user 2026-10-19, D8 C; see [DownloadKeepAlive]). Its
  /// notification's 「暂停」 pauses the running download.
  late final keepAlive = DownloadKeepAlive(
    onPause: () {
      final entry = curDownload.value;
      // a merge cannot be paused (and the job is already gone): it finishes,
      // but the queue does not carry on after it
      if (entry != null && _mergingKeys.contains(entry.key)) {
        _pauseAfterMergeKey = entry.key;
      } else if (entry?.status.isDownloading ?? false) {
        cancelDownload(isDelete: false, downloadNext: false);
      }
    },
  );
  var _keepAliveWorkers = <Worker>[];

  /// The app is off screen (Android): a job cannot be had then, and a
  /// download the network failed meanwhile is started again on the return.
  bool _away = false;

  /// Downloads that failed for the network (or were refused, see
  /// [_noteFailure]) while [_away], and what the failure was.
  final _failedAway = <DownloadKey, DownloadFailure>{};

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        if (!_away) return;
        _away = false;
        keepAlive.resumed();
        _syncKeepAlive();
        _resumeFailedAway();
      case AppLifecycleState.hidden ||
          AppLifecycleState.paused ||
          AppLifecycleState.detached:
        _away = true;
      case AppLifecycleState.inactive:
        break;
    }
  }

  void _syncKeepAlive() => keepAlive.update(_keepAliveState, visible: !_away);

  @visibleForTesting
  DownloadKeepAliveState? get keepAliveStateForTest => _keepAliveState;

  /// What the job's notification shows; null while nothing downloads.
  DownloadKeepAliveState? get _keepAliveState {
    final entry = curDownload.value;
    if (entry != null && entry.status.isDownloading) {
      final progress = entry.progress;
      final received = progress.mediaReceived;
      final total = progress.mediaTotal;
      final size = total > 0
          ? '${CacheManager.formatSize(received)} / '
                '${CacheManager.formatSize(total)}'
          : CacheManager.formatSize(received);
      final more = waitDownloadQueue.where((e) => e.key != entry.key).length;
      return (
        title: entry.showTitle,
        text:
            '${entry.status.message} · $size'
            '${more > 0 ? ' · 还有 $more 个' : ''}',
        received: received,
        total: total,
      );
    }
    // comments, subtitles ... saved after a video: requests too
    if (!_holdExtras && extrasQueue.isNotEmpty) {
      return (
        title: extrasQueue.first.showTitle,
        text: DownloadStatus.savingExtras.message,
        received: 0,
        total: 0,
      );
    }
    return null;
  }

  /// A download stopped by the network while the app was off screen (no
  /// job to be had, or the system took it back): the queue stops on a
  /// failure and waits for the user, so it is started again once the app is
  /// back — once per return, not a retry loop: one that fails again with
  /// the app on screen stays failed (user 2026-10-19, D8 C).
  void _noteFailure(Object error, {bool playUrl = false}) {
    if (!_away) return;
    final entry = curDownload.value;
    if (entry == null) return;
    // the play URL's request gives no error to tell the network by
    final kind = playUrl
        ? DownloadFailure.network
        : platformOf(entry).classify(error);
    // a refusal (an address bound to the network left behind) and a
    // quality not on offer are worth the start again too
    if (!const {
      DownloadFailure.network,
      DownloadFailure.refused,
      DownloadFailure.qualityUnavailable,
    }.contains(kind)) {
      return;
    }
    _failedAway[entry.key] = kind;
  }

  void _resumeFailedAway() {
    if (_failedAway.isEmpty) return;
    final keys = {..._failedAway};
    _failedAway.clear();
    // started meanwhile (the user's tap, a notification)
    if (curDownload.value?.status.isDownloading ?? false) return;
    for (final entry in waitDownloadQueue) {
      if (keys.containsKey(entry.key) &&
          const {
            DownloadStatus.failDownload,
            DownloadStatus.failDownloadAudio,
            DownloadStatus.failPlayUrl,
            // retried three times on screen, after the return
            DownloadStatus.failQuality,
          }.contains(entry.status)) {
        EventLog.add(
          'download',
          '${entry.logLabel}: failed off screen (${entry.status.name}), '
              'started again',
        );
        platformOf(entry).beforeRetry(entry, keys[entry.key]);
        startDownload(entry);
        return;
      }
    }
  }

  /// The transcript of a part kept by the subtitle cache: how far it got,
  /// for the list, and — with the subtitles, when those are saved — written
  /// beside each finished download of that part (see [TranscriptFiles]).
  void _keepTranscript(SubtitleCacheEntry entry) {
    final id = entry.key.id;
    for (final download in downloadList) {
      if (!download.isCompleted ||
          platformOf(download).transcriptKey(download).id != id) {
        continue;
      }
      final merged = download.mergedPath;
      if (merged == null || !File(merged).existsSync()) continue;
      transcripts.kept(entry, download);
      if (Pref.dlSaveSubtitle) unawaited(TranscriptFiles.write(entry, merged));
    }
  }

  void initDownloadList() {
    _initialization = _readDownloadList();
  }

  /// The download folder changed: the running transfer (it writes into the
  /// old folder) is paused, and the list and queue are re-read from the new
  /// folder.
  void reloadDownloadList() {
    _releaseExtras();
    _initialization = () async {
      await _initialization;
      await cancelDownload(isDelete: false, downloadNext: false);
      // a merge still in progress completes its entry on its own
      if (!_mergingKeys.contains(_curKey)) {
        _curKey = null;
        curDownload.value = null;
      }
      await _readDownloadList();
      // the list page still shows entries of the old root until it reloads,
      // and the re-read queue is all "waiting": start it again (a merge left
      // running keeps its entry, it calls [nextDownload] when it is done)
      flagNotifier.refresh();
      if (curDownload.value == null) nextDownload();
    }();
  }

  /// Tests only: awaited before the list is read (holds
  /// [waitForInitialization]).
  @visibleForTesting
  static Future<void> Function()? readListGateForTest;

  /// An entry folder: it holds a record (stage-2 plan §3.2). [tmp]: a
  /// bilibili `entry.json.tmp` alone counts too — the list reads one, the
  /// guards that keep downloads apart from exports do not (as before).
  static bool isEntryDir(Directory dir, {required bool tmp}) {
    bool has(String name) => File(path.join(dir.path, name)).existsSync();
    return has(_entryFile) ||
        has(_recordFile) ||
        has('$_recordFile.tmp') ||
        (tmp && has('$_entryFile.tmp'));
  }

  /// Tests only: the last read of the transcripts beside the list (it runs
  /// in the background after the list is read, over [downloadList]).
  @visibleForTesting
  Future<void> knownReadForTest = Future<void>.value();

  /// The self-tests' (`--yt-list-delay`, stage-2 plan §5 AC14): the list
  /// read this much later, in any build; null in every other run.
  static Duration? selfTestListDelay;

  /// What the self-tests report of the service at a merge (stage-2 plan
  /// §5): the start's lock held, no transfer in either slot, the keep-alive
  /// notification's state.
  ({bool locked, bool noTransfer, DownloadKeepAliveState? keepAlive})
  get selfTestState => (
    locked: _lock.locked,
    noTransfer: _downloadManager == null && _audioDownloadManager == null,
    keepAlive: _keepAliveState,
  );

  /// The self-tests' (stage-2 plan §5 `failureKind`): each failure kind as
  /// it is noted (a retry takes the note away at once, so it is not read
  /// later); null in every other run.
  static void Function(DownloadEntry entry, DownloadFailure kind)?
  selfTestOnFailureKind;

  /// The self-tests' (AC-Q ④): a failure action's entry, its record saved,
  /// just before it is started again; null in every other run.
  static void Function(DownloadEntry entry)? selfTestBeforeRestart;

  Future<void> _readDownloadList() async {
    if (readListGateForTest case final gate?) await gate();
    if (selfTestListDelay case final wait?) await Future<void>.delayed(wait);
    downloadList.clear();
    waitDownloadQueue.clear();
    final downloadDir = Directory(await _getDownloadPath());
    await for (final dir in downloadDir.list()) {
      if (dir is Directory) {
        downloadList.addAll(await _readDownloadDirectory(dir));
      }
    }
    downloadList.sort((a, b) => b.timeUpdateStamp.compareTo(a.timeUpdateStamp));
    // the comments a wall kept out are to be asked for again (review 2 of
    // the YouTube extras, item 5): armed only now that their entries are
    // in the list, which is where a timer that fires looks for them
    // (review 3, P5)
    for (final entry in downloadList) {
      if (!entry.extrasPending &&
          platformOf(entry).commentsRetryAt(entry) != null) {
        _resumeExtras(entry);
      }
    }
    // how far the transcripts beside them got, then the ones still to do
    unawaited(
      (knownReadForTest = transcripts.readKnown()).whenComplete(
        transcripts.kick,
      ),
    );
  }

  @pragma('vm:notify-debugger-on-exception')
  Future<List<DownloadEntry>> _readDownloadDirectory(
    Directory pageDir,
  ) async {
    final result = <DownloadEntry>[];

    if (!pageDir.existsSync()) {
      return result;
    }

    // one folder that cannot be listed (permissions, a broken link) must
    // not hide the downloads in the folders after it
    try {
      await for (final entryDir in pageDir.list()) {
        if (entryDir is Directory && isEntryDir(entryDir, tmp: true)) {
          // bilibili's entry.json first (as before); else the record of a
          // platform outside this library, which names its platform
          final bili =
              File(path.join(entryDir.path, _entryFile)).existsSync() ||
              File(path.join(entryDir.path, '$_entryFile.tmp')).existsSync();
          final recordName = bili ? _entryFile : _recordFile;
          final entryFile = File(path.join(entryDir.path, recordName));
          final tmpFile = File('${entryFile.path}.tmp');
          try {
            // a write interrupted before the rename leaves the previous
            // (complete) record in place; only a file torn by an older
            // build needs the .tmp copy
            String entryJson;
            try {
              entryJson = await entryFile.readAsString();
              jsonDecode(entryJson);
            } catch (_) {
              entryJson = await tmpFile.readAsString();
            }
            final json = jsonDecode(entryJson) as Map<String, dynamic>;
            final DownloadPlatform platform;
            if (bili) {
              platform = _bili;
            } else if (platformNamed('${json['platform']}') case final named?) {
              platform = named;
            } else {
              // a platform of a later build: left out, its files stay
              lastError =
                  'unknown platform ${json['platform']} (${entryDir.path})';
              debugPrint('skipped download entry: $lastError');
              continue;
            }
            final entry = platform.parse(json)
              ..pageDirPath = pageDir.path
              ..entryDirPath = entryDir.path;
            if (entry.isCompleted) {
              result.add(entry);
              // the app closed while they were being saved (the comments a
              // wall kept out: once the whole list is read, below)
              if (entry.extrasPending) _resumeExtras(entry);
            } else {
              final (:video, :audio, mediaGuess: _, expectAudio: _) = platform
                  .initialBytes(entry);
              entry.progress
                ..planExtras(platform.extrasPlan())
                ..video(video.$1, video.$2);
              if (audio != null) entry.progress.audio(audio.$1, audio.$2);
              waitDownloadQueue.add(entry..status = DownloadStatus.wait);
            }
          } catch (e) {
            // a record this build cannot read: left out of the list, its
            // files stay on disk
            lastError = '$recordName (${entryDir.path}): $e';
            debugPrint('skipped download entry: $lastError');
          }
        }
      }
    } catch (e) {
      lastError = 'download folder (${pageDir.path}): $e';
      debugPrint('skipped download folder: $lastError');
    }
    if (readDirectoryGateForTest case final gate?) await gate(pageDir);
    return result;
  }

  /// Tests only: awaited as each folder of the list is read, its entries
  /// not yet in [downloadList] (a slow read).
  @visibleForTesting
  static Future<void> Function(Directory pageDir)? readDirectoryGateForTest;

  /// [ugcSeason]: the 合集 the video is in, with its place there
  /// (feature-logs/download-sync design §3.1); the extras' intro step
  /// corrects it by the video's own answer.
  void downloadVideo(
    Part page,
    VideoDetailData? videoDetail,
    ugc.EpisodeItem? videoArc,
    VideoQuality videoQuality, {
    UgcSeasonRecord? ugcSeason,
  }) {
    _releaseExtras();
    final cid = page.cid!;
    if (downloadList.indexWhere(
          (e) => e is BiliDownloadEntryInfo && e.cid == cid,
        ) !=
        -1) {
      return;
    }
    if (waitDownloadQueue.indexWhere(
          (e) => e is BiliDownloadEntryInfo && e.cid == cid,
        ) !=
        -1) {
      return;
    }
    final pageData = PageInfo(
      cid: cid,
      page: page.page!,
      from: page.from,
      part: page.part,
      vid: page.vid,
      hasAlias: false,
      tid: 0,
      width: 0,
      height: 0,
      rotate: 0,
      downloadTitle: '视频已缓存完成',
      downloadSubtitle: videoDetail?.title ?? videoArc!.title,
    );
    final currentTime = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final entry = BiliDownloadEntryInfo(
      mediaType: 2,
      hasDashAudio: false,
      isCompleted: false,
      totalBytes: 0,
      downloadedBytes: 0,
      title: videoDetail?.title ?? videoArc!.title!,
      typeTag: videoQuality.code.toString(),
      cover: (videoDetail?.pic ?? videoArc!.cover!).http2https,
      preferedVideoQuality: videoQuality.code,
      qualityPithyDescription: videoQuality.desc,
      guessedTotalBytes: 0,
      totalTimeMilli: (page.duration ?? 0) * 1000,
      danmakuCount:
          videoDetail?.stat?.danmaku ?? videoArc?.arc?.stat?.danmaku ?? 0,
      timeUpdateStamp: currentTime,
      timeCreateStamp: currentTime,
      canPlayInAdvance: true,
      interruptTransformTempFile: false,
      avid: videoDetail?.aid ?? videoArc!.aid!,
      spid: 0,
      seasonId: null,
      ep: null,
      source: null,
      bvid: videoDetail?.bvid ?? videoArc!.bvid!,
      ownerId: videoDetail?.owner?.mid ?? videoArc?.arc?.author?.mid,
      ownerName: videoDetail?.owner?.name ?? videoArc?.arc?.author?.name,
      pageData: pageData,
      ugcSeason: ugcSeason,
    );
    _createDownload(entry);
  }

  void downloadBangumi(
    int index,
    PgcInfoModel pgcItem,
    pgc.EpisodeItem episode,
    VideoQuality quality,
  ) {
    _releaseExtras();
    final cid = episode.cid!;
    if (downloadList.indexWhere(
          (e) => e is BiliDownloadEntryInfo && e.cid == cid,
        ) !=
        -1) {
      return;
    }
    if (waitDownloadQueue.indexWhere(
          (e) => e is BiliDownloadEntryInfo && e.cid == cid,
        ) !=
        -1) {
      return;
    }
    final currentTime = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final source = SourceInfo(
      avId: episode.aid!,
      cid: cid,
    );
    final ep = EpInfo(
      avId: source.avId,
      page: index,
      danmaku: source.cid,
      cover: episode.cover!.http2https,
      episodeId: episode.id!,
      index: episode.title!,
      indexTitle: episode.longTitle ?? '',
      showTitle: episode.showTitle,
      from: episode.from ?? 'bangumi',
      seasonType: pgcItem.type ?? (episode.from == 'pugv' ? -1 : 0),
      width: 0,
      height: 0,
      rotate: 0,
      link: episode.link ?? '',
      bvid: episode.bvid ?? IdUtils.av2bv(source.avId),
      sortIndex: index,
    );
    final entry = BiliDownloadEntryInfo(
      mediaType: 2,
      hasDashAudio: false,
      isCompleted: false,
      totalBytes: 0,
      downloadedBytes: 0,
      title: pgcItem.seasonTitle ?? pgcItem.title ?? '',
      typeTag: quality.code.toString(),
      cover: episode.cover!.http2https,
      preferedVideoQuality: quality.code,
      qualityPithyDescription: quality.desc,
      guessedTotalBytes: 0,
      totalTimeMilli:
          (episode.duration ?? 0) *
          (episode.from == 'pugv' ? 1000 : 1), // pgc millisec,, pugv sec
      danmakuCount: pgcItem.stat?.danmaku ?? 0,
      timeUpdateStamp: currentTime,
      timeCreateStamp: currentTime,
      canPlayInAdvance: true,
      interruptTransformTempFile: false,
      spid: 0,
      seasonId: pgcItem.seasonId!.toString(),
      bvid: episode.bvid ?? IdUtils.av2bv(source.avId),
      avid: source.avId,
      ep: ep,
      source: source,
      ownerId: pgcItem.upInfo?.mid,
      ownerName: pgcItem.upInfo?.uname,
      pageData: null,
    );
    _createDownload(entry);
  }

  /// One key per entry folder as the file system sees it: Windows and
  /// macOS do not tell `yt_dQw4w9WgXcQ` from `yt_dQw4w9WgXcq`, so neither
  /// do the saves and [addDownload]'s reservations (review 2bc).
  static String _folderKey(String entryDirPath) =>
      path.normalize(entryDirPath).toLowerCase();

  /// Entry folders [_createDownload] is making, until their records are
  /// written ([_folderKey]s): their page folder stays (review 5 item 6).
  final _creatingDirs = <String>{};

  /// Entry folders [addDownload] is writing (between its checks and the
  /// queue), by [_folderKey].
  final _adding = <String>{};

  /// [addDownload] is writing the record in [entryDirPath] (or one whose
  /// name differs only in case): a second new download of it waits for
  /// that, it does not read the half-written record.
  bool isAdding(String entryDirPath) =>
      _adding.contains(_folderKey(entryDirPath));

  /// A new download of a platform outside this library (stage-2 plan §2.5;
  /// the YouTube panel's): its folder made and its record saved, then
  /// queued as [_createDownload] does.
  ///
  /// [DownloadAddResult.present]: listed, queued or being added already
  /// (its key, or its folder in any letter case) — nothing is written.
  /// [DownloadAddResult.failed]: the record could not be written; what
  /// this call wrote is removed again (the record's `.tmp`, and the
  /// folders it made when they are left empty) and nothing is queued.
  Future<DownloadAddResult> addDownload(DownloadEntry entry) async {
    _releaseExtras();
    final key = entry.key;
    final folder = _folderKey(entry.entryDirPath);
    if (_adding.contains(folder) ||
        downloadList.any((e) => e.key == key) ||
        waitDownloadQueue.any((e) => e.key == key)) {
      return DownloadAddResult.present;
    }
    _adding.add(folder);
    final entryDir = Directory(entry.entryDirPath);
    final pageDir = Directory(entry.pageDirPath);
    final madeEntryDir = !entryDir.existsSync();
    final madePageDir = !pageDir.existsSync();
    try {
      await entryDir.create(recursive: true);
      await _saveEntry(entry);
    } catch (e) {
      EventLog.add('download', '${entry.logLabel}: not added: $e');
      final record = path.join(
        entry.entryDirPath,
        platformOf(entry).recordFile,
      );
      await File('$record.tmp').tryDel();
      await File(record).tryDel();
      if (madeEntryDir &&
          entryDir.existsSync() &&
          entryDir.listSync().isEmpty) {
        await entryDir.tryDel();
      }
      if (madePageDir && pageDir.existsSync() && pageDir.listSync().isEmpty) {
        await pageDir.tryDel();
      }
      return DownloadAddResult.failed;
    } finally {
      _adding.remove(folder);
    }
    entry.status = DownloadStatus.wait;
    waitDownloadQueue.add(entry);
    _syncUncancel(key);
    if (curDownload.value?.status.isDownloading != true) {
      startDownload(entry);
    }
    return DownloadAddResult.added;
  }

  /// A platform's action on a failed entry ([DownloadPlatform.
  /// failureAction], the 720p button, stage-2 plan §4.2): [action] changes
  /// the entry, its record is saved, then it is started again. True:
  /// started. False: not saved — the entry put back as it was, so memory
  /// and the record agree. Null, nothing done: the action no longer applies
  /// (a button drawn before the entry changed), the entry is not the
  /// service's (the same object queued or listed, its folder there), a tap
  /// before this one is still under way, or the entry was deleted while it
  /// saved (review 2f: a delete drops the action; it is never started, so it
  /// neither stops another download nor makes the deleted folders again).
  Future<bool?> takeFailureAction(
    DownloadEntry entry,
    DownloadFailureAction action,
  ) async {
    final key = entry.key;
    if (platformOf(entry).failureAction(entry) == null ||
        !_holds(entry) ||
        _takingAction.containsKey(key)) {
      return null;
    }
    final token = _takingAction[key] = Object();
    bool current() => identical(_takingAction[key], token) && _holds(entry);
    try {
      final undo = action.apply(entry);
      try {
        await _saveEntry(entry, valid: current);
      } catch (e) {
        EventLog.add('download', '${entry.logLabel}: not restarted: $e');
        undo();
        return false;
      }
      if (!current()) {
        undo();
        return null;
      }
      selfTestBeforeRestart?.call(entry);
      await startDownload(entry);
      return true;
    } finally {
      if (identical(_takingAction[key], token)) _takingAction.remove(key);
    }
  }

  /// The downloads whose failure action is being taken, each with its own
  /// token (a delete removes it).
  final _takingAction = <DownloadKey, Object>{};

  /// [entry] is still the service's: the same object queued or listed, and
  /// its folder there.
  bool _holds(DownloadEntry entry) =>
      (waitDownloadQueue.any((e) => identical(e, entry)) ||
          downloadList.any((e) => identical(e, entry))) &&
      Directory(entry.entryDirPath).existsSync();

  /// [entry]'s record saved as it is now (a page changed it: the 720p
  /// button, stage-2 plan §4.2), then started again. False: the record
  /// could not be written; not started (the record on disk is the one
  /// before).
  Future<bool> restartWith(DownloadEntry entry) async {
    try {
      await _saveEntry(entry);
    } catch (e) {
      EventLog.add('download', '${entry.logLabel}: not restarted: $e');
      return false;
    }
    // deleted while it saved: not the service's to start (review 2f)
    if (!_holds(entry)) return false;
    await startDownload(entry);
    return true;
  }

  Future<void> _createDownload(BiliDownloadEntryInfo entry) async {
    final entryDir = await _getDownloadEntryDir(entry);
    try {
      await DownloadService.createGateForTest?.call();
      final entryJsonFile = File(path.join(entryDir.path, _entryFile));
      // a record already there (another client's): its own keys stay
      // (review 2 item 6)
      await entryJsonFile.writeAsString(
        jsonEncode(entry.toJsonOver(_BiliPlatform.readRecord(entryJsonFile))),
      );
    } finally {
      _creatingDirs.remove(_folderKey(entryDir.path));
    }
    _syncUncancel(entry.key);
    entry
      ..pageDirPath = entryDir.parent.path
      ..entryDirPath = entryDir.path
      ..status = DownloadStatus.wait;
    waitDownloadQueue.add(entry);
    if (curDownload.value?.status.isDownloading != true) {
      startDownload(entry);
    }
  }

  Future<Directory> _getDownloadEntryDir(BiliDownloadEntryInfo entry) async {
    late final String dirName;
    late final String pageDirName;
    if (entry.ep case final ep?) {
      dirName = 's_${entry.seasonId}';
      pageDirName = ep.episodeId.toString();
    } else if (entry.pageData case final page?) {
      dirName = entry.avid.toString();
      pageDirName = 'c_${page.cid}';
    }
    final root = await _getDownloadPath();
    // an export made before exports avoided internal names (e.g. a title
    // "114514") may already occupy this video's page folder: move it aside
    // so the download is not created inside it (and deleting the download
    // cannot take the export with it)
    final page = Directory(path.join(root, dirName));
    if (page.existsSync() &&
        _isOldExport(page) &&
        // already holds downloads (made before this guard): leave it, the
        // deletion guard keeps the export's files
        !page.listSync().any(
          (e) => e is Directory && isEntryDir(e, tmp: false),
        )) {
      var aside = exportFolderName(dirName);
      for (var i = 2; Directory(path.join(root, aside)).existsSync(); i++) {
        aside = '${exportFolderName(dirName)} ($i)';
      }
      final moved = path.join(root, aside);
      try {
        await page.rename(moved);
        // the download that exported it still points at the old place (a
        // copy: the saves wait, the list can change meanwhile, review 5
        // item 4)
        for (final e in [...downloadList]) {
          if (e.mergedPath case final merged?
              when path.isWithin(page.path, merged)) {
            e.mergedPath = path.join(
              moved,
              path.relative(merged, from: page.path),
            );
            await _saveEntry(e);
          }
        }
      } on FileSystemException catch (e) {
        // e.g. Windows: a file in it is open (the export is playing). The
        // download goes inside it then; the deletion guards on both sides
        // keep the export's files and the download apart.
        if (kDebugMode) debugPrint('cannot move export aside: $e');
      }
    }
    final pageDir = Directory(path.join(root, dirName, pageDirName));
    // in use from now until its record is written ([_createDownload]): a
    // delete meanwhile keeps the page folder (review 5 item 6)
    final key = _folderKey(pageDir.path);
    _creatingDirs.add(key);
    try {
      if (!pageDir.existsSync()) {
        await pageDir.create(recursive: true);
      }
    } catch (_) {
      _creatingDirs.remove(key);
      rethrow;
    }
    return pageDir;
  }

  static Future<String> _getDownloadPath() async {
    final dir = Directory(downloadPath);
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir.path;
  }

  /// [retry]: started again by [_retryLater]; any other start is the
  /// user's (or the queue's) and its retries count from nothing.
  Future<void> startDownload(
    DownloadEntry entry, {
    bool retry = false,
  }) {
    _releaseExtras();
    if (!retry) _forgetRetries(entry.key);
    entry.gaveUp = false;
    // already finished downloading; the merge completes it
    if (_mergingKeys.contains(entry.key)) return Future.value();
    final gen = ++_startGen;
    return _lock.synchronized(() async {
      // paused, deleted or started again while waiting for the lock
      if (gen != _startGen) return;
      await _downloadManager?.cancel(isDelete: false);
      await _audioDownloadManager?.cancel(isDelete: false);
      _downloadManager = null;
      _audioDownloadManager = null;
      if (curDownload.value case final curEntry?) {
        if (curEntry.status.isDownloading) {
          curEntry.status = DownloadStatus.pause;
        }
      }

      _curKey = entry.key;
      curDownload.value = entry;
      waitDownloadQueue.refresh();
      await _startDownload(entry, gen);
    });
  }

  Future<bool> downloadDanmaku({
    required BiliDownloadEntryInfo entry,
    bool isUpdate = false,
  }) async {
    _releaseExtras();
    final cid = entry.pageData?.cid ?? entry.source?.cid;
    if (cid == null) {
      return false;
    }
    final danmakuFile = File(
      path.join(entry.entryDirPath, PathUtils.danmakuName),
    );
    if (isUpdate || !danmakuFile.existsSync()) {
      final gen = _startGen;
      try {
        if (!isUpdate) {
          _updateCurStatus(DownloadStatus.getDanmaku);
        }
        final danmaku = await _fetchDanmaku(
          entry,
          reported: isUpdate
              ? null
              : (round, rounds) {
                  entry.progress.danmaku(round, rounds);
                  curDownload.refresh();
                },
        );
        // whole or not at all: a sync rewrites it under a playing (or later
        // killed) app, and a torn file would lose the old danmaku
        await writeBytesAtomic(danmakuFile, danmaku.writeToBuffer());

        return true;
      } catch (e) {
        // not over the pause of a start that was fetching it
        if (!isUpdate && gen == _startGen) {
          _updateCurStatus(DownloadStatus.failDanmaku);
        }
        if (kDebugMode) (toastForTest ?? SmartDialog.showToast)(e.toString());
        return false;
      }
    }
    return true;
  }

  /// All of [entry]'s danmaku segments: the first alone, then the rest a
  /// few at a time; [reported] is told each round. A segment that fails
  /// throws ([stopAtWall], a sync's: a wall as [SyncWall]). [beforeRequest]
  /// (a sync's, review 1 item 5): the segments one at a time instead, it
  /// awaited before each request (the sync's pause, and its cancel check).
  Future<DmSegMobileReply> _fetchDanmaku(
    BiliDownloadEntryInfo entry, {
    void Function(int round, int rounds)? reported,
    bool stopAtWall = false,
    Future<void> Function()? beforeRequest,
  }) async {
    final cid = entry.cid;
    // unknown duration: at least the first segment
    final seg = math.max((entry.totalTimeMilli / DmUtils.segLength).ceil(), 1);
    DmSegMobileReply data(LoadingState<DmSegMobileReply> res) {
      if (stopAtWall) SyncWall.check(res);
      return res.data;
    }

    if (beforeRequest != null) {
      DmSegMobileReply? danmaku;
      for (var index = 1; index <= seg; index++) {
        await beforeRequest();
        final reply = data(
          await DmGrpc.dmSegMobile(cid: cid, segmentIndex: index),
        );
        if (danmaku == null) {
          danmaku = reply;
        } else {
          danmaku.elems.addAll(reply.elems);
        }
        reported?.call(index, seg);
      }
      return danmaku!;
    }
    final rounds = 1 + ((seg - 1) / _maxDanmakuConcurrency).ceil();
    var round = 0;
    reported?.call(round, rounds);
    final danmaku = data(await DmGrpc.dmSegMobile(cid: cid, segmentIndex: 1));
    round++;
    reported?.call(round, rounds);
    for (var start = 2; start <= seg; start += _maxDanmakuConcurrency) {
      final end = start + _maxDanmakuConcurrency - 1;
      final responses = await Future.wait([
        for (var index = start; index <= seg && index <= end; index++)
          DmGrpc.dmSegMobile(cid: cid, segmentIndex: index),
      ]);
      for (final response in responses) {
        danmaku.elems.addAll(data(response).elems);
      }
      responses.clear();
      round++;
      reported?.call(round, rounds);
    }
    return danmaku;
  }

  /// The action's name in the menus and the toolbar's tooltip (user
  /// 2026-11-22 D1; the toolbar shows [syncShortLabel]).
  static const syncLabel = '同步弹幕和评论';
  static const syncShortLabel = '同步';

  /// Where the syncs stand (feature-logs/download-sync design §6, D3).
  final syncState = Rx<SyncState>(SyncState());

  /// Deleted while a sync runs: nothing more written for them.
  final _syncCancelled = <DownloadKey>{};

  /// The video a sync is doing now, and its job.
  DownloadKey? _syncCurrentKey;
  Future<void>? _syncCurrentJob;

  /// Sync runs queued or running (review 1 item 10: a delete is honoured
  /// from the queueing to the end, pauses included).
  int _syncRuns = 0;

  /// How many risk-control walls the runs have met: a run queued before a
  /// wall is dropped (review 1 item 10), one queued after it runs (review
  /// 3 item 10).
  int _syncWallGen = 0;

  /// The comments a sync has merged since the runs began, by aid, and the
  /// parts that got them (review 2 item 17, review 3 item 6): another part
  /// of the video, listed meanwhile or not written then, gets them without
  /// another fetch. Only a fetch and merge that succeeded is kept; cleared
  /// when no run is left.
  final _syncedComments = <int, _SyncedComments>{};

  /// The aid of each key a run has queued since the runs began: whether a
  /// part of a video is still queued (review 4 item 5).
  final _syncAidOf = <DownloadKey, int>{};

  /// The run each queued key belongs to: a run's cleanup takes only its own
  /// (review 5 item 3).
  final _syncQueuedBy = <DownloadKey, Object>{};

  /// How often each key was cancelled (deleted) since the runs began: a
  /// download of it again clears the cancel only if none came since
  /// (review 5 item 7).
  final _syncCancelGen = <DownloadKey, int>{};

  /// When a sync's last video ended (its last request), whichever run: the
  /// next waits [DownloadSync.pauseBetween] from it (review 5 item 5).
  DateTime? _syncLastRequestAt;

  /// A new download of [key] (deleted while runs went on): synced again
  /// once it is listed, no longer passed over as deleted (review 5 item
  /// 7) — once nothing of the deleted one is being written or synced.
  void _syncUncancel(DownloadKey key) {
    if (!_syncCancelled.contains(key)) return;
    final gen = _syncCancelGen[key] ?? 0;
    Future.wait([
      ?_syncPartWrites[key],
      if (_syncCurrentKey == key) ?_syncCurrentJob,
    ]).then((_) {
      if ((_syncCancelGen[key] ?? 0) == gen) _syncCancelled.remove(key);
    });
  }

  /// Tests only: waited for before each copy a sync reads its comments
  /// back from (review 5 item 4: the list changed meanwhile).
  @visibleForTesting
  static Future<void> Function()? syncReadBackGateForTest;

  /// Tests only: whether a sync holds [avid]'s merged comments in memory
  /// now (they are let go once no part of it is queued).
  @visibleForTesting
  bool syncCommentsHeldForTest(int avid) =>
      _syncedComments[avid]?.comments != null;

  /// A sync writing into a part's folders now, by the part (review 1 item
  /// 8: a delete of that part waits for it).
  final _syncPartWrites = <DownloadKey, Future<void>>{};

  /// Tests only: awaited before a sync writes into a part's folders.
  @visibleForTesting
  static Future<void> Function(DownloadEntry part)? syncPartWriteGateForTest;

  /// 「同步弹幕和评论」 of [entries] (design §6): bilibili's complete ones
  /// listed, one after another after what the extras' chain holds; the
  /// returned future is the end of the run.
  Future<void> syncEntries(Iterable<DownloadEntry> entries) {
    _releaseExtras();
    return _sync(entries);
  }

  /// What a sync asks bilibili for, as it does it (the self-test counts
  /// its requests around it).
  SyncNetwork get syncNetwork => _BiliSyncNetwork(this);

  /// Tests and the self-test only: in place of what a sync asks bilibili
  /// for.
  static SyncNetwork? syncNetworkForTest;

  /// Tests only: the sync's pauses (between videos, between requests).
  @visibleForTesting
  static ({Duration between, Duration requests})? syncPausesForTest;

  /// A start, in the platform's steps (stage-2 plan §2.3). [gen] is
  /// checked after each step that awaits: a pause, a delete or another
  /// start meanwhile has bumped it, and what the step brought is dropped —
  /// nothing written, no transfer started.
  Future<void> _startDownload(DownloadEntry entry, int gen) async {
    final platform = platformOf(entry);
    final (:video, :audio, :mediaGuess, :expectAudio) = platform.initialBytes(
      entry,
    );
    entry.progress.restart();
    // a platform that reports both streams apart (YouTube): the video's
    // counters are its own, not the two streams' sum a run before left
    // (design §2.3 p4#4); bilibili's video stream carries both
    if (audio != null) entry.progress.restartVideo();
    entry.progress
      ..planExtras(platform.extrasPlan())
      // until the play URL tells: about 2 Mbps
      ..mediaGuess = entry.totalTimeMilli * 250
      ..video(video.$1, video.$2);
    if (audio != null) entry.progress.audio(audio.$1, audio.$2);
    try {
      // the danmaku (bilibili) is optional: a failed fetch must not block
      // the video (it can be fetched again later with "update danmaku")
      await platform.prepare(entry, (
        status: (status) {
          if (gen == _startGen) _updateCurStatus(status);
        },
        progress: (done, total) {
          if (gen != _startGen) return;
          entry.progress.danmaku(done, total);
          curDownload.refresh();
        },
      ));
      if (gen != _startGen) return;

      _updateCurStatus(DownloadStatus.getPlayUrl);

      final DownloadPlan? plan;
      if (platform.streamsComplete(entry)) {
        // nothing to fetch: no play URL, no cover (design §2.3)
        plan = null;
        if (mediaGuess != null) entry.progress.mediaGuess = mediaGuess;
        if (expectAudio != null) entry.progress.expectAudio = expectAudio;
      } else {
        plan = await platform.resolve(entry);
        if (gen != _startGen) return;

        // the stream is picked again on every start (codec / login /
        // quality settings may have changed). Each stream has its own
        // folder, so another one never resumes this one's bytes; an old
        // folder is kept until this download completes
        // ([_delStaleStreamDirs]) instead of being dropped here — leaving
        // login mode re-resolves to a lower quality and that used to throw
        // away a nearly finished transfer
        final streamDir = Directory(
          path.join(entry.entryDirPath, plan.streamTag),
        );
        final newKey = platform.streamKey(plan);
        if (newKey != null && streamDir.existsSync()) {
          String? oldKey;
          try {
            oldKey = await platform.readStreamKey(entry);
          } catch (_) {}
          // an unreadable / missing identity says nothing about the bytes
          // on disk: they are kept and re-verified by the transfer
          if (oldKey != null && oldKey != newKey) {
            await streamDir.tryDel(recursive: true);
          }
        }
        if (gen != _startGen) return;
        if (!streamDir.existsSync()) {
          await streamDir.create(recursive: true);
        }

        await Future.wait([
          platform.writeStreamKey(entry, plan),
          platform.cover(entry),
        ]);

        if (gen != _startGen) {
          // deleted meanwhile: what was written here (the cover's download
          // creates its folder) would be left behind as an orphan
          if (!platform.hasRecord(entry)) {
            await Directory(entry.entryDirPath).tryDel(recursive: true);
          }
          return;
        }
        if (curDownload.value?.key != entry.key) {
          return;
        }

        if (plan.mediaGuess case final guess?) {
          entry.progress.mediaGuess = guess;
        }
        entry.progress.expectAudio = plan.expectAudio;
      }

      await platform.transport(entry, plan, gen);
    } catch (e) {
      if (gen == _startGen) {
        final kind = platform.classify(e);
        // a platform's own words for it (bilibili's resolve throws none:
        // its retry line says `-` as it always did)
        if (e is DownloadResolveFailure) lastError = e.message;
        _lastFailure[entry.key] = kind;
        selfTestOnFailureKind?.call(entry, kind);
        _noteFailure(e, playUrl: platform.playUrlFailuresAreNetwork);
        _updateCurStatus(switch (kind) {
          // (bilibili's classify gives neither)
          DownloadFailure.noFormat => DownloadStatus.failNoFormat,
          DownloadFailure.qualityUnavailable => DownloadStatus.failQuality,
          _ => DownloadStatus.failPlayUrl,
        });
      }
      if (kDebugMode) {
        debugPrint('get download url error: $e');
      }
    }
  }

  /// `entry.json` saves in flight, per entry folder.
  final _entrySaves = <String, Future<void>>{};

  /// Saves `entry.json`. Most call sites do not await this (a size change,
  /// a pause, the completion point), and two of them overlapping would
  /// write and rename the same `entry.json.tmp` at once — exactly the torn
  /// file the tmp+rename is there to prevent. Saves for one folder are
  /// therefore chained: they run one after another, each serialising the
  /// entry when its turn comes (so the last one writes the newest state,
  /// nothing is lost), and the returned future completes once this call's
  /// state is on disk.
  ///
  /// [valid] (a save through [DownloadHost.save]): asked again when this
  /// save's turn comes; false drops it then.
  Future<void> _saveEntry(DownloadEntry entry, {bool Function()? valid}) {
    // one chain per folder as the file system sees it (letter case)
    final dir = _folderKey(entry.entryDirPath);
    final save = (_entrySaves[dir] ?? Future<void>.value()).then(
      (_) => valid == null || valid()
          ? platformOf(entry).save(entry)
          : Future<void>.value(),
    );
    // a failed save must not stall the ones behind it
    final chained = _entrySaves[dir] = save.catchError((Object e) {
      EventLog.add('download', 'entry record not saved: $e');
    });
    chained.whenComplete(() {
      if (identical(_entrySaves[dir], chained)) _entrySaves.remove(dir);
    });
    return save;
  }

  /// Until the saves of [entry]'s record under way are on disk: a delete
  /// waits for them, or on Windows the folder stays (a file being written
  /// cannot be removed, and the delete's error is swallowed by `tryDel`).
  Future<void> _savesDone(DownloadEntry entry) =>
      _entrySaves[_folderKey(entry.entryDirPath)] ?? Future<void>.value();

  /// Tests only: [_getDownloadEntryDir] (bilibili's folder, an old export
  /// in its way moved aside).
  @visibleForTesting
  Future<Directory> entryDirForTest(BiliDownloadEntryInfo entry) async {
    final dir = await _getDownloadEntryDir(entry);
    _creatingDirs.remove(_folderKey(dir.path));
    return dir;
  }

  /// Tests only: [_createDownload], as a download from the video page
  /// makes one.
  @visibleForTesting
  Future<void> createDownloadForTest(BiliDownloadEntryInfo entry) =>
      _createDownload(entry);

  /// Tests only: waited for between [_createDownload]'s folder and its
  /// record (a delete then sees the folder still empty).
  @visibleForTesting
  static Future<void> Function()? createGateForTest;

  /// Tests only: an entry saved the way the downloads save it.
  @visibleForTesting
  Future<void> saveEntryForTest(DownloadEntry entry) => _saveEntry(entry);

  void _onReceive(int progress, int total) {
    if (curDownload.value case final entry?) {
      // the size is known from the response headers, also when the transfer
      // resumed at an offset; an unknown size (-1) is never recorded
      if (total > 0 && entry.totalBytes != total) {
        _saveEntry(entry..totalBytes = total);
      }
      entry
        ..downloadedBytes = progress
        ..status = DownloadStatus.downloading
        ..progress.video(progress, total);
      curDownload.refresh();
    }
  }

  void _onAudioReceive(int progress, int total) {
    if (curDownload.value case final entry?) {
      entry.progress.audio(progress, total);
      curDownload.refresh();
    }
  }

  /// Last download error (diagnostics: self test, logs).
  String? lastError;

  /// [_lastFailure] of the current download: a transfer of it failed so.
  void _noteLastFailure(Object error) {
    if (curDownload.value case final entry?) {
      final kind = _lastFailure[entry.key] = platformOf(entry).classify(error);
      selfTestOnFailureKind?.call(entry, kind);
    }
  }

  void _onDone([Object? error]) {
    if (error != null) {
      lastError = 'video: $error';
      debugPrint('download failed: $lastError');
    }
    if (error != null) {
      _noteLastFailure(error);
      _noteFailure(error);
      // the entry has failed: stop the audio stream too (its bytes are kept
      // for the resume), instead of letting it download and retry on its own
      _audioDownloadManager?.cancel(isDelete: false);
      _updateCurStatus(_downloadManager?.status ?? DownloadStatus.pause);
      return;
    }
    curDownload.value?.progress.videoDone();

    final status = switch (_audioDownloadManager?.status) {
      DownloadStatus.downloading => DownloadStatus.audioDownloading,
      DownloadStatus.failDownload => DownloadStatus.failDownloadAudio,
      _ => _downloadManager?.status ?? DownloadStatus.pause,
    };
    _updateCurStatus(status);

    if (curDownload.value case final curEntryInfo?) {
      if (status == DownloadStatus.completed) {
        curEntryInfo.downloadedBytes = curEntryInfo.totalBytes;
        _completeDownload();
      } else {
        // audio still running / failed, or paused: the counters must keep
        // saying what is on disk, or the entry shows a full progress bar
        // after a restart although a stream is missing
        _saveEntry(curEntryInfo);
      }
    }
  }

  void _onAudioDone([Object? error]) {
    if (error != null) {
      lastError = 'audio: $error';
      debugPrint('download failed: $lastError');
      _noteLastFailure(error);
      _noteFailure(error);
    }
    if (error == null) curDownload.value?.progress.audioDone();
    if (_downloadManager?.status == DownloadStatus.completed) {
      if (error == null) {
        _completeDownload();
      } else {
        final status = _audioDownloadManager?.status ?? DownloadStatus.pause;
        _updateCurStatus(
          status == DownloadStatus.failDownload
              ? DownloadStatus.failDownloadAudio
              : status,
        );
      }
    }
  }

  Future<void> _completeDownload() async {
    final entry = curDownload.value;
    // the video and audio callbacks can both get here: one merge per entry
    if (entry == null || _mergingKeys.contains(entry.key)) {
      return;
    }
    _downloadManager = null;
    _audioDownloadManager = null;
    entry.downloadedBytes = entry.totalBytes;
    final key = entry.key;
    _lastFailure.remove(key);
    _mergingKeys.add(key);
    _mergeDeletedKeys.remove(key);
    _updateCurStatus(DownloadStatus.merging);
    // its type is bilibili's
    if (entry is BiliDownloadEntryInfo) {
      if (selfTestBeforeMerge case final hook?) await hook(entry);
    } else if (beforeMergeForTest case final hook?) {
      await hook(entry);
    }
    // the self-tests' (stage-2 plan §5: `--yt-stop merge`, `lockedAtMerge`)
    if (entry is! BiliDownloadEntryInfo) {
      await selfTestBeforeOtherMerge?.call(entry);
    }
    final platform = platformOf(entry);
    final (:output, :inputs, :damaged, :corrupt) = await platform.merge(
      entry,
      (
        claim: () => _exportFilePath(entry),
        failed: _dropExport,
        release: _releaseExport,
      ),
    );
    _mergingKeys.remove(key);
    final pauseNext = _pauseAfterMergeKey == key;
    if (pauseNext) _pauseAfterMergeKey = null;
    if (!damaged && output != null) entry.progress.mergeDone();
    final deleted = _mergeDeletedKeys.remove(key);
    if (deleted || !Directory(entry.entryDirPath).existsSync()) {
      // deleted while merging (the merge may have kept files open, so the
      // delete may not have removed everything)
      await _deleteMerged(entry);
      await _savesDone(entry);
      await Directory(entry.entryDirPath).tryDel(recursive: true);
      waitDownloadQueue.remove(entry);
      if (curDownload.value == null && !pauseNext) nextDownload();
      return;
    }
    if (damaged) {
      // segments still damaged / missing: not complete. Stays in the queue
      // as failed; starting it again fetches a fresh play URL and merges
      // again.
      if (corrupt) {
        // LibrePili: dash bytes damaged at their full size (a bad transfer
        // left one in the user's queue that failed the same way on every
        // start, user 2026-10-23 1A): removed, so the start again downloads
        // them anew instead of merging the same bytes
        for (final input in inputs) {
          await File(input).tryDel();
          await File('$input.size').tryDel();
        }
        entry.downloadedBytes = 0;
        // what is on disk now, as a start says it: bilibili's video counter
        // (0, totalBytes) as before; a platform that reports its streams
        // apart, each stream its own (review 2e)
        final (:video, :audio, mediaGuess: _, expectAudio: _) = platformOf(
          entry,
        ).initialBytes(entry);
        if (audio != null) entry.progress.restartVideo();
        entry.progress.video(video.$1, video.$2);
        if (audio != null) entry.progress.audio(audio.$1, audio.$2);
        EventLog.add('download', '${entry.logLabel}: damaged streams removed');
        // as [_retryLater] decides: once per start by the user
        (toastForTest ?? SmartDialog.showToast)(
          _away || _redownloaded.contains(key)
              ? '音视频文件再次损坏，已删除，可稍后重新开始该下载'
              : '音视频文件已损坏，将重新下载',
        );
      }
      await _saveEntry(entry);
      if (curDownload.value?.key == key) {
        _updateCurStatus(DownloadStatus.failMerge);
      }
      return;
    }
    // segments that had no common MP4 mapping were kept apart: record the
    // other parts, [mergedPath] alone plays only the first of them
    final parts = output == null ? const <String>[] : _exportedParts(output);
    // (completion is recorded before the stream files are removed, so a
    // crash here cannot turn the entry back into an incomplete one)
    entry
      ..mergedParts = parts.length > 1 ? parts.sublist(1) : null
      ..isCompleted = true
      // comments / subtitles etc. are saved after the video (see below)
      ..extrasPending = output != null;
    await _saveEntry(entry);
    if (output != null) {
      for (final input in inputs) {
        await File(input).tryDel();
      }
      if (Platform.isAndroid) {
        for (final part in parts) {
          await _scanMedia(part);
        }
      }
    }
    await _delStaleStreamDirs(entry);
    // a platform whose extras are not saved yet keeps them marked
    // ([extrasPending]) for a later build (stage-2 plan §2.5)
    final extras = output != null && platform.extrasEnabled;
    // still listed as downloading while its extras are saved (added before
    // it leaves the queue, so the list never shows it missing)
    if (extras) {
      extrasQueue.add(entry..status = DownloadStatus.extrasWait);
    } else {
      entry.progress.complete();
    }
    waitDownloadQueue.remove(entry);
    // the download folder can change while a merge runs (the merge is left
    // to finish): the list was re-read from the new root, so an entry of the
    // old one must not join it — deleting it later would remove a folder
    // outside the configured root
    if (path.isWithin(downloadPath, entry.entryDirPath)) {
      downloadList.insert(0, entry);
    }
    flagNotifier.refresh();
    if (curDownload.value?.key == entry.key) {
      _curKey = null;
      curDownload.value = null;
      if (!pauseNext) nextDownload();
    }
    if (output != null) {
      // the transcript only needs the video file: it does not wait for the
      // extras either (its files and entry.json are written one at a time
      // with theirs)
      unawaited(transcripts.finished(entry));
      // comments / subtitles etc. can take many requests: do not hold the
      // queue for them
      if (extras) _queueExtras(entry, output);
    }
  }

  /// Tests only: [_resumeExtras], as a read of the list does for an entry
  /// it finds complete with its extras pending.
  @visibleForTesting
  void resumeExtrasForTest(DownloadEntry entry) => _resumeExtras(entry);

  /// Tests only: [_queueExtras], as a completion does (no guard against a
  /// job of the key already queued: a deleted entry downloaded again).
  @visibleForTesting
  void queueExtrasForTest(DownloadEntry entry) =>
      _queueExtras(entry, entry.mergedPath!);

  /// Tests only: [_cancelExtras], as deleting the entry does.
  @visibleForTesting
  Future<void> cancelExtrasForTest(DownloadKey key) => _cancelExtras(key);

  /// Saves the extras of [entry] that an earlier run did not finish.
  void _resumeExtras(DownloadEntry entry) {
    // not saved by this build: left marked, neither held nor queued
    if (!platformOf(entry).extrasEnabled) return;
    if (_holdExtras) {
      _heldExtras.add(entry);
      return;
    }
    final merged = entry.mergedPath;
    if (_extrasJobs.containsKey(entry.key)) return;
    // the extras saved: only the comments a wall kept out, when due
    if (!entry.extrasPending) {
      _scheduleComments(entry);
      return;
    }
    if (merged == null || !File(merged).existsSync()) {
      // the video was moved or deleted: nothing to save them next to
      _saveEntry(entry..extrasPending = false);
      return;
    }
    entry.progress
      ..planExtras(platformOf(entry).extrasPlan())
      ..video(1, 1)
      ..mergeDone();
    extrasQueue.add(entry..status = DownloadStatus.extrasWait);
    _queueExtras(entry, merged);
  }

  /// The comment retries not due yet, by entry (review 2 of the YouTube
  /// extras, item 5).
  final _commentTimers = <DownloadKey, Timer>{};

  /// Queues [entry]'s comment retry ([DownloadPlatform.commentsRetryAt])
  /// when it is due, or sets a timer for then. Through the extras queue,
  /// one job at a time with the others; the platform keeps the pacing.
  void _scheduleComments(DownloadEntry entry) {
    final key = entry.key;
    _commentTimers.remove(key)?.cancel();
    final platform = platformOf(entry);
    // a whole export still to do (its record not saved): the next launch's
    // does the comments too
    if (!platform.extrasEnabled ||
        entry.extrasPending ||
        _extrasJobs.containsKey(key)) {
      return;
    }
    final at = platform.commentsRetryAt(entry);
    final merged = entry.mergedPath;
    if (at == null || merged == null) return;
    final wait = at.difference(DateTime.now());
    if (wait > Duration.zero) {
      _commentTimers[key] = Timer(wait, () {
        _commentTimers.remove(key);
        // deleted meanwhile, or the list read again (another object now)
        if (downloadList.any((e) => identical(e, entry))) _resumeExtras(entry);
      });
      return;
    }
    entry.progress
      ..planExtras(platform.commentsPlan())
      ..video(1, 1)
      ..mergeDone();
    extrasQueue.add(entry..status = DownloadStatus.extrasWait);
    _queueExtras(entry, merged, commentsOnly: true);
  }

  /// Removes the stream folders of qualities this entry no longer uses.
  /// They are kept while the download runs (a re-resolve to another quality
  /// must not throw away a nearly finished transfer, see [_startDownload]),
  /// so this runs once the entry is complete.
  static Future<void> _delStaleStreamDirs(DownloadEntry entry) async {
    final keep = entry.streamTypeTag;
    try {
      await for (final dir in Directory(entry.entryDirPath).list()) {
        if (dir is Directory && path.basename(dir.path) != keep) {
          await dir.tryDel(recursive: true);
        }
      }
    } catch (_) {}
  }

  /// Extras exports run one at a time (each can be hundreds of requests).
  Future<void> _extrasQueue = Future.value();

  /// Pending or running extras export per entry.
  final _extrasJobs = <DownloadKey, Future<void>>{};

  /// Each queued export's own cancel mark (deleting its entry sets it). A
  /// key queued again gets a new one: an older job of the same key that
  /// was cancelled stays cancelled (review 1, l5).
  final _extrasTokens = <DownloadKey, _ExtrasToken>{};

  /// The entry whose export is running now.
  DownloadKey? _extrasRunningKey;

  /// The extras export of [key], if one is pending or running.
  Future<void>? extrasDone(DownloadKey key) => _extrasJobs[key];

  /// [commentsOnly]: the comments a wall kept out, asked for again
  /// ([DownloadPlatform.retryComments]); the record's [DownloadEntry.
  /// extrasPending] is not touched.
  void _queueExtras(
    DownloadEntry entry,
    String output, {
    bool commentsOnly = false,
  }) {
    final key = entry.key;
    final token = _extrasTokens[key] = _ExtrasToken();
    // a job that fails is caught here: the chain behind it always goes on
    // (review 1, c1)
    final job = _extrasQueue = _extrasQueue.then((_) async {
      if (token.cancelled) return;
      _extrasRunningKey = key;
      entry.status = DownloadStatus.savingExtras;
      extrasQueue.refresh();
      try {
        final platform = platformOf(entry);
        await (commentsOnly ? platform.retryComments : platform.extras)(
          entry: entry,
          folder: path.dirname(output),
          base: path.basenameWithoutExtension(output),
          cancelled: () => token.cancelled,
          progress: entry.progress,
        );
      } catch (e) {
        if (kDebugMode) debugPrint('download extras: $e');
      } finally {
        _extrasRunningKey = null;
      }
      if (token.cancelled) return;
      try {
        if (!commentsOnly) entry.extrasPending = false;
        entry
          ..status = DownloadStatus.completed
          ..progress.complete();
        // its folder may be gone meanwhile (download folder changed and the
        // old one removed): nothing to record then
        if (Directory(entry.entryDirPath).existsSync()) {
          try {
            await _saveEntry(entry);
          } catch (e) {
            // the record on disk still says pending: the next launch saves
            // them again
            if (!commentsOnly) entry.extrasPending = true;
            EventLog.add(
              'download',
              '${entry.logLabel}: extras saved, record not: $e',
            );
          }
          // one merged by a version that marked it for its transcript only
          // here (the app closed while its extras were saved): marked now
          if (!commentsOnly &&
              !entry.extrasPending &&
              !entry.transcriptPending &&
              transcripts.progress[key] == null) {
            unawaited(transcripts.finished(entry));
          }
        }
      } finally {
        extrasQueue.remove(entry);
        flagNotifier.refresh();
      }
    }).catchError((Object e) {
      EventLog.add('download', '${entry.logLabel}: extras job failed: $e');
    });
    _extrasJobs[key] = job;
    job.whenComplete(() {
      if (identical(_extrasJobs[key], job)) {
        _extrasJobs.remove(key);
        if (identical(_extrasTokens[key], token)) _extrasTokens.remove(key);
        if (!token.cancelled) _afterExtras(entry);
      }
    });
  }

  /// After a job of [entry]: the entry listed for it now — the same object,
  /// or one a re-read of the list made meanwhile (the same key and record
  /// folder; review 4 of the YouTube extras, P2) — takes the job's outcome;
  /// then the comments a wall kept out (now or again) are asked for when
  /// due.
  void _afterExtras(DownloadEntry entry) {
    final folder = _folderKey(entry.entryDirPath);
    DownloadEntry? listed;
    for (final e in downloadList) {
      if (e.key == entry.key && _folderKey(e.entryDirPath) == folder) {
        listed = e;
        break;
      }
    }
    if (listed == null) return;
    if (!identical(listed, entry)) {
      listed.extrasPending = entry.extrasPending;
      platformOf(entry).copyCommentsRetry(from: entry, to: listed);
      // the 合集 the intro step found, and whether it is on disk yet
      // (review 2 item 13): the listed one's next save keeps it
      if ((entry, listed) case (
        final BiliDownloadEntryInfo from,
        final BiliDownloadEntryInfo to,
      )) {
        to.takeRecordStateOf(from);
      }
    }
    _scheduleComments(listed);
  }

  /// Stops the extras export of a deleted entry; a running one is awaited so
  /// it cannot write into (or recreate) a folder that is being removed.
  Future<void> _cancelExtras(DownloadKey key) async {
    // a sync: not done for it any more, and the one of it running is
    // awaited (as an extras job is, below)
    if (_syncRuns > 0) {
      _syncCancelled.add(key);
      _syncCancelGen[key] = (_syncCancelGen[key] ?? 0) + 1;
      _syncQueuedBy.remove(key);
      if (syncState.value.queued.remove(key)) syncState.refresh();
      // the last part of a video waiting gone: its comments let go of
      // (review 5 item 2)
      _releaseSyncedBodies();
      // a sync of another part writing into this one's folders
      await _syncPartWrites[key];
      if (_syncCurrentKey == key) await _syncCurrentJob;
    }
    _commentTimers.remove(key)?.cancel();
    await transcripts.forget(key);
    extrasQueue.removeWhere((e) => e.key == key);
    if (!_extrasJobs.containsKey(key)) return;
    _extrasTokens[key]?.cancelled = true;
    if (_extrasRunningKey == key) await _extrasJobs[key];
  }

  /// The entries being merged (a deleted entry's merge can overlap the next
  /// one's); pause/start requests for them are ignored.
  final _mergingKeys = <DownloadKey>{};

  /// Self test only: runs on the downloaded streams before they are merged
  /// (`--download-queue` damages them there, as a bad transfer would).
  /// Bilibili entries only.
  static Future<void> Function(BiliDownloadEntryInfo entry)?
  selfTestBeforeMerge;

  /// [selfTestBeforeMerge] for the entries of the other platforms (stage-2
  /// plan §2.5): held there, a test sees the merge's moment.
  @visibleForTesting
  static Future<void> Function(DownloadEntry entry)? beforeMergeForTest;

  /// Self test only: [selfTestBeforeMerge] for the entries of the other
  /// platforms (stage-2 plan §5), in any build.
  static Future<void> Function(DownloadEntry entry)? selfTestBeforeOtherMerge;

  // Tests only: stand-ins for what a download reaches out to (null: the
  // real call). They let a test run the queue on a temporary folder with no
  // network, no transfer and no remux.

  /// In place of [DownloadHttp.getVideoUrl].
  @visibleForTesting
  static Future<BiliDownloadMediaInfo> Function({
    required BiliDownloadEntryInfo entry,
    SourceInfo? source,
    PageInfo? pageData,
    EpInfo? ep,
  })?
  getVideoUrlForTest;

  /// In place of the [DownloadManager] constructor (video, audio and each
  /// durl segment).
  @visibleForTesting
  static DownloadManager Function({
    required String url,
    List<String> backupUrls,
    required String path,
    required void Function(int, int)? onReceiveProgress,
    required void Function([Object? error]) onDone,
    int expectedTotal,
  })?
  newManagerForTest;

  /// In place of bilibili's merge, all of it: one that succeeds sets
  /// [BiliDownloadEntryInfo.mergedPath] itself, as that merge does.
  @visibleForTesting
  static Future<
    ({String? output, List<String> inputs, bool damaged, bool corrupt})
  >
  Function(BiliDownloadEntryInfo entry)?
  mergeForTest;

  /// In place of [DownloadExtras.export].
  @visibleForTesting
  static Future<Map<String, Object?>> Function({
    required BiliDownloadEntryInfo entry,
    required String folder,
    required String base,
    bool Function()? cancelled,
    DownloadProgress? progress,
  })?
  exportExtrasForTest;

  /// In place of [SmartDialog.showToast].
  @visibleForTesting
  static void Function(String msg)? toastForTest;

  /// The entry being merged when the notification's 「暂停」 was tapped:
  /// the next download is not started after its merge.
  DownloadKey? _pauseAfterMergeKey;

  /// Entries deleted while they were being merged.
  final _mergeDeletedKeys = <DownloadKey>{};

  /// Segment re-downloads in flight, by cid. Kept apart from the queue's
  /// [_downloadManager]: the merge runs outside [_lock], so the queue may
  /// start another entry meanwhile and must neither cancel nor replace it.
  /// Deleting the entry cancels it.
  final _repairManagers = <int, DownloadManager>{};

  /// [output] and, when segments were kept apart, its other parts
  /// (`<base>.2.flv`, ...).
  static List<String> _exportedParts(String output) {
    final base = RegExp.escape(path.basenameWithoutExtension(output));
    final part = RegExp('^$base\\.\\d+\\.\\w+\$');
    return [
      output,
      for (final f in Directory(path.dirname(output)).listSync())
        if (f is File && part.hasMatch(path.basename(f.path))) f.path,
    ];
  }

  static const _mediaChannel = MethodChannel('librepili/media');

  /// Adds the file to the Android media library so galleries and video
  /// players list it (files written by path are not indexed automatically).
  static Future<void> _scanMedia(String path) async {
    try {
      await _mediaChannel.invokeMethod<String>('scanFile', {
        'path': path,
        'mimeType': path.endsWith('.flv')
            ? 'video/x-flv'
            : path.endsWith('.ts')
            ? 'video/mp2t'
            : path.endsWith('.bin')
            ? 'application/octet-stream'
            : 'video/mp4',
      });
    } catch (e) {
      if (kDebugMode) debugPrint('media scan failed: $e');
    }
  }

  /// Whether [file] lives in its own per-video folder (named like the file),
  /// as opposed to the older flat layout.
  static bool _isOwnFolder(String file) =>
      path.basename(path.dirname(file)) == path.basenameWithoutExtension(file);

  /// [DownloadExport.failed]: what a failed merge left of its export file
  /// [output] goes, and the export's own folder once it is empty (as
  /// bilibili's merge cleans up after itself).
  static Future<void> _dropExport(String output) async {
    await File(output).tryDel();
    final folder = Directory(path.dirname(output));
    if (_isOwnFolder(output) && folder.listSync().isEmpty) {
      await folder.tryDel();
    }
  }

  /// [DownloadExport.release]: the merge into [output]'s folder is over.
  static void _releaseExport(String output) =>
      _mergeFolders.remove(path.dirname(output));

  Future<void> _deleteMerged(DownloadEntry entry) async {
    if (entry.mergedPath case final merged?) {
      if (_isOwnFolder(merged)) {
        final folder = Directory(path.dirname(merged));
        final contents = folder.existsSync()
            ? folder.listSync()
            : const <FileSystemEntity>[];
        bool isDownload(FileSystemEntity e) =>
            e is Directory && isEntryDir(e, tmp: false);
        if (contents.any(isDownload)) {
          // also a page folder holding downloads (made before exports
          // avoided internal names): remove only the export's own files
          for (final e in contents) {
            if (!isDownload(e)) await e.tryDel(recursive: true);
          }
        } else {
          await folder.tryDel(recursive: true);
        }
      } else {
        await File(merged).tryDel();
      }
    }
  }

  /// Where complete videos are written. Android: the public
  /// `Download/<app name>` folder so galleries and file managers see them;
  /// elsewhere: the (user-configurable) download folder.
  static Future<String> _exportDir() async {
    // the self test exports into its own download folder
    if (Platform.isAndroid && !isSelfTestProfile) {
      // downloadPath is `<storage root>/Android/data/<package>/files/download`
      final i = downloadPath.indexOf('/Android/data/');
      if (i != -1 &&
          (DeviceUtils.sdkInt >= 30 ||
              await Permission.storage.request().isGranted)) {
        final dir = Directory(
          path.join(
            downloadPath.substring(0, i),
            'Download',
            Constants.appName,
          ),
        );
        try {
          await dir.create(recursive: true);
          return dir.path;
        } catch (e) {
          if (kDebugMode) debugPrint('public download dir error: $e');
        }
      }
    }
    return _getDownloadPath();
  }

  /// [_exportDir] for the self-tests: the exported files go there, not into
  /// the app-private folder on Android.
  static Future<String> exportDir() => _exportDir();

  static final _illegalFileChars = RegExp(r'[\\/:*?"<>|\x00-\x1F]');

  /// Export folders a merge is currently writing into.
  static final _mergeFolders = <String>{};

  /// Names of the internal page folders in the download root: `<avid>`,
  /// `s_<seasonId>` and `yt_<videoId>` (case-insensitive: Windows folder
  /// names are).
  static final _internalPageName = RegExp(
    r'^((s_)?\d+|yt_[A-Za-z0-9_-]{11})$',
    caseSensitive: false,
  );

  /// On desktop exports share the download root with the internal page
  /// folders, so an export named like one (a title such as "114514") would
  /// be the same directory as that video's download. Such names get a
  /// suffix; no internal folder is ever named like the result.
  @visibleForTesting
  static String exportFolderName(String name) =>
      _internalPageName.hasMatch(name) ? '$name (视频)' : name;

  /// Whether [dir] is an export of this app (not just a folder with files
  /// that happens to be named like an avid / season, which may be the
  /// user's own): it holds `<its name>.<ext>`, the video, or the download
  /// record ([DownloadExtras.infoName]).
  static bool _isOldExport(Directory dir) {
    final name = path.basename(dir.path);
    return dir.listSync().any((e) {
      if (e is! File) return false;
      final file = path.basename(e.path);
      return file == DownloadExtras.infoName ||
          path.basenameWithoutExtension(file) == name;
    });
  }

  /// Files the OS / file managers drop into folders on their own, by name
  /// (download-sync review 4 item 2: any other file, hidden or not, is
  /// someone's and keeps its folder).
  static bool _isOsClutter(String name) {
    final lower = name.toLowerCase();
    return const {
          '.ds_store',
          'desktop.ini',
          'thumbs.db',
          'ehthumbs.db',
          '.localized',
          '.directory',
        }.contains(lower) ||
        // macOS's AppleDouble files beside copied ones
        name.startsWith('._');
  }

  Future<String> _exportFilePath(DownloadEntry entry) async {
    final dir = await _exportDir();
    final name = _exportName(platformOf(entry).exportName(entry));
    // one folder per video: the mp4 plus danmaku / subtitles / comments
    // a folder holding only a half-written `.part` (app killed mid-merge) is
    // left over from an earlier attempt: reuse it instead of orphaning it
    // (not one another merge is writing into right now)
    bool isLeftover(Directory d) =>
        !_mergeFolders.contains(d.path) &&
        d.listSync().every((e) => e is File && e.path.endsWith('.part'));
    var base = name;
    for (
      var i = 2;
      Directory(path.join(dir, base)).existsSync() &&
          !isLeftover(Directory(path.join(dir, base)));
      i++
    ) {
      base = '$name ($i)';
    }
    final folder = Directory(path.join(dir, base));
    // claimed before the first await, so an overlapping merge with the same
    // name cannot pick (and write into) the same folder
    _mergeFolders.add(folder.path);
    try {
      if (folder.existsSync()) {
        for (final part in folder.listSync()) {
          await File(part.path).tryDel();
        }
      }
      await folder.create(recursive: true);
    } catch (_) {
      _mergeFolders.remove(folder.path);
      rethrow;
    }
    return path.join(folder.path, '$base.mp4');
  }

  @visibleForTesting
  static String exportNameForTest(BiliDownloadEntryInfo entry) =>
      _exportName(_BiliPlatform._exportNameOf(entry));

  /// The export's folder and file name (without the extension, and before
  /// a ` (n)` that keeps it apart from another), from the platform's title
  /// part and quality ([DownloadPlatform.exportName]).
  static String _exportName(({String name, String suffix}) parts) {
    var name = parts.name
        .replaceAll(_illegalFileChars, '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    // cut by code point (never half an emoji); the name is used twice in
    // the path (folder and file), so keep it short for Windows' 260 limit
    if (name.runes.length > 80) {
      name = String.fromCharCodes(name.runes.take(80)).trim();
    }
    if (parts.suffix.isNotEmpty) {
      name += ' [${parts.suffix.replaceAll(_illegalFileChars, '_')}]';
    }
    return exportFolderName(name);
  }

  void nextDownload() {
    // LibrePili: past the failed ones (user 2026-10-23 2A): they already had
    // their retries, and one whose streams are damaged failed again on every
    // start — after each other download completed. They wait for the user.
    final next = waitDownloadQueue.firstWhereOrNull(
      (e) => !e.status.isFailed && e.key != curDownload.value?.key,
    );
    if (next != null) startDownload(next);
  }

  Future<void> deleteDownload({
    required DownloadEntry entry,
    bool removeList = false,
    bool removeQueue = false,
    bool refresh = true,
    bool downloadNext = true,
    // the exported video folder is the user's own copy: kept unless asked
    bool deleteExported = false,
  }) async {
    _releaseExtras();
    if (removeList) {
      downloadList.remove(entry);
    }
    if (removeQueue) {
      waitDownloadQueue.remove(entry);
    }
    if (_mergingKeys.contains(entry.key)) {
      _mergeDeletedKeys.add(entry.key);
    }
    _lastFailure.remove(entry.key);
    // a failure action under way is not taken any more (review 2f)
    _takingAction.remove(entry.key);
    // bilibili's segment repair
    if (entry is BiliDownloadEntryInfo) {
      await _repairManagers[entry.cid]?.cancel(isDelete: true);
    }
    if (curDownload.value?.key == entry.key) {
      await cancelDownload(
        isDelete: true,
        downloadNext: downloadNext,
      );
    }
    await _cancelExtras(entry.key);
    if (deleteExported) await _deleteMerged(entry);
    await _savesDone(entry);
    await _removeEntryFolder(entry);
    if (refresh) {
      flagNotifier.refresh();
    }
  }

  Future<void> deletePage({
    required String pageDirPath,
    bool refresh = true,
    bool deleteExported = false,
  }) async {
    _releaseExtras();
    // pages of one video share the folder: a page still downloading or
    // merging must be stopped first, or it recreates what is deleted here
    final inPage = [
      for (final entry in [...downloadList, ...waitDownloadQueue])
        if (entry.pageDirPath == pageDirPath) entry,
    ];
    for (final entry in inPage) {
      if (_mergingKeys.contains(entry.key)) {
        _mergeDeletedKeys.add(entry.key);
      }
      _lastFailure.remove(entry.key);
      if (entry is BiliDownloadEntryInfo) {
        await _repairManagers[entry.cid]?.cancel(isDelete: true);
      }
      if (curDownload.value?.key == entry.key) {
        await cancelDownload(isDelete: true, downloadNext: false);
      }
      await _cancelExtras(entry.key);
      if (deleteExported) await _deleteMerged(entry);
      await _savesDone(entry);
    }
    waitDownloadQueue.removeWhere((e) => e.pageDirPath == pageDirPath);
    // the listed ones' folders only: a record there the list could not
    // read (another platform's, a broken one) stays, and so does the page
    // folder then (review 3 item 1)
    for (final entry in inPage) {
      await _removeEntryFolder(entry);
    }
    downloadList.removeWhere((e) => e.pageDirPath == pageDirPath);
    if (curDownload.value == null) nextDownload();
    if (refresh) {
      flagNotifier.refresh();
    }
  }

  /// LibrePili: deletes one group of the list ([entries], which can span
  /// several page folders: a 合集, feature-logs/download-sync design §1.2),
  /// entry by entry: only their own folders go, and a page folder only
  /// once nothing else is left in it ([_removeEntryFolder], review 3 item
  /// 1) — a part still queued there, or a record the list could not read,
  /// keeps it.
  Future<void> deleteGroup(
    List<DownloadEntry> entries, {
    bool refresh = true,
    bool deleteExported = false,
  }) async {
    for (final entry in [...entries]) {
      await deleteDownload(
        entry: entry,
        removeList: true,
        refresh: false,
        deleteExported: deleteExported,
      );
    }
    if (refresh) flagNotifier.refresh();
  }

  /// [entry]'s own folder deleted, then its page folder when nothing but
  /// what the OS drops into folders ([_isOsClutter]) and empty folders is
  /// left there (review 3 item 1, review 4 items 2 and 10: never
  /// a sibling the list does not hold — a record it could not read,
  /// another platform's). Never outside the configured download root (it
  /// can change while the entry is listed); a page folder that is also an
  /// export folder (made before exports avoided internal names) keeps the
  /// export's files.
  Future<void> _removeEntryFolder(DownloadEntry entry) async {
    if (!path.isWithin(downloadPath, entry.entryDirPath)) return;
    final entryDir = Directory(entry.entryDirPath);
    if (entryDir.existsSync()) await entryDir.tryDel(recursive: true);
    final pageDir = Directory(entry.pageDirPath);
    if (path.equals(pageDir.path, entryDir.path) ||
        !path.isWithin(downloadPath, pageDir.path) ||
        !pageDir.existsSync()) {
      return;
    }
    // a folder being made in it (its record not written yet): kept
    // (review 5 item 6)
    final pageKey = _folderKey(pageDir.path);
    if ([..._creatingDirs, ..._adding].any(
      (dir) => path.isWithin(pageKey, dir),
    )) {
      return;
    }
    try {
      final left = pageDir.listSync();
      // an empty folder is nobody's (a record that was never written):
      // it keeps nothing alive; one with anything in it does (review 4
      // item 10)
      if (left.every(
        (e) =>
            (e is File && _isOsClutter(path.basename(e.path))) ||
            (e is Directory && e.listSync().isEmpty),
      )) {
        await pageDir.tryDel(recursive: true);
      }
    } on FileSystemException {
      // gone meanwhile, or not ours to list: left as it is
    }
  }

  Future<void> cancelDownload({
    required bool isDelete,
    bool downloadNext = true,
  }) async {
    // nothing to pause while merging; the merge completes the entry
    if (!isDelete && _mergingKeys.contains(curDownload.value?.key)) {
      return;
    }
    _startGen++;
    await _downloadManager?.cancel(isDelete: isDelete);
    await _audioDownloadManager?.cancel(isDelete: isDelete);
    _downloadManager = null;
    _audioDownloadManager = null;
    if (!isDelete) {
      final entry = curDownload.value;
      if (entry != null) {
        await _saveEntry(entry);
      }
    }
    if (isDelete) {
      _curKey = null;
      curDownload.value = null;
    } else {
      _updateCurStatus(DownloadStatus.pause);
    }
    if (downloadNext) {
      nextDownload();
    }
  }
}

/// [DownloadHost] (stage-2 plan §2.2): the start's generation, the
/// transfer slot and its callbacks, the record's save — for a platform
/// outside this library. The callbacks are the service's own, platform
/// neutral: the record's size is the two streams' together.
final class _Host implements DownloadHost {
  _Host(this._service);

  final DownloadService _service;

  @override
  bool isCurrent(int gen) => gen == _service._startGen;

  /// [gen]'s start is the one under way, [entry] the current download (the
  /// same object), and its folder there.
  bool _ofCurrent(int gen, DownloadEntry entry) =>
      gen == _service._startGen &&
      identical(_service.curDownload.value, entry) &&
      Directory(entry.entryDirPath).existsSync();

  @override
  Future<void> save(int gen, DownloadEntry entry) {
    bool valid() => _ofCurrent(gen, entry);
    if (!valid()) return Future<void>.value();
    return _service._saveEntry(entry, valid: valid);
  }

  @override
  Future<void> saveTaken(DownloadEntry entry) {
    final s = _service;
    bool valid() =>
        (s.waitDownloadQueue.any((e) => identical(e, entry)) ||
            s.downloadList.any((e) => identical(e, entry))) &&
        Directory(entry.entryDirPath).existsSync();
    if (!valid()) return Future<void>.value();
    return s._saveEntry(entry, valid: valid);
  }

  /// A transfer is live while it moves bytes.
  static bool _live(DownloadStatus status) =>
      status == DownloadStatus.downloading ||
      status == DownloadStatus.audioDownloading;

  @override
  DownloadTransfer? attach(
    int gen,
    DownloadEntry entry,
    DownloadTransfer Function(DownloadTransferReport report) build,
  ) {
    final s = _service;
    if (gen != s._startGen || !identical(s.curDownload.value, entry)) {
      return null;
    }
    // a second transfer while the first still runs would leave the first
    // writing the same stream files with no one listening: refused
    if (s._downloadManager case final held? when _live(held.status)) {
      EventLog.add(
        'download',
        '${entry.logLabel}: a second transfer refused, one is running',
      );
      assert(false, 'DownloadHost.attach: a transfer is already running');
      return null;
    }
    late final DownloadTransfer transfer;
    // done already (its own report is its last), or paused, deleted or
    // replaced: a callback after it is dropped
    var finished = false;
    bool current() => !finished && identical(s._downloadManager, transfer);
    var video = (0, 0);
    var audio = (0, 0);
    void bytes() {
      int known(int total) => total > 0 ? total : 0;
      final total = known(video.$2) + known(audio.$2);
      // the size is saved when it changes, the bytes only in memory (as
      // [_onReceive] does)
      if (total > 0 && entry.totalBytes != total) {
        save(gen, entry..totalBytes = total);
      }
      entry
        ..downloadedBytes = video.$1 + audio.$1
        ..status = transfer.status;
      s.curDownload.refresh();
    }

    transfer = build((
      video: (received, total) {
        if (!current()) return;
        video = (received, total);
        entry.progress.video(received, total);
        bytes();
      },
      audio: (received, total) {
        if (!current()) return;
        audio = (received, total);
        entry.progress.audio(received, total);
        bytes();
      },
      videoDone: () {
        if (!current()) return;
        entry.progress.videoDone();
        s._updateCurStatus(transfer.status);
      },
      done: ([error]) {
        if (!current()) return;
        finished = true;
        if (error != null) {
          s._onDone(error);
          return;
        }
        entry.progress.audioDone();
        // the audio slot is empty: its status is the transfer's
        // (completed), and the merge follows
        s._onDone();
      },
    ));
    s
      .._downloadManager = transfer
      .._audioDownloadManager = null;
    return transfer;
  }
}

typedef SetNotifier = Set<VoidCallback>;

extension SetNotifierExt on SetNotifier {
  void refresh() {
    for (final i in this) {
      i();
    }
  }
}

/// One queued extras export's cancel mark.
final class _ExtrasToken {
  bool cancelled = false;
}
