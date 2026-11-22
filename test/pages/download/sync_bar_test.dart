// LibrePili: a sync shown on the list (feature-logs/download-sync design
// §6, AC17; user 2026-11-22 D3): the entry stays listed with a bar — 「等待
// 同步」 while it waits, 「同步中：<step>」 while it is the one — and a group
// tile counts its entries done.
import 'dart:io';

import 'package:PiliPlus/pages/common/multi_select/base.dart';
import 'package:PiliPlus/pages/download/detail/widgets/item.dart';
import 'package:PiliPlus/services/download/download_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/download/download_test_support.dart';

class _Select implements MultiSelectBase<MultiSelectData> {
  @override
  final enableMultiSelect = false.obs;
  @override
  int get checkedCount => 0;
  @override
  void onSelect(MultiSelectData item) {}
  @override
  void handleSelect({bool checked = false, bool disableSelect = true}) {}
  @override
  void onRemove() {}
}

void main() {
  late Directory storage;
  final h = DownloadHarness();

  setUpAll(() async {
    storage = await initDownloadStorage(inMemory: true);
    await h.start(entries: const []);
  });
  tearDownAll(() async {
    await h.stop();
    await closeDownloadStorage(storage);
  });

  final ugc = fixtureEntry(recordFixtures, recordUgc);

  testWidgets('waiting, then being done, then nothing', (tester) async {
    await tester.pumpWidget(
      GetMaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 110,
            width: 600,
            child: DetailItem(
              entry: ugc,
              downloadService: h.service,
              onDelete: (_) {},
              showTitle: true,
              controller: _Select(),
            ),
          ),
        ),
      ),
    );
    expect(find.text('等待同步'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);

    final state = h.service.syncState;
    state.value.queued.add(ugc.key);
    state.refresh();
    await tester.pump();
    expect(find.text('等待同步'), findsOneWidget);

    state.value
      ..queued.remove(ugc.key)
      ..current = ugc.key
      ..step = '评论';
    state.refresh();
    await tester.pump();
    expect(find.text('同步中：评论'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      isNull,
    );

    state.value
      ..current = null
      ..step = null;
    state.refresh();
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  test('a group: done of those in a run', () {
    final s = SyncState()
      ..finished.add('a')
      ..queued.add('b')
      ..current = 'c';
    expect(s.of(['a', 'b', 'c', 'd']), (done: 1, total: 3));
    expect(s.of(['d']), isNull);
    expect(s.idle, isFalse);
  });
}
