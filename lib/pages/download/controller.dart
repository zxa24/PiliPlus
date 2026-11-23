import 'dart:async';

import 'package:collection/collection.dart' show mergeSort, minBy;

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
      final count = rxCount.value = carryChecked(pages, list);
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

/// LibrePili: whether the list shows [page] as a group tile (its title,
/// opening its own page) rather than its one entry: a group of several,
/// and a 合集 even with one episode downloaded, which then keeps the
/// 合集's title (download-sync review 4 item 6).
bool showsAsGroup(DownloadPageInfo page) {
  if (page.entries.length != 1) return true;
  final entry = page.entries.single;
  return entry is BiliDownloadEntryInfo &&
      entry.ep == null &&
      entry.season != null;
}

/// LibrePili: the multi-select carried from [before] to [after] (the list
/// rebuilt) by entry (review 2 item 1); returns how many are ticked. A
/// group of [after] is ticked only when every entry in it was ticked in
/// [before]: a sync or a finished part can move entries into another group
/// (a 合集), and one ticked must never tick the others there, as a delete
/// or a sync acts on the ticked groups' entries.
int carryChecked(
  Iterable<DownloadPageInfo> before,
  List<DownloadPageInfo> after,
) {
  final checkedKeys = {
    for (final page in before)
      if (page.checked) ...page.entries.map((e) => e.key),
  };
  var count = 0;
  for (final page in after) {
    page.checked =
        page.entries.isNotEmpty &&
        page.entries.every((e) => checkedKeys.contains(e.key));
    if (page.checked) count++;
  }
  return count;
}

/// LibrePili: the list's groups of [entries] (feature-logs/download-sync
/// design §3.1): one per [DownloadEntry.groupId] — a video's parts, a
/// bangumi season, a 合集's episodes over their several folders — in the
/// order of [entries]. A 合集's or a video's entries are in
/// [DownloadEntry.sortKey] order: the first (episode 1, part 1) gives its
/// cover, title and badge, and stands for it in its menu (review 2 item
/// 15). A bangumi season's stay in the list's order, the first listed
/// standing for it, its cover the first episode's, as before (review 3
/// item 13). [badge]: the group's season badge.
///
/// The parts of one video are in one 合集: a part without the record (one
/// downloaded before it was kept) takes a sibling's, in memory only
/// ([BiliDownloadEntryInfo.inferredSeason]: never saved; a sync records
/// it once the video's own answer has it), so it neither shows apart nor
/// is deleted with a group it is not listed in.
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
    if (entry case final BiliDownloadEntryInfo e when e.ep == null) {
      e.inferredSeason = e.ugcSeason == null ? seasonOf[e.avid] : null;
    }
    final pageId = entry.groupId;
    if (byId[pageId] case final page?) {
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
  for (final page in list) {
    if (page.entries.length < 2) continue;
    // a bangumi season as before (review 3 item 13): its entries in the
    // list's order, the first listed standing for it; its cover the first
    // episode's
    if (page.entries.first case BiliDownloadEntryInfo(ep: _?)) {
      final first = minBy(page.entries, (e) => e.sortKey)!;
      page
        ..cover = first.cover
        ..sortKey = first.sortKey;
      continue;
    }
    // stable: equal keys keep the list's order
    mergeSort(page.entries, compare: (a, b) => a.sortKey.compareTo(b.sortKey));
    final first = page.entries.first;
    page
      ..title = first.groupTitle
      ..cover = first.cover
      ..sortKey = first.sortKey
      ..seasonType = badge(first);
  }
  return list;
}
