// LibrePili: 「同步弹幕和评论」's self-test (feature-logs/download-sync
// design §8): `--download-sync <multi-part bvid> [--season <bvid of a 合集
// video>] [--qn 16]`.
//
// The multi-part video (AC18, AC6): every part downloaded with 保存评论 off,
// then synced once — one comments request, every part holding the same
// comments; then its last part deleted and downloaded again with 保存评论
// on — its comments copied from the first part's, not asked for.
//
// The 合集 (AC4, AC14, AC2): its shortest multi-part episode (all parts) and
// its shortest single-part one downloaded — one group, the 合集's title, in
// its order; then their records' 合集 taken away and a sync — given back by
// the videos' own answers.
//
// The real requests go through; a counting wrapper says how many of each
// kind a sync made. A part of self_test.dart.
part of 'self_test.dart';

/// Counts what a sync asks for, then asks the real one.
final class _CountingSyncNetwork implements SyncNetwork {
  _CountingSyncNetwork(this._real);

  final SyncNetwork _real;
  final calls = <String, int>{};

  void _count(String kind) => calls[kind] = (calls[kind] ?? 0) + 1;

  @override
  Future<DmSegMobileReply> danmaku(
    BiliDownloadEntryInfo entry,
    Future<void> Function() beforeRequest,
  ) {
    _count('danmaku');
    return _real.danmaku(entry, () {
      _count('danmakuSegments');
      return beforeRequest();
    });
  }

  @override
  Future<List<Map<String, Object?>>?> comments(
    BiliDownloadEntryInfo entry,
    String folder,
    void Function() check,
    bool Function() cancelled,
  ) {
    _count('comments');
    return _real.comments(entry, folder, check, cancelled);
  }

  @override
  Future<Map<String, dynamic>?> view(BiliDownloadEntryInfo entry) {
    _count('view');
    return _real.view(entry);
  }
}

abstract final class _DlSync {
  static DownloadService get _service => Get.find<DownloadService>();

  /// `--download-sync-probe <bvid>`: read only — the video's 合集, and its
  /// episodes' parts and lengths (to pick a small one to download).
  static Future<Map<String, dynamic>> probe(String bvid) async {
    final res = await VideoHttp.videoIntro(bvid: bvid);
    if (res is! Success<VideoDetailData>) {
      return {'pass': false, 'error': 'videoIntro failed: $res'};
    }
    final season = res.response.ugcSeason;
    return {
      'pass': true,
      'bvid': bvid,
      'pages': res.response.pages?.length,
      'season': season == null
          ? null
          : {
              'id': season.id,
              'title': season.title,
              'sections': [
                for (final s in season.sections ?? const <SectionItem>[])
                  {
                    'id': s.id,
                    'title': s.title,
                    'episodes': [
                      for (final e in s.episodes ?? const <ugc.EpisodeItem>[])
                        {
                          'bvid': e.bvid,
                          'pages': e.pages?.length,
                          'seconds': e.arc?.duration,
                        },
                    ],
                  },
              ],
            },
    };
  }

  static Future<Map<String, dynamic>> run(
    String multi,
    String? season,
    int qn,
  ) async {
    await _service.waitForInitialization;
    final toasts = <String>[];
    // ignore: invalid_use_of_visible_for_testing_member
    final toastBefore = DownloadService.toastForTest;
    // ignore: invalid_use_of_visible_for_testing_member
    DownloadService.toastForTest = toasts.add;
    final out = <String, dynamic>{};
    try {
      out['multi'] = await _multi(multi, qn, toasts);
      if (season != null) out['season'] = await _season(season, qn, toasts);
    } finally {
      // ignore: invalid_use_of_visible_for_testing_member
      DownloadService.toastForTest = toastBefore;
      DownloadService.syncNetworkForTest = null;
    }
    out['pass'] =
        out['multi']?['pass'] == true &&
        (season == null || out['season']?['pass'] == true);
    return out;
  }

  /// [cids]' entries, listed or queued.
  static List<BiliDownloadEntryInfo> _ours(Set<int> cids) => [
    for (final e in [
      ..._service.waitDownloadQueue,
      ..._service.extrasQueue,
      ..._service.downloadList,
    ].whereType<BiliDownloadEntryInfo>())
      if (cids.contains(e.cid)) e,
  ];

  static bool _finished(BiliDownloadEntryInfo e) =>
      e.isCompleted && !e.extrasPending && !_service.isSavingExtras(e);

