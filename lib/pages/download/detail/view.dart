import 'dart:async';

import 'package:PiliPlus/common/widgets/appbar/appbar.dart';
import 'package:PiliPlus/common/widgets/flutter/pop_scope.dart';
import 'package:PiliPlus/common/widgets/loading_widget/http_error.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/view_sliver_safe_area.dart';
import 'package:PiliPlus/models_new/download/download_entry.dart';
import 'package:PiliPlus/pages/common/multi_select/base.dart'
    show BaseMultiSelectMixin;
import 'package:PiliPlus/pages/download/controller.dart';
import 'package:PiliPlus/pages/download/delete_dialog.dart';
import 'package:PiliPlus/pages/download/detail/widgets/item.dart';
import 'package:PiliPlus/pages/download/update_action.dart';
import 'package:PiliPlus/services/download/download_service.dart';
import 'package:PiliPlus/utils/grid.dart';
import 'package:collection/collection.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart'
    hide SliverGridDelegateWithMaxCrossAxisExtent;

class DownloadDetailPage extends StatefulWidget {
  const DownloadDetailPage({
    super.key,
    required this.pageId,
    required this.title,
    required this.progress,
  });

  final String pageId;
  final String title;
  final ChangeNotifier progress;

  @override
  State<DownloadDetailPage> createState() => _DownloadDetailPageState();
}

class _DownloadDetailPageState extends State<DownloadDetailPage>
    with BaseMultiSelectMixin<DownloadEntry>, GridMixin {
  StreamSubscription? _sub;
  final _downloadItems = RxList<DownloadEntry>();
  final _controller = Get.find<DownloadPageController>();
  final _downloadService = Get.find<DownloadService>();
  @override
  RxList<DownloadEntry> get list => _downloadItems;
  @override
  RxList<DownloadEntry> get state => _downloadItems;

  @override
  void initState() {
    super.initState();
    _loadList();
    _sub = _controller.flag.listen((_) {
      _loadList();
    });
  }

  Future<void> _closeSub() async {
    if (_sub != null) {
      await _sub?.cancel();
      _sub = null;
    }
  }

  @override
  void dispose() {
    _closeSub();
    super.dispose();
  }

  /// The group shown: [DownloadDetailPage.pageId] at first, then the one
  /// its entries are in — a sync can move them to another (an old video's
  /// parts into their 合集, review 1 item 9).
  late String _pageId = widget.pageId;

  /// The keys of the entries shown, to find them again.
  final _keys = <DownloadKey>{};

  /// The title of the group shown: it follows the group (review 3 item 8).
  late final _title = RxString(widget.title);

  void _loadList() {
    final pages = _controller.pages;
    final page =
        pages.firstWhereOrNull((e) => e.pageId == _pageId) ??
        pages.firstWhereOrNull(
          (e) => e.entries.any((entry) => _keys.contains(entry.key)),
        );
    final list = page?.entries?..sort((a, b) => a.sortKey.compareTo(b.sortKey));
    if (page != null && list != null) {
      _pageId = page.pageId;
      _title.value = page.title;
      // the selection is carried over by key: the items are new objects
      if (enableMultiSelect.value) {
        final checked = {
          for (final e in _downloadItems)
            if (e.checked) e.key,
        };
        var count = 0;
        for (final e in list) {
          if (checked.contains(e.key)) {
            e.checked = true;
            count++;
          }
        }
        rxCount.value = count;
        if (count == 0) enableMultiSelect.value = false;
      }
      _keys
        ..clear()
        ..addAll(list.map((e) => e.key));
      _downloadItems.value = list;
    } else {
      _downloadItems.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    return Obx(() {
      final enableMultiSelect = this.enableMultiSelect.value;
      return popScope(
        canPop: !enableMultiSelect,
        onPopInvokedWithResult: (didPop, result) {
          if (enableMultiSelect) {
            handleSelect();
          }
        },
        child: SimpleScaffold(
          appBar: MultiSelectAppBarWidget(
            ctr: this,
            actions: [
              SyncAction(
                ctr: this,
                checked: () => allChecked,
                child: Tooltip(
                  message: DownloadService.syncLabel,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () {
                      final entries = allChecked.toList()
                        ..sort(
                          (a, b) => a.sortKey.compareTo(b.sortKey),
                        );
                      handleSelect();
                      _downloadService.syncEntries(entries);
                    },
                    child: Text(
                      DownloadService.syncShortLabel,
                      style: TextStyle(color: colorScheme.onSurface),
                    ),
                  ),
                ),
              ),
            ],
            child: AppBar(
              title: Text(_title.value),
              actions: [
                IconButton(
                  tooltip: '多选',
                  onPressed: () {
                    if (enableMultiSelect) {
                      handleSelect();
                    } else {
                      this.enableMultiSelect.value = true;
                    }
                  },
                  icon: const Icon(Icons.edit_note),
                ),
                const SizedBox(width: 6),
              ],
            ),
          ),
          body: CustomScrollView(
            slivers: [
              ViewSliverSafeArea(
                sliver: Obx(() {
                  if (_downloadItems.isNotEmpty) {
                    return SliverGrid.builder(
                      gridDelegate: gridDelegate,
                      itemBuilder: (context, index) {
                        final entry = _downloadItems[index];
                        return DetailItem(
                          entry: entry,
                          progress: widget.progress,
                          downloadService: _downloadService,
                          showTitle: false,
                          onDelete: (deleteExported) async {
                            if (_downloadItems.length == 1) {
                              await _closeSub();
                              // only what is shown: its page folder may hold
                              // a part listed in another group (review 1
                              // item 2)
                              await _downloadService.deleteGroup(
                                [entry],
                                deleteExported: deleteExported,
                              );
                              if (mounted) {
                                Get.back();
                              }
                            } else {
                              _downloadService.deleteDownload(
                                entry: entry,
                                removeList: true,
                                deleteExported: deleteExported,
                              );
                            }
                            _downloadService.platformOf(entry).onDeleted([
                              entry,
                            ]);
                          },
                          controller: this,
                        );
                      },
                      itemCount: _downloadItems.length,
                    );
                  }
                  return const HttpError();
                }),
              ),
            ],
          ),
        ),
      );
    });
  }

  @override
  Future<void> onRemove() async {
    final allChecked = this.allChecked.toList();
    final deleteExported = await showDeleteDownloadDialog(
      context,
      title: '确定删除选中视频？',
      exportOption: allChecked.any((e) => e.mergedPath != null),
    );
    if (deleteExported == null) return;
    SmartDialog.showLoading();
    final isDeleteAll = allChecked.length == _downloadItems.length;
    await Future.wait([
      if (isDeleteAll) _closeSub(),
      // one group: one platform
      if (allChecked.isNotEmpty)
        _downloadService.platformOf(allChecked.first).onDeleted(allChecked),
    ]);
    // one after another: each looks at the page folder its entry leaves,
    // the last one removes it (download-sync review 4 item 9)
    for (final entry in allChecked) {
      await _downloadService.deleteDownload(
        entry: entry,
        removeList: true,
        refresh: false,
        deleteExported: deleteExported,
      );
    }
    _downloadService.flagNotifier.refresh();
    if (isDeleteAll) {
      SmartDialog.dismiss();
      if (mounted) {
        Get.back();
      }
    } else {
      if (enableMultiSelect.value) {
        rxCount.value = 0;
        enableMultiSelect.value = false;
      }
      SmartDialog.dismiss();
    }
  }
}
