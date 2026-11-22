part of 'download_service.dart';

/// LibrePili: 「同步弹幕和评论」 (feature-logs/download-sync design §6): the
/// danmaku and comments of downloaded bilibili videos fetched again and
/// merged into what was saved ([DownloadSync]), and a 合集 the record lacks
/// filled in. One video at a time, on the extras' chain (never at the same
/// time as a download's extras), paced; a delete stops it for that video, a
/// risk-control wall for the whole run.
extension _SyncRun on DownloadService {
  Future<void> _sync(Iterable<DownloadEntry> entries) {
    final state = syncState.value;
    // bilibili's complete downloads, as listed (YouTube's are left alone:
    // nothing of theirs is asked for)
    final todo = <BiliDownloadEntryInfo>[
      for (final e in entries.whereType<BiliDownloadEntryInfo>())
        if (e.isCompleted &&
            downloadList.any((l) => identical(l, e)) &&
            !state.pending(e.key))
          e,
    ];
    if (todo.isEmpty) return Future.value();
    for (final e in todo) {
      state
        ..queued.add(e.key)
        ..finished.remove(e.key);
      _syncCancelled.remove(e.key);
    }
    syncState.refresh();
    // a run that fails is caught here: the chain behind it always goes on
    final job = _extrasQueue = _extrasQueue
        .then((_) => _syncRun(todo))
        .catchError((Object e) {
          EventLog.add('download', 'sync run failed: $e');
        });
    return job;
  }

  Future<void> _syncRun(List<BiliDownloadEntryInfo> todo) async {
    final network =
        DownloadService.syncNetworkForTest ?? _BiliSyncNetwork(this);
    final pauses =
        DownloadService.syncPausesForTest ??
        (
          between: DownloadSync.pauseBetween,
          requests: DownloadSync.pauseRequests,
        );
    final state = syncState.value;
    // once per video: its comments, and its answer for the 合集
    final commentsDone = <int>{};
    final views = <int, Map<String, dynamic>?>{};
    var done = 0, failed = 0, first = true;
    SyncWall? wall;
    for (final entry in todo) {
      final key = entry.key;
      state.queued.remove(key);
      if (wall != null ||
          _syncCancelled.contains(key) ||
          !downloadList.any((l) => identical(l, entry))) {
        syncState.refresh();
        continue;
      }
      if (!first) await Future<void>.delayed(pauses.between);
      first = false;
      // deleted while waiting
      if (_syncCancelled.contains(key)) continue;
      state
        ..current = key
        ..step = null;
      syncState.refresh();
      final job = _syncOne(entry, network, commentsDone, views, pauses.requests);
      _syncCurrentKey = key;
      _syncCurrentJob = job.then((_) {}, onError: (_) {});
      try {
        failed += await job;
        done++;
      } on SyncWall catch (e) {
        wall = e;
        EventLog.add('download', '${entry.logLabel}: sync stopped: $e');
      } on _SyncCancelled {
        // deleted: nothing more written for it
      } catch (e) {
        failed++;
        EventLog.add('download', '${entry.logLabel}: sync failed: $e');
      } finally {
        _syncCurrentKey = null;
        _syncCurrentJob = null;
        state
          ..current = null
          ..step = null
          ..finished.add(key);
        syncState.refresh();
      }
    }
    if (state.idle) {
      state.finished.clear();
      _syncCancelled.clear();
      syncState.refresh();
    }
    flagNotifier.refresh();
    (DownloadService.toastForTest ?? SmartDialog.showToast)(
      wall != null
          ? '触发风控，同步已停止（已完成$done个）'
          : failed > 0
          ? '同步完成，$failed项失败'
          : '同步完成',
    );
  }