  /// Until each of [cids] is listed complete with its extras saved, or
  /// [deadline] passed; the listed ones.
  static Future<List<BiliDownloadEntryInfo>> _wait(
    Set<int> cids, {
    Duration deadline = const Duration(minutes: 25),
  }) async {
    final end = DateTime.now().add(deadline);
    while (DateTime.now().isBefore(end)) {
      final done = {
        for (final e in _ours(cids))
          if (_finished(e) && _service.downloadList.contains(e)) e.cid,
      };
      if (done.length == cids.length) break;
      await Future<void>.delayed(const Duration(seconds: 3));
    }
    return [
      for (final e in _service.downloadList.whereType<BiliDownloadEntryInfo>())
        if (cids.contains(e.cid)) e,
    ];
  }

  /// [entry]'s comments beside its video, as JSON; null without.
  static Map<String, dynamic>? _comments(BiliDownloadEntryInfo entry) {
    final file = DownloadExtras.commentsFileOf(entry);
    if (file == null || !file.existsSync()) return null;
    return DownloadExtras.readComments(file);
  }

  static List<Object?> _rpids(Map<String, dynamic>? json) => [
    for (final c in (json?['comments'] as List?) ?? const []) c['rpid'],
  ];

  static Future<void> _clean(Set<int> cids) async {
    for (final e in _ours(cids)) {
      await _service.deleteDownload(
        entry: e,
        removeList: true,
        removeQueue: true,
        deleteExported: true,
      );
    }
  }

  static Future<Map<String, dynamic>> _multi(
    String bvid,
    int qn,
    List<String> toasts,
  ) async {
    final res = await VideoHttp.videoIntro(bvid: bvid);
    if (res is! Success<VideoDetailData>) {
      return {'pass': false, 'error': 'videoIntro failed: $res'};
    }
    final detail = res.response;
    final pages = detail.pages!;
    final cids = {for (final p in pages) p.cid!};
    final quality = VideoQuality.fromCode(qn);
    await _clean(cids);

    // AC18: downloaded without comments, synced once
    await GStorage.setting.put(SettingBoxKey.dlSaveComments, false);
    for (final page in pages) {
      _service.downloadVideo(page, detail, null, quality);
    }
    var parts = await _wait(cids)
      ..sort((a, b) => a.sortKey.compareTo(b.sortKey));
    final before = parts.map(_comments).where((c) => c != null).length;
    final counting = _CountingSyncNetwork(_service.syncNetwork);
    DownloadService.syncNetworkForTest = counting;
    toasts.clear();
    final started = DateTime.now();
    await _service.syncEntries(parts);
    final took = DateTime.now().difference(started).inMilliseconds;
    final after = [for (final p in parts) _rpids(_comments(p))];
    final sameEverywhere =
        after.isNotEmpty &&
        after.first.isNotEmpty &&
        after.every(
          (r) => const ListEquality<Object?>().equals(r, after.first),
        );
    final danmakuFiles = parts
        .where(
          (p) => File(
            path.join(p.entryDirPath, PathUtils.danmakuName),
          ).existsSync(),
        )
        .length;
    final sync = {
      'calls': {...counting.calls},
      'toast': toasts.lastOrNull,
      'ms': took,
      'commentsBefore': before,
      'commentsAfter': after.map((r) => r.length).toList(),
      'sameEverywhere': sameEverywhere,
      'danmakuFiles': danmakuFiles,
    };

    // AC6: the last part again, with comments: copied from the first part's
    final last = parts.last;
    final first = parts.first;
    await _service.deleteDownload(
      entry: last,
      removeList: true,
      deleteExported: true,
    );
    await GStorage.setting.put(SettingBoxKey.dlSaveComments, true);
    final page = pages.firstWhere((p) => p.cid == last.cid);
    _service.downloadVideo(page, detail, null, quality);
    parts = await _wait(cids)
      ..sort((a, b) => a.sortKey.compareTo(b.sortKey));
    final again = parts.firstWhereOrNull((p) => p.cid == last.cid);
    final firstJson = _comments(first);
    final againJson = again == null ? null : _comments(again);
    final copied =
        againJson != null &&
        againJson['fetchedAt'] == firstJson?['fetchedAt'] &&
        againJson['title'] == again!.showTitle;
    final result = {
      'bvid': bvid,
      'parts': pages.length,
      'listed': parts.length,
      'sync': sync,
      'copy': {
        'copied': copied,
        'fetchedAt': againJson?['fetchedAt'],
        'firstFetchedAt': firstJson?['fetchedAt'],
        'rpids': _rpids(againJson).length,
      },
    };
    result['pass'] =
        parts.length == pages.length &&
        before == 0 &&
        counting.calls['comments'] == 1 &&
        counting.calls['danmaku'] == pages.length &&
        sameEverywhere &&
        danmakuFiles == pages.length &&
        sync['toast'] == '同步完成' &&
        copied;
    await _clean(cids);
    return result;
  }

