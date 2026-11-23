import 'dart:async';

import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';
import 'package:PiliPlus/models_new/download/download_info.dart';
import 'package:PiliPlus/pages/common/multi_select/base.dart'
    show BaseMultiSelectMixin;
import 'package:PiliPlus/pages/download/delete_dialog.dart';
import 'package:PiliPlus/services/download/download_service.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';

class DownloadPageController extends GetxController
    with BaseMultiSelectMixin<DownloadPageInfo> {
  final _downloadService = Get.find<DownloadService>();
  final pages = RxList<DownloadPageInfo>();
  final flag = RxInt(0);

  @override
  List<DownloadPageInfo> get list => pages;
  @override
  RxList<DownloadPageInfo> get state => pages;

  @override
  void onInit() {
    super.onInit();
    _loadList();
    _downloadService.flagNotifier.add(_loadList);
  }

  @override
  void onClose() {
    _downloadService.flagNotifier.remove(_loadList);
    super.onClose();
  }

  Future<void> _loadList() async {
    await _downloadService.waitForInitialization;
    if (isClosed) return;
    if (_downloadService.downloadList.isEmpty) {
      pages.clear();
      rxCount.value = 0;
      enableMultiSelect.value = false;
      return;
    }
    final list = buildDownloadPages(
      // listed as downloading until its comments etc. are saved
      _downloadService.downloadList.where(
        (e) => !_downloadService.isSavingExtras(e),
      ),
      badge: (e) => _downloadService.platformOf(e).groupBadge(e),
    );
    if (enableMultiSelect.value) {
      // the items are rebuilt here: carry the selection over by pageId, so
      // the count keeps matching the ticks — or by an entry in it: a sync
      // can move a group's entries to another id (review 1 item 9)
      final checked = {
        for (final page in pages)
          if (page.checked) page.pageId,
      };
      final checkedKeys = {
        for (final page in pages)
          if (page.checked) ...page.entries.map((e) => e.key),
      };
      int count = 0;
      for (final page in list) {
        if (checked.contains(page.pageId) ||
            page.entries.any((e) => checkedKeys.contains(e.key))) {
          page.checked = true;
          count++;
        }
      }
      rxCount.value = count;
      if (count == 0) {
        enableMultiSelect.value = false;
      }
    }
    pages.value = list;
    flag.value++;
  }

  @override
  Future<void> onRemove() async {
    final allChecked = this.allChecked.toList();
    final deleteExported = await showDeleteDownloadDialog(
      Get.context!,
      title: '确定删除选中视频？',
      exportOption: allChecked.any(
        (page) => page.entries.any((e) => e.mergedPath != null),
      ),
    );
    if (deleteExported == null) return;
    SmartDialog.showLoading();
    for (final page in allChecked) {
      await _downloadService
          .platformOf(page.entries.first)
          .onDeleted(page.entries);
      await _downloadService.deleteGroup(
        page.entries,
        refresh: false,
        deleteExported: deleteExported,
      );
    }
    _downloadService.flagNotifier.refresh();
    if (enableMultiSelect.value) {
      rxCount.value = 0;
      enableMultiSelect.value = false;
    }
    SmartDialog.dismiss();
  }
}

/// LibrePili: the list's groups of [entries] (feature-logs/download-sync
/// design §3.1): one per [DownloadEntry.groupId] — a video's parts, a
/// bangumi season, a 合集's episodes over their several folders — in the
/// order of [entries]; each group's cover is its first entry's (by
/// [DownloadEntry.sortKey]). [badge]: the group's season badge.
///
/// The parts of one video are in one 合集: a part without the record (one
/// downloaded before it was kept) takes a sibling's, in memory (its record
/// on disk gets it with its next save), so it neither shows apart nor is
/// deleted with a group it is not listed in.
List<DownloadPageInfo> buildDownloadPages(
  Iterable<DownloadEntry> entries, {
  required int? Function(DownloadEntry entry) badge,
}) {
  final seasonOf = <int, UgcSeasonRecord>{
    for (final e in entries)
      if (e case BiliDownloadEntryInfo(
        ep: null,
        :final avid,
        ugcSeason: final season?,
      ))
        avid: season,
  };
  final list = <DownloadPageInfo>[];
  final byId = <String, DownloadPageInfo>{};
  for (final entry in entries) {
    if (entry case final BiliDownloadEntryInfo e
        when e.ep == null && e.ugcSeason == null) {
      if (seasonOf[e.avid] case final season?) {
        e
          ..ugcSeason = season
          ..ugcSeasonInferred = true;
      }
    }
    final pageId = entry.groupId;
    final page = byId[pageId];
    if (page != null) {
      final sortKey = entry.sortKey;
      if (sortKey < page.sortKey) {
        page
          ..cover = entry.cover
          ..sortKey = sortKey;
      }
      page.entries.add(entry);
      page.dirPaths.add(entry.pageDirPath);
    } else {
      final created = DownloadPageInfo(
        pageId: pageId,
        dirPaths: {entry.pageDirPath},
        title: entry.groupTitle,
        cover: entry.cover,
        sortKey: entry.sortKey,
        seasonType: badge(entry),
        entries: [entry],
      );
      byId[pageId] = created;
      list.add(created);
    }
  }
  return list;
}