  /// [entry]'s danmaku, its video's comments (unless another part did them
  /// in this run: [commentsDone], by aid) and its 合集. Returns how many of
  /// these failed (each leaves its files as they were); throws [SyncWall]
  /// at a wall, [_SyncCancelled] once [entry] is deleted.
  Future<int> _syncOne(
    BiliDownloadEntryInfo entry,
    SyncNetwork network,
    Set<int> commentsDone,
    Map<int, Map<String, dynamic>?> views,
    Duration pause,
  ) async {
    void check() {
      if (_syncCancelled.contains(entry.key) ||
          !Directory(entry.entryDirPath).existsSync()) {
        throw const _SyncCancelled();
      }
    }

    var failed = 0;
    Future<void> step(String name, Future<void> Function() body) async {
      check();
      syncState.value.step = name;
      syncState.refresh();
      try {
        await body();
      } on SyncWall {
        rethrow;
      } on _SyncCancelled {
        rethrow;
      } catch (e) {
        failed++;
        EventLog.add('download', '${entry.logLabel}: sync $name failed: $e');
      }
    }

    await step('弹幕', () => _syncDanmaku(entry, network, check));
    // the comments need the folder beside the video (design §1.3: none
    // without one); one video's parts share them (D2)
    if (entry.mergedPath != null && commentsDone.add(entry.avid)) {
      await Future<void>.delayed(pause);
      await step('评论', () => _syncComments(entry, network, check));
    }
    if (entry.ep == null) {
      if (!views.containsKey(entry.avid)) await Future<void>.delayed(pause);
      await step('合集', () => _syncSeason(entry, network, check, views));
    }
    return failed;
  }

  Future<void> _syncDanmaku(
    BiliDownloadEntryInfo entry,
    SyncNetwork network,
    void Function() check,
  ) async {
    final fresh = await network.danmaku(entry);
    check();
    final file = File(path.join(entry.entryDirPath, PathUtils.danmakuName));
    // an old file that cannot be read is not written over
    final old = file.existsSync()
        ? DmSegMobileReply.fromBuffer(await file.readAsBytes())
        : DmSegMobileReply();
    final merged = DownloadSync.mergeDanmaku(old, fresh);
    check();
    await writeBytesAtomic(file, merged.writeToBuffer());
    // the files beside the video, where there are or are wanted
    final video = entry.mergedPath;
    if (video == null || !File(video).parent.existsSync()) return;
    final folder = path.dirname(video);
    final base = path.basenameWithoutExtension(video);
    final xml = File(path.join(folder, '$base${DownloadExtras.xmlSuffix}'));
    if (xml.existsSync() || Pref.dlSaveDanmakuXml) {
      check();
      await writeTextAtomic(
        xml,
        DownloadExtras.danmakuToXml(merged.elems, cid: entry.cid),
      );
    }
    final ass = File(path.join(folder, '$base${DownloadExtras.assSuffix}'));
    if (ass.existsSync() || Pref.dlSaveDanmakuAss) {
      check();
      await writeTextAtomic(
        ass,
        DownloadExtras.danmakuToAss(merged.elems, title: entry.showTitle),
      );
    }
  }

  /// The listed parts of [entry]'s video (it among them).
  List<BiliDownloadEntryInfo> _partsOf(BiliDownloadEntryInfo entry) => [
    entry,
    ...downloadList.whereType<BiliDownloadEntryInfo>().where(
      (e) => e.avid == entry.avid && e.key != entry.key,
    ),
  ];