  static Future<Map<String, dynamic>> _season(
    String bvid,
    int qn,
    List<String> toasts,
  ) async {
    final res = await VideoHttp.videoIntro(bvid: bvid);
    if (res is! Success<VideoDetailData>) {
      return {'pass': false, 'error': 'videoIntro failed: $res'};
    }
    final season = res.response.ugcSeason;
    final sections = season?.sections;
    final episodes = <ugc.EpisodeItem>[
      if (sections != null)
        for (final s in sections) ...?s.episodes,
    ];
    int length(ugc.EpisodeItem e) => e.arc?.duration ?? 1 << 30;
    final multis = episodes.where((e) => (e.pages?.length ?? 0) > 1).toList()
      ..sort((a, b) => length(a).compareTo(length(b)));
    final singles = episodes.where((e) => e.pages?.length == 1).toList()
      ..sort((a, b) => length(a).compareTo(length(b)));
    if (season == null || multis.isEmpty || singles.isEmpty) {
      return {
        'pass': false,
        'error': 'no 合集 with a multi-part and a single-part episode',
        'episodes': episodes.length,
      };
    }
    final multi = multis.first;
    final single = singles.first;
    final cids = {
      for (final p in multi.pages!) p.cid!,
      single.pages!.first.cid!,
    };
    final quality = VideoQuality.fromCode(qn);
    await _clean(cids);
    await GStorage.setting.put(SettingBoxKey.dlSaveComments, false);
    for (final p in multi.pages!) {
      _service.downloadVideo(
        p,
        null,
        multi,
        quality,
        ugcSeason: seasonRecordOf(season, multi.aid),
      );
    }
    _service.downloadVideo(
      single.pages!.first,
      null,
      single,
      quality,
      ugcSeason: seasonRecordOf(season, single.aid),
    );
    final entries = await _wait(cids);
    Map<String, dynamic> group() {
      final pages = buildDownloadPages(
        _service.downloadList.where(
          (e) => e is BiliDownloadEntryInfo && cids.contains(e.cid),
        ),
        badge: (_) => null,
      );
      final order = pages.length == 1
          ? ([...pages.first.entries]
                  ..sort((a, b) => a.sortKey.compareTo(b.sortKey)))
                .cast<BiliDownloadEntryInfo>()
                .map((e) => '${e.avid}/P${e.pageData?.page}')
                .toList()
          : null;
      final expected = [
        for (final e
            in [multi, single]..sort(
              (a, b) => episodes.indexOf(a).compareTo(episodes.indexOf(b)),
            ))
          for (final p in e == multi ? multi.pages! : [single.pages!.first])
            '${e.aid}/P${p.page}',
      ];
      return {
        'groups': pages.map((p) => p.pageId).toList(),
        'title': pages.firstOrNull?.title,
        'order': order,
        'ok':
            pages.length == 1 &&
            pages.first.pageId == 'ugcs_${season.id}' &&
            pages.first.title == season.title &&
            const ListEquality<String>().equals(order, expected),
        'expected': expected,
      };
    }

    final atDownload = group();
    // a download made before the record was kept: the 合集 taken away
    for (final e in entries) {
      e.ugcSeason = null;
      // ignore: invalid_use_of_visible_for_testing_member
      await _service.saveEntryForTest(e);
    }
    final counting = _CountingSyncNetwork(_service.syncNetwork);
    DownloadService.syncNetworkForTest = counting;
    toasts.clear();
    await _service.syncEntries(
      entries..sort((a, b) => a.cid.compareTo(b.cid)),
    );
    final afterSync = group();
    final onDisk = [
      for (final e in entries)
        (jsonDecode(
              File(
                path.join(e.entryDirPath, 'entry.json'),
              ).readAsStringSync(),
            ) as Map)[UgcSeasonRecord.jsonKey] !=
            null,
    ];
    final result = {
      'bvid': bvid,
      'season': {'id': season.id, 'title': season.title},
      'downloaded': entries.length,
      'atDownload': atDownload,
      'afterSync': afterSync,
      'onDisk': onDisk,
      'calls': {...counting.calls},
      'toast': toasts.lastOrNull,
    };
    result['pass'] =
        entries.length == cids.length &&
        atDownload['ok'] == true &&
        afterSync['ok'] == true &&
        onDisk.every((d) => d) &&
        // one answer per video, one comments request per video
        counting.calls['view'] == 2 &&
        counting.calls['comments'] == 2;
    await _clean(cids);
    return result;
  }
}
