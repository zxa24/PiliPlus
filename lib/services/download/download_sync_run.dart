part of 'download_service.dart';

/// LibrePili: 「同步弹幕和评论」 (feature-logs/download-sync design §6): the
/// danmaku and comments of downloaded bilibili videos fetched again and
/// merged into what was saved ([DownloadSync]), and a 合集 the record lacks
/// filled in. One video at a time, on the extras' chain (never at the same
/// time as a download's extras), paced; a delete stops it for that video, a
/// risk-control wall for this run and every run queued behind it.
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
    // from now until its end (a delete meanwhile is honoured, review 1
    // item 10)
    _syncRuns++;
    syncState.refresh();
    // a run that fails is caught here: the chain behind it always goes on
    final job = _extrasQueue = _extrasQueue
        .then((_) => _syncRun(todo))
        .catchError((Object e) {
          EventLog.add('download', 'sync run failed: $e');
        });
    return job;
  }

  /// [entry] as listed now: the same key in the same record folder (a
  /// re-read of the list makes new objects, review 1 item 10); null when it
  /// is listed no more.
  BiliDownloadEntryInfo? _listedAs(BiliDownloadEntryInfo entry) {
    final folder = DownloadService._folderKey(entry.entryDirPath);
    for (final e in downloadList) {
      if (e is BiliDownloadEntryInfo &&
          e.key == entry.key &&
          DownloadService._folderKey(e.entryDirPath) == folder) {
        return e;
      }
    }
    return null;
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
    final keys = {for (final e in todo) e.key};
    // once per video: its answer for the 合集 (its comments: once across
    // the runs, [_syncCommentsDone])
    final views = <int, Map<String, dynamic>?>{};
    var done = 0, failed = 0, gone = 0, started = false;
    // a wall met before this run began (another run's): dropped, that run
    // has said so
    final dropped = _syncWalled;
    SyncWall? wall;
    try {
      for (final original in todo) {
        if (_syncWalled) break;
        final key = original.key;
        if (_syncCancelled.contains(key)) {
          state.queued.remove(key);
          syncState.refresh();
          continue;
        }
        if (started) await Future<void>.delayed(pauses.between);
        // deleted during the pause, or the list read again meanwhile
        final entry = _listedAs(original);
        if (_syncWalled || _syncCancelled.contains(key) || entry == null) {
          if (entry == null && !_syncCancelled.contains(key)) gone++;
          state.queued.remove(key);
          syncState.refresh();
          continue;
        }
        started = true;
        state
          ..queued.remove(key)
          ..current = key
          ..step = null;
        syncState.refresh();
        final job = _syncOne(entry, network, views, pauses.requests);
        _syncCurrentKey = key;
        _syncCurrentJob = job.then((_) {}, onError: (_) {});
        try {
          failed += await job;
          done++;
        } on SyncWall catch (e) {
          wall = e;
          _syncWalled = true;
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
    } finally {
      // whatever ended it, nothing of this run is left waiting or running
      // (review 1 item 10)
      state.queued.removeAll(keys);
      if (keys.contains(state.current)) {
        state
          ..current = null
          ..step = null;
      }
      // this run's are no longer shown as done (review 2 item 16), but for
      // those another run still has queued: their group's n/N goes on
      state.finished.removeWhere((k) => keys.contains(k) && !state.pending(k));
      if (--_syncRuns == 0) {
        state.finished.clear();
        _syncCancelled.clear();
        _syncCommentsDone.clear();
        _syncWalled = false;
      }
      syncState.refresh();
    }
    flagNotifier.refresh();
    if (dropped) return;
    final toast = DownloadService.toastForTest ?? SmartDialog.showToast;
    if (wall != null) {
      toast('触发风控，同步已停止（已完成$done个）');
      return;
    }
    toast(
      [
        if (failed > 0) '同步完成，$failed项失败' else '同步完成',
        if (gone > 0) '$gone个已不在列表中',
      ].join('，'),
    );
  }

  /// [entry]'s danmaku, its video's comments (unless another part did them
  /// since the runs began: [_syncCommentsDone], by aid) and its 合集.
  /// Returns how many writes failed (each leaves its files as they were);
  /// throws [SyncWall] at a wall, [_SyncCancelled] once [entry] is deleted.
  Future<int> _syncOne(
    BiliDownloadEntryInfo entry,
    SyncNetwork network,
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
    Future<void> step(String name, Future<int> Function() body) async {
      check();
      syncState.value.step = name;
      syncState.refresh();
      try {
        failed += await body();
      } on SyncWall {
        rethrow;
      } on _SyncCancelled {
        rethrow;
      } catch (e) {
        failed++;
        EventLog.add('download', '${entry.logLabel}: sync $name failed: $e');
      }
    }

    await step('弹幕', () => _syncDanmaku(entry, network, check, pause));
    // the comments need the folder beside the video (design §1.3: none
    // without one); one video's parts share them (D2)
    if (entry.mergedPath != null && _syncCommentsDone.add(entry.avid)) {
      try {
        await Future<void>.delayed(pause);
        await step('评论', () => _syncComments(entry, network, check));
      } on _SyncCancelled {
        // this part deleted meanwhile: another part of the video does them
        // (review 2 item 10)
        _syncCommentsDone.remove(entry.avid);
        rethrow;
      }
    }
    if (entry.ep == null) {
      if (!views.containsKey(entry.avid)) await Future<void>.delayed(pause);
      await step('合集', () => _syncSeason(entry, network, check, views));
    }
    return failed;
  }

  /// Writes into [part]'s folders ([body]), known to a delete of [part]
  /// meanwhile, which waits for it (review 1 item 8). Throws
  /// [_PartCancelled] instead once [part] is being deleted.
  Future<T> _partWrite<T>(
    DownloadEntry part,
    Future<T> Function() body,
  ) async {
    if (_syncCancelled.contains(part.key)) throw const _PartCancelled();
    final writing = Completer<void>();
    _syncPartWrites[part.key] = writing.future;
    try {
      await DownloadService.syncPartWriteGateForTest?.call(part);
      if (_syncCancelled.contains(part.key)) throw const _PartCancelled();
      return await body();
    } finally {
      if (identical(_syncPartWrites[part.key], writing.future)) {
        _syncPartWrites.remove(part.key);
      }
      writing.complete();
    }
  }

  /// The danmaku merged into `danmaku.pb` (and its count into the record),
  /// then `.danmaku.xml` / `.ass` beside the video rewritten where they are
  /// or are wanted. A rewrite that fails counts as a failure, the other is
  /// still tried; the next sync writes them again (review 1 item 6).
  Future<int> _syncDanmaku(
    BiliDownloadEntryInfo entry,
    SyncNetwork network,
    void Function() check,
    Duration pause,
  ) async {
    var firstRequest = true;
    final fresh = await network.danmaku(entry, () async {
      check();
      if (!firstRequest) await Future<void>.delayed(pause);
      firstRequest = false;
      check();
    });
    check();
    final file = File(path.join(entry.entryDirPath, PathUtils.danmakuName));
    // an old file that cannot be read is not written over
    final old = file.existsSync()
        ? DmSegMobileReply.fromBuffer(await file.readAsBytes())
        : DmSegMobileReply();
    final merged = DownloadSync.mergeDanmaku(old, fresh);
    check();
    await writeBytesAtomic(file, merged.writeToBuffer());
    var failed = 0;
    if (entry.danmakuCount != merged.elems.length) {
      entry.danmakuCount = merged.elems.length;
      try {
        await _saveEntry(entry);
      } catch (e) {
        failed++;
        EventLog.add('download', '${entry.logLabel}: count not saved: $e');
      }
    }
    // the files beside the video, where there are or are wanted
    final video = entry.mergedPath;
    if (video == null || !File(video).parent.existsSync()) return failed;
    final folder = path.dirname(video);
    final base = path.basenameWithoutExtension(video);
    Future<void> rewrite(File file, bool wanted, String Function() text) async {
      if (!file.existsSync() && !wanted) return;
      check();
      try {
        await writeTextAtomic(file, text());
      } catch (e) {
        failed++;
        EventLog.add('download', '${entry.logLabel}: ${file.path}: $e');
      }
    }

    await rewrite(
      File(path.join(folder, '$base${DownloadExtras.xmlSuffix}')),
      Pref.dlSaveDanmakuXml,
      () => DownloadExtras.danmakuToXml(merged.elems, cid: entry.cid),
    );
    await rewrite(
      File(path.join(folder, '$base${DownloadExtras.assSuffix}')),
      Pref.dlSaveDanmakuAss,
      () => DownloadExtras.danmakuToAss(merged.elems, title: entry.showTitle),
    );
    if (failed == 0) {
      try {
        await DownloadExtras.writeInfo(entry, folder, strict: true);
      } catch (e) {
        // counted; the next sync writes it again (review 2 item 4)
        failed++;
        EventLog.add(
          'download',
          '${entry.logLabel}: ${DownloadExtras.infoName}: $e',
        );
      }
    }
    return failed;
  }

  /// The listed parts of [entry]'s video (it among them).
  List<BiliDownloadEntryInfo> _partsOf(BiliDownloadEntryInfo entry) => [
    entry,
    ...downloadList.whereType<BiliDownloadEntryInfo>().where(
      (e) => e.avid == entry.avid && e.key != entry.key,
    ),
  ];

  /// The video's comments fetched once (images into the first listed part
  /// that still has its folder beside the video, review 2 item 11; none
  /// fetched when no part has one), merged with what its parts saved, and
  /// the one file written to every part beside its video (design §5.2,
  /// D2). A part whose comments file cannot be read for the merge is left
  /// as it is and counted (review 1 item 1). Returns the failures.
  ///
  /// At the cost of one video, not one per part (review 2 item 7): the
  /// parts' files are told apart by their heads ([CommentFiles.head]),
  /// copies of one file read once; reading, merging and encoding run off
  /// the UI thread, once; every part is written from the same bytes.
  Future<int> _syncComments(
    BiliDownloadEntryInfo entry,
    SyncNetwork network,
    void Function() check,
  ) async {
    final parts = [
      for (final p in _partsOf(entry))
        if (p.mergedPath case final video? when File(video).parent.existsSync())
          p,
    ];
    if (parts.isEmpty) return 0;
    final folder = path.dirname(parts.first.mergedPath!);
    final fresh = await network.comments(entry, folder, check, () {
      try {
        check();
        return false;
      } on _SyncCancelled {
        return true;
      }
    });
    check();
    // the parts' files, one per distinct content, newest first
    final byContent =
        <String, ({String file, DateTime at, List<DownloadKey> parts})>{};
    for (final p in parts) {
      final file = DownloadExtras.commentsFileOf(p)!;
      if (!file.existsSync()) continue;
      final head = CommentFiles.head(file);
      final same = head?.sameAs ?? file.path;
      final at = head?.fetchedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      (byContent[same] ??= (file: file.path, at: at, parts: [])).parts.add(
        p.key,
      );
    }
    final distinct = byContent.values.toList()
      ..sort((a, b) => b.at.compareTo(a.at));
    final fields = DownloadExtras.commentsJson(entry, const [])
      ..remove('title')
      ..remove('count')
      ..remove('comments');
    final merged = await CommentFiles.merge(
      fresh: fresh,
      files: [for (final d in distinct) d.file],
      fields: fields,
    );
    check();
    final unreadable = <DownloadKey>{
      for (final d in distinct)
        if (merged.unreadable.contains(d.file)) ...d.parts,
    };
    for (final d in distinct) {
      if (merged.unreadable.contains(d.file)) {
        EventLog.add('download', '${d.file}: comments kept as they are');
      }
    }
    final from = [
      folder,
      for (final d in distinct)
        if (!merged.unreadable.contains(d.file)) path.dirname(d.file),
    ];
    final listings = <String, Set<String>>{};
    var failed = unreadable.length;
    for (final p in parts) {
      if (unreadable.contains(p.key)) continue;
      final video = p.mergedPath!;
      try {
        await _partWrite(
          p,
          () => DownloadExtras.writeEncodedComments(
            merged.comments,
            from: from,
            folder: path.dirname(video),
            base: path.basenameWithoutExtension(video),
            title: p.showTitle,
            listings: listings,
            check: () {
              check();
              if (_syncCancelled.contains(p.key)) {
                throw const _PartCancelled();
              }
            },
          ),
        );
      } on _PartCancelled {
        // that part is being deleted: nothing more written into it
      } on _SyncCancelled {
        rethrow;
      } catch (e) {
        failed++;
        EventLog.add('download', '${p.logLabel}: comments not written: $e');
      }
    }
    return failed;
  }

  /// The 合集 of [entry]'s video, as its answer says, set on each listed
  /// part of it whose record lacks it, has it otherwise, or has it only in
  /// memory ([BiliDownloadEntryInfo.inferredSeason], review 2 item 3):
  /// saved, and the record's copy beside the video. One whose last save or
  /// copy failed is written again (review 2 item 4). The answer is asked
  /// for once per video; one that fails is counted once (review 2 item
  /// 12), the video's other parts then pass over the step.
  Future<int> _syncSeason(
    BiliDownloadEntryInfo entry,
    SyncNetwork network,
    void Function() check,
    Map<int, Map<String, dynamic>?> views,
  ) async {
    if (views.containsKey(entry.avid) && views[entry.avid] == null) return 0;
    final Map<String, dynamic>? view;
    try {
      view = views[entry.avid] ??= await network.view(entry);
    } on SyncWall {
      rethrow;
    } catch (_) {
      views[entry.avid] = null;
      rethrow;
    }
    if (view == null) {
      views[entry.avid] = null;
      throw StateError('no answer for the video');
    }
    var failed = 0;
    for (final p in _partsOf(entry)) {
      if (p.ep != null || _syncCancelled.contains(p.key)) continue;
      final before = p.ugcSeason;
      // the answer has none for it: a record only inferred is not saved
      if (DownloadExtras.takeSeason(p, view) == null) continue;
      p.inferredSeason = null;
      if (p.ugcSeason == before && !p.seasonUnsaved && !p.infoUnwritten) {
        continue;
      }
      check();
      try {
        await _partWrite(p, () async {
          if (p.seasonUnsaved) await _saveEntry(p);
          if (p.mergedPath case final video?
              when File(video).parent.existsSync()) {
            await DownloadExtras.writeInfo(
              p,
              path.dirname(video),
              strict: true,
            );
          }
        });
      } on _PartCancelled {
        // being deleted
      } catch (e) {
        failed++;
        EventLog.add('download', '${p.logLabel}: 合集 not saved: $e');
      }
    }
    return failed;
  }
}

final class _SyncCancelled implements Exception {
  const _SyncCancelled();
}

/// A part of the video being synced is being deleted: nothing more is
/// written into its folders.
final class _PartCancelled implements Exception {
  const _PartCancelled();
}

/// The requests a sync makes (design §6), with a wall seen in each.
final class _BiliSyncNetwork implements SyncNetwork {
  _BiliSyncNetwork(this._service);

  final DownloadService _service;

  @override
  Future<DmSegMobileReply> danmaku(
    BiliDownloadEntryInfo entry,
    Future<void> Function() beforeRequest,
  ) => _service._fetchDanmaku(
    entry,
    stopAtWall: true,
    beforeRequest: beforeRequest,
  );

  @override
  Future<List<Map<String, Object?>>> comments(
    BiliDownloadEntryInfo entry,
    String folder,
    void Function() check,
    bool Function() cancelled,
  ) async => (await DownloadExtras.fetchComments(
    entry,
    folder,
    check: check,
    cancelled: cancelled,
    strict: true,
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