  /// The video's comments fetched once (images into [entry]'s folder),
  /// merged with what each of its parts saved, and the one file written to
  /// every part beside its video (design §5.2, D2).
  Future<void> _syncComments(
    BiliDownloadEntryInfo entry,
    SyncNetwork network,
    void Function() check,
  ) async {
    final parts = [
      for (final p in _partsOf(entry))
        if (p.mergedPath case final video?
            when File(video).parent.existsSync())
          p,
    ];
    final folder = path.dirname(entry.mergedPath!);
    final fresh = await network.comments(entry, folder, check);
    check();
    final saved = <({List<Map<String, Object?>> list, DateTime at, String dir})>[];
    DateTime? firstAt;
    for (final p in parts) {
      final file = DownloadExtras.commentsFileOf(p)!;
      if (!file.existsSync()) continue;
      final json = DownloadExtras.readComments(file);
      if (json == null) continue;
      final at =
          DateTime.tryParse('${json['fetchedAt']}') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      saved.add((
        list: [
          for (final c in json['comments'] as List)
            if (c is Map) c.cast<String, Object?>(),
        ],
        at: at,
        dir: file.parent.path,
      ));
      final first =
          DateTime.tryParse('${json['firstFetchedAt']}') ??
          DateTime.tryParse('${json['fetchedAt']}');
      if (first != null && (firstAt == null || first.isBefore(firstAt))) {
        firstAt = first;
      }
    }
    // the newest copy of a comment wins
    saved.sort((a, b) => b.at.compareTo(a.at));
    final merged = DownloadSync.mergeComments(fresh, [
      for (final s in saved) s.list,
    ]);
    final json = DownloadExtras.commentsJson(
      entry,
      merged,
      firstFetchedAt: firstAt?.toIso8601String(),
    );
    final from = [folder, for (final s in saved) s.dir];
    Object? error;
    for (final p in parts) {
      if (_syncCancelled.contains(p.key)) continue;
      check();
      final video = p.mergedPath!;
      try {
        await DownloadExtras.writeComments(
          json,
          from: from,
          folder: path.dirname(video),
          base: path.basenameWithoutExtension(video),
          title: p.showTitle,
          check: check,
        );
      } on _SyncCancelled {
        rethrow;
      } catch (e) {
        error ??= e;
      }
    }
    if (error != null) throw StateError('comments not written: $error');
  }

  /// The 合集 of [entry]'s video, as its answer says, set on each listed
  /// part of it whose record lacks it or has it otherwise (saved, and the
  /// record's copy beside the video); the answer asked for once per video.
  Future<void> _syncSeason(
    BiliDownloadEntryInfo entry,
    SyncNetwork network,
    void Function() check,
    Map<int, Map<String, dynamic>?> views,
  ) async {
    final view = views.containsKey(entry.avid)
        ? views[entry.avid]
        : views[entry.avid] = await network.view(entry);
    if (view == null) throw StateError('no answer for the video');
    for (final p in _partsOf(entry)) {
      if (p.ep != null || _syncCancelled.contains(p.key)) continue;
      final before = p.ugcSeason;
      DownloadExtras.takeSeason(p, view);
      if (p.ugcSeason == before) continue;
      check();
      await _saveEntry(p);
      if (p.mergedPath case final video? when File(video).parent.existsSync()) {
        await DownloadExtras.writeInfo(p, path.dirname(video));
      }
    }
  }
}

final class _SyncCancelled implements Exception {
  const _SyncCancelled();
}

/// The requests a sync makes (design §6), with a wall seen in each.
final class _BiliSyncNetwork implements SyncNetwork {
  _BiliSyncNetwork(this._service);

  final DownloadService _service;

  @override
  Future<DmSegMobileReply> danmaku(BiliDownloadEntryInfo entry) =>
      _service._fetchDanmaku(entry, stopAtWall: true);

  @override
  Future<List<Map<String, Object?>>> comments(
    BiliDownloadEntryInfo entry,
    String folder,
    void Function() check,
  ) async => (await DownloadExtras.fetchComments(
    entry,
    folder,
    check: check,
    stopAtWall: true,
  )).items;

  @override
  Future<Map<String, dynamic>?> view(BiliDownloadEntryInfo entry) async {
    final res = await Request().get(
      Api.videoIntro,
      queryParameters: await WbiSign.makSign({'bvid': entry.bvid}),
    );
    if (DownloadSync.isWall(GrpcReq.httpErrorCode(res.statusCode))) {
      throw SyncWall('HTTP ${res.statusCode}');
    }
    final data = res.data;
    if (data case {'code': final int code} when DownloadSync.isWall(code)) {
      throw SyncWall('$code ${data['message']}');
    }
    if (data case {'code': 0, 'data': final Map<String, dynamic> view}) {
      return view;
    }
    return null;
  }
}
