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
    // this run's own registrations: its cleanup removes only these (review
    // 5 item 3)
    final run = Object();
    for (final e in todo) {
      _syncQueuedBy[e.key] = run;
      state
        ..queued.add(e.key)
        ..finished.remove(e.key);
      _syncCancelled.remove(e.key);
      _syncAidOf[e.key] = e.avid;
      // synced again: its comments are fetched again (review 4 item 8); a
      // part new to them still gets them as they are
      if (_syncedComments[e.avid]?.dealtWith(e.key) ?? false) {
        _syncedComments.remove(e.avid);
      }
    }
    // from now until its end (a delete meanwhile is honoured, review 1
    // item 10)
    _syncRuns++;
    syncState.refresh();
    // a run that fails is caught here: the chain behind it always goes on
    // a wall met after this is queued drops it; one met before does not
    // (review 3 item 10)
    final wallGen = _syncWallGen;
    final job = _extrasQueue = _extrasQueue
        .then((_) => _syncRun(todo, wallGen, run))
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

  /// [entry] as listed now ([_listedAs]), with what this app changed on
  /// [entry] carried over when the list made a new object for it (review 3
  /// item 4: a save of the new one must not write the old state).
  BiliDownloadEntryInfo? _relisted(BiliDownloadEntryInfo entry) {
    final listed = _listedAs(entry);
    listed?.takeRecordStateOf(entry);
    return listed;
  }

  Future<void> _syncRun(
    List<BiliDownloadEntryInfo> todo,
    int wallGen,
    Object run,
  ) async {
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
    // the runs, [_syncedComments])
    final views = <int, Map<String, dynamic>?>{};
    var done = 0, failed = 0, gone = 0;
    // [key] out of the queue, if this run queued it (another may have since,
    // review 5 item 3); an aid none of whose parts is left waiting lets go
    // of its comments (review 5 item 2)
    void unqueue(DownloadKey key) {
      if (identical(_syncQueuedBy[key], run)) {
        _syncQueuedBy.remove(key);
        state.queued.remove(key);
      }
      _releaseSyncedBodies();
    }

    // a wall met since this run was queued (another run's): dropped, that
    // run has said so
    bool walled() => _syncWallGen != wallGen;
    SyncWall? wall;
    try {
      for (final original in todo) {
        if (walled()) break;
        final key = original.key;
        if (_syncCancelled.contains(key)) {
          unqueue(key);
          syncState.refresh();
          continue;
        }
        // the pause since the last request of any run, not only of this
        // one (review 5 item 5)
        if (_syncLastRequestAt case final last?) {
          final wait = pauses.between - DateTime.now().difference(last);
          if (wait > Duration.zero) await Future<void>.delayed(wait);
        }
        // deleted during the pause, or the list read again meanwhile
        final entry = _listedAs(original);
        if (walled() || _syncCancelled.contains(key) || entry == null) {
          if (entry == null && !_syncCancelled.contains(key)) gone++;
          unqueue(key);
          syncState.refresh();
          continue;
        }
        state.current = key;
        unqueue(key);
        state.step = null;
        syncState.refresh();
        final job = _syncOne(entry, network, views, pauses.requests);
        _syncCurrentKey = key;
        _syncCurrentJob = job.then((_) {}, onError: (_) {});
        try {
          failed += await job;
          done++;
        } on SyncWall catch (e) {
          wall = e;
          _syncWallGen++;
          EventLog.add('download', '${entry.logLabel}: sync stopped: $e');
        } on _FolderGone {
          // gone without a delete (a drive unplugged): failed, not deleted
          // (review 5 item 10)
          failed++;
          EventLog.add('download', '${entry.logLabel}: sync failed: no folder');
        } on _SyncCancelled {
          // deleted: nothing more written for it
        } catch (e) {
          failed++;
          EventLog.add('download', '${entry.logLabel}: sync failed: $e');
        } finally {
          _syncLastRequestAt = DateTime.now();
          _syncCurrentKey = null;
          _syncCurrentJob = null;
          state
            ..current = null
            ..step = null
            ..finished.add(key);
          _releaseSyncedBodies();
          syncState.refresh();
        }
      }
    } finally {
      // whatever ended it, nothing of this run is left waiting or running
      // (review 1 item 10); another run's registrations of the same keys
      // stay (review 5 item 3)
      keys.forEach(unqueue);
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
        _syncedComments.clear();
        _syncAidOf.clear();
        _syncQueuedBy.clear();
        _syncCancelGen.clear();
      }
      syncState.refresh();
    }
    flagNotifier.refresh();
    final toast = DownloadService.toastForTest ?? SmartDialog.showToast;
    if (wall != null) {
      toast('触发风控，同步已停止（已完成$done个）');
      return;
    }
    if (walled()) return;
    toast(
      [
        // none got through (all deleted, gone or failed): not 「完成」
        // (review 3 item 11)
        if (done == 0)
          failed > 0 ? '同步失败' : '未同步任何视频'
        else if (failed > 0)
          '同步完成，$failed项失败'
        else
          '同步完成',
        if (gone > 0) '$gone个已不在列表中',
      ].join('，'),
    );
  }

  /// [entry]'s danmaku, its video's comments (fetched once since the runs
  /// began: [_syncedComments]) and its 合集. Returns how many writes failed
  /// (each leaves its files as they were); throws [SyncWall] at a wall,
  /// [_SyncCancelled] once [entry] is deleted.
  ///
  /// [entry] is looked up in the list again after each wait ([live]): a
  /// re-read of the list meanwhile makes a new object, which takes what
  /// this sync changed (review 3 item 4).
  Future<int> _syncOne(
    BiliDownloadEntryInfo entry,
    SyncNetwork network,
    Map<int, Map<String, dynamic>?> views,
    Duration pause,
  ) async {
    void check() {
      if (_syncCancelled.contains(entry.key)) throw const _SyncCancelled();
      if (!Directory(entry.entryDirPath).existsSync()) {
        throw const _FolderGone();
      }
    }

    var current = entry;
    BiliDownloadEntryInfo live() => current = _relisted(current) ?? current;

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

    await step('弹幕', () => _syncDanmaku(live, network, check, pause));
    // the comments need the folder beside the video (design §1.3: none
    // without one); one video's parts share them (D2)
    if (entry.mergedPath != null) {
      await step('评论', () => _syncComments(live, network, check, pause));
    }
    if (entry.ep == null) {
      if (!views.containsKey(entry.avid)) await Future<void>.delayed(pause);
      await step('合集', () => _syncSeason(live(), network, check, views));
    }
    live();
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
    BiliDownloadEntryInfo Function() live,
    SyncNetwork network,
    void Function() check,
    Duration pause,
  ) async {
    var entry = live();
    var firstRequest = true;
    final fresh = await network.danmaku(entry, () async {
      check();
      if (!firstRequest) await Future<void>.delayed(pause);
      firstRequest = false;
      check();
    });
    check();
    final file = File(path.join(entry.entryDirPath, PathUtils.danmakuName));
    // an old file that cannot be read is not written over; without one,
    // the `.danmaku.xml` beside the video holds what was saved (review 3
    // item 9)
    final old = file.existsSync()
        ? DmSegMobileReply.fromBuffer(await file.readAsBytes())
        : DmSegMobileReply(elems: await _savedXmlDanmaku(entry));
    final merged = DownloadSync.mergeDanmaku(old, fresh);
    check();
    await writeBytesAtomic(file, merged.writeToBuffer());
    var failed = 0;
    // saved until a save gets it on disk (review 3 item 7)
    entry = live()..setDanmakuCount(merged.elems.length);
    if (entry.recordUnsaved) {
      try {
        await _saveEntry(entry);
      } catch (e) {
        failed++;
        EventLog.add('download', '${entry.logLabel}: count not saved: $e');
      }
      entry = live();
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
        await DownloadExtras.writeInfo(live(), folder, strict: true);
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

  /// The danmaku of [entry]'s `.danmaku.xml` beside its video, none when
  /// there is no such file. Throws unless the whole file reads, every
  /// danmaku in it ([DownloadExtras.xmlToDanmakuStrict], review 4 item 3):
  /// nothing is written over then.
  Future<List<DanmakuElem>> _savedXmlDanmaku(
    BiliDownloadEntryInfo entry,
  ) async {
    final video = entry.mergedPath;
    if (video == null) return const [];
    final xml = File(
      path.join(
        path.dirname(video),
        '${path.basenameWithoutExtension(video)}${DownloadExtras.xmlSuffix}',
      ),
    );
    if (!xml.existsSync()) return const [];
    final elems = DownloadExtras.xmlToDanmakuStrict(await xml.readAsString());
    if (elems == null) throw FormatException('danmaku not read: ${xml.path}');
    return elems;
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
  /// as it is and counted (review 1 item 1). Comments closed by the
  /// uploader: nothing written, nothing failed (review 4 item 7). Returns
  /// the failures.
  ///
  /// At the cost of one video, not one per part (review 2 item 7): read,
  /// merged and encoded off the UI thread, once, a copy of a content read
  /// before passed over ([CommentFiles.merge], review 3 item 2); every
  /// part written from the same bytes, every readable part's images a
  /// source (review 3 item 3).
  ///
  /// Once merged, the result is kept for the session ([_syncedComments],
  /// review 3 item 6, review 4 item 1): every part it has dealt with —
  /// written, left alone as unreadable, or whose write failed — is passed
  /// over from then on; a part new to it gets it with no fetch, unless
  /// that part holds a readable file of comments it has not seen, which
  /// are fetched and merged again then.
  Future<int> _syncComments(
    BiliDownloadEntryInfo Function() live,
    SyncNetwork network,
    void Function() check,
    Duration pause,
  ) async {
    final entry = live();
    final parts = [
      for (final p in _partsOf(entry))
        if (p.mergedPath case final video? when File(video).parent.existsSync())
          p,
    ];
    if (parts.isEmpty) return 0;
    try {
      if (_syncedComments[entry.avid] case final synced?) {
        if (await _fromSynced(synced, parts, check) case final failed?) {
          return failed;
        }
      }
      return await _fetchComments(entry, parts, network, check, pause);
    } finally {
      _releaseSyncedBodies();
    }
  }

  /// The parts [synced] has not dealt with, given it: written from it (no
  /// fetch), passed over when they already hold it, left alone (and
  /// counted) when their file does not read. Returns the failures; null
  /// when one holds a readable file [synced] has not seen, or when no copy
  /// of it is left to write from: fetched again then.
  Future<int?> _fromSynced(
    _SyncedComments synced,
    List<BiliDownloadEntryInfo> parts,
    void Function() check,
  ) async {
    if (synced.closed) {
      synced.written.addAll(parts.map((p) => p.key));
      return 0;
    }
    var failed = 0;
    final toWrite = <BiliDownloadEntryInfo>[];
    for (final p in parts) {
      if (synced.dealtWith(p.key)) continue;
      final file = DownloadExtras.commentsFileOf(p)!;
      if (!file.existsSync()) {
        toWrite.add(p);
        continue;
      }
      final look = await CommentFiles.inspect(file.path);
      check();
      if (look.hash == synced.hash) {
        synced.written.add(p.key);
      } else if (!look.readable) {
        synced.unreadable.add(p.key);
        failed++;
        EventLog.add('download', '${file.path}: comments kept as they are');
      } else {
        return null;
      }
    }
    if (toWrite.isEmpty) return failed;
    final comments = synced.comments ??= await _syncedBodyFromParts(synced);
    if (comments == null) return null;
    return failed +
        await _writeSyncedComments(synced, comments, toWrite, [
          // as in [_fetchComments]: not those whose comments did not read
          // (review 5 item 9)
          for (final p in parts)
            if (!synced.unreadable.contains(p.key)) path.dirname(p.mergedPath!),
        ], check);
  }

  /// [synced]'s comments read back from a part that got them (its body is
  /// let go once no part of the video is queued, review 4 item 5): the
  /// first copy whose content is still [synced]'s; null when none is.
  Future<EncodedComments?> _syncedBodyFromParts(_SyncedComments synced) async {
    // a copy: the list can change during the reads (review 5 item 4)
    for (final e in [...downloadList.whereType<BiliDownloadEntryInfo>()]) {
      if (!synced.written.contains(e.key)) continue;
      final file = DownloadExtras.commentsFileOf(e);
      if (file == null || !file.existsSync()) continue;
      await DownloadService.syncReadBackGateForTest?.call();
      final encoded = await CommentFiles.reencode(file.path);
      if (encoded != null && encoded.hash == synced.hash) return encoded;
    }
    return null;
  }

  /// The merged comments of each video none of whose parts is queued or
  /// being synced let go of (only what tells its parts apart is kept,
  /// review 4 item 5); called whenever a key leaves the queue or ends
  /// (review 5 item 2: also one that skips the comments, is cancelled or
  /// deleted, or fails).
  void _releaseSyncedBodies() {
    final state = syncState.value;
    final waiting = {
      for (final key in [...state.queued, ?state.current]) ?_syncAidOf[key],
    };
    for (final MapEntry(key: avid, value: synced) in _syncedComments.entries) {
      if (!waiting.contains(avid)) synced.comments = null;
    }
  }

  /// The video's comments fetched, merged with its [parts]' files, and
  /// written to them; remembered in [_syncedComments].
  Future<int> _fetchComments(
    BiliDownloadEntryInfo entry,
    List<BiliDownloadEntryInfo> parts,
    SyncNetwork network,
    void Function() check,
    Duration pause,
  ) async {
    await Future<void>.delayed(pause);
    check();
    // its images go into this part's folder: a delete of it waits for them
    // and stops them (review 3 item 5)
    final target = parts.first;
    void guard() {
      check();
      if (_syncCancelled.contains(target.key)) throw const _PartCancelled();
    }

    final folder = path.dirname(target.mergedPath!);
    final List<Map<String, Object?>>? fresh;
    try {
      fresh = await _partWrite(
        target,
        () => network.comments(entry, folder, guard, () {
          try {
            guard();
            return false;
          } catch (_) {
            return true;
          }
        }),
      );
    } on _PartCancelled {
      // that part is being deleted: nothing merged, the video's next part
      // does them
      return 0;
    }
    // deleted as the fetch ended: its images went with it
    if (_syncCancelled.contains(target.key)) return 0;
    check();
    if (fresh == null) {
      // closed: the files stay as they are, for every part
      _syncedComments[entry.avid] = _SyncedComments.closed()
        ..written.addAll(parts.map((p) => p.key));
      return 0;
    }
    // the parts' files, the newest first
    final saved = <({String file, DateTime at, BiliDownloadEntryInfo part})>[
      for (final p in parts)
        if (DownloadExtras.commentsFileOf(p)! case final file
            when file.existsSync())
          (
            file: file.path,
            at:
                CommentFiles.head(file)?.fetchedAt ??
                DateTime.fromMillisecondsSinceEpoch(0),
            part: p,
          ),
    ]..sort((a, b) => b.at.compareTo(a.at));
    final fields = DownloadExtras.commentsJson(entry, const [])
      ..remove('title')
      ..remove('count')
      ..remove('comments');
    final merged = await CommentFiles.merge(
      fresh: fresh,
      files: [for (final s in saved) s.file],
      fields: fields,
    );
    check();
    final unreadable = <DownloadKey>{
      for (final s in saved)
        if (merged.unreadable.contains(s.file)) s.part.key,
    };
    for (final file in merged.unreadable) {
      EventLog.add('download', '$file: comments kept as they are');
    }
    final synced = _syncedComments[entry.avid] = _SyncedComments(
      merged.comments,
    )..unreadable.addAll(unreadable);
    // every part's images, but those whose comments did not read
    final from = [
      folder,
      for (final p in parts)
        if (!unreadable.contains(p.key)) path.dirname(p.mergedPath!),
    ];
    return unreadable.length +
        await _writeSyncedComments(
          synced,
          merged.comments,
          [
            for (final p in parts)
              if (!unreadable.contains(p.key)) p,
          ],
          from,
          check,
        );
  }

  /// [comments] (what [synced] holds) written to each of [parts] beside its
  /// video (images taken from [from]); each written, or whose write failed,
  /// is remembered. Returns the failures.
  Future<int> _writeSyncedComments(
    _SyncedComments synced,
    EncodedComments comments,
    List<BiliDownloadEntryInfo> parts,
    List<String> from,
    void Function() check,
  ) async {
    final listings = <String, Set<String>>{};
    var failed = 0;
    for (final p in parts) {
      final video = p.mergedPath!;
      try {
        await _partWrite(
          p,
          () => DownloadExtras.writeEncodedComments(
            comments,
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
        synced.written.add(p.key);
      } on _PartCancelled {
        // that part is being deleted: nothing more written into it
      } on _SyncCancelled {
        rethrow;
      } catch (e) {
        failed++;
        // the next sync writes it again; this one passes it over
        synced.failed.add(p.key);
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
    for (final part in _partsOf(entry)) {
      // as listed now: the list can be read again during a save (review 3
      // item 4)
      final p = _relisted(part);
      if (p == null || p.ep != null || _syncCancelled.contains(p.key)) {
        continue;
      }
      final before = p.ugcSeason;
      // the answer has none for it: a record only inferred is not saved
      if (DownloadExtras.takeSeason(p, view) == null) continue;
      p.inferredSeason = null;
      if (p.ugcSeason == before && !p.recordUnsaved && !p.infoUnwritten) {
        continue;
      }
      check();
      try {
        await _partWrite(p, () async {
          if (p.recordUnsaved) await _saveEntry(p);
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
      _relisted(p);
    }
    return failed;
  }
}

/// A video's comments as a sync merged them, and the parts that got them
/// ([DownloadService._syncedComments]).
final class _SyncedComments {
  _SyncedComments(EncodedComments this.comments)
    : hash = comments.hash,
      closed = false;

  /// The video's comments are closed: nothing to write to any part.
  _SyncedComments.closed() : comments = null, hash = null, closed = true;

  /// The file, held while a part of the video is still queued (review 4
  /// item 5); read back from a part that got it after that.
  EncodedComments? comments;

  /// [CommentFiles.contentHash] of what was written.
  final Digest? hash;
  final bool closed;

  /// The parts that got it (or already held it), those whose file did not
  /// read (left as they are), and those whose write failed (the next sync
  /// writes them): each dealt with, none fetches again (review 4 item 1).
  final written = <DownloadKey>{};
  final unreadable = <DownloadKey>{};
  final failed = <DownloadKey>{};

  bool dealtWith(DownloadKey key) =>
      written.contains(key) || unreadable.contains(key) || failed.contains(key);
}

final class _SyncCancelled implements Exception {
  const _SyncCancelled();
}

/// The entry's folder is gone without a delete (a drive unplugged): it
/// stops like a cancel, and counts as a failure (review 5 item 10).
final class _FolderGone extends _SyncCancelled {
  const _FolderGone();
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
  Future<List<Map<String, Object?>>?> comments(
    BiliDownloadEntryInfo entry,
    String folder,
    void Function() check,
    bool Function() cancelled,
  ) async {
    try {
      return (await DownloadExtras.fetchComments(
        entry,
        folder,
        check: check,
        cancelled: cancelled,
        strict: true,
      )).items;
    } on CommentsClosed {
      return null;
    }
  }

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
