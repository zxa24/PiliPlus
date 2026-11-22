import 'package:PiliPlus/models_new/download/download_entry.dart';
import 'package:PiliPlus/pages/common/multi_select/base.dart'
    show MultiSelectData;

class DownloadPageInfo with MultiSelectData {
  final String pageId;

  /// The page folders its entries are in: one for a video's parts or a
  /// bangumi season, one per video for a 合集 (feature-logs/download-sync
  /// design §1.2: files are not moved, a group can span several).
  final Set<String> dirPaths;
  final String title;
  String cover;
  int sortKey;
  final int? seasonType;
  final List<DownloadEntry> entries;

  DownloadPageInfo({
    required this.pageId,
    required this.dirPaths,
    required this.title,
    required this.cover,
    required this.sortKey,
    this.seasonType,
    required this.entries,
  });
}
