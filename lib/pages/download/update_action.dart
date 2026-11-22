import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';
import 'package:PiliPlus/pages/common/multi_select/base.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

/// LibrePili: whether the multi-select 「同步」 (「同步弹幕和评论」,
/// feature-logs/download-sync design §1.1; 「更新」, the danmaku only, before
/// it) is shown for [checked]. It syncs bilibili's entries only, so it is
/// hidden while something is selected and none of it is bilibili's; with
/// nothing selected it is shown, as before (stage-2 plan §3.2, p1w#4).
bool showSyncAction(Iterable<DownloadEntry> checked) =>
    checked.isEmpty || checked.any((e) => e is BiliDownloadEntryInfo);

/// [child] (the 「同步」 button) while [showSyncAction] holds for [checked],
/// rebuilt as [ctr]'s selection changes.
class SyncAction extends StatelessWidget {
  const SyncAction({
    super.key,
    required this.ctr,
    required this.checked,
    required this.child,
  });

  final MultiSelectBase ctr;
  final Iterable<DownloadEntry> Function() checked;
  final Widget child;

  @override
  Widget build(BuildContext context) => Obx(() {
    // read for Obx: the selection count changes with every check
    ctr.checkedCount;
    return showSyncAction(checked()) ? child : const SizedBox.shrink();
  });
}
