import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:io';
import 'dart:typed_data' show Uint8List;
import 'dart:ui'
    as ui
    show FramePhase, FrameTiming, ImageByteFormat, PlatformDispatcher;

import 'package:PiliPlus/common/widgets/dialog/failure_report.dart';
import 'package:PiliPlus/common/widgets/dialog/qr_share.dart';
import 'package:PiliPlus/http/app_proxy.dart';
import 'package:PiliPlus/http/browser_ua.dart';
import 'package:PiliPlus/http/constants.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/pages/download/controller.dart';
import 'package:PiliPlus/pages/mine/view.dart';
import 'package:PiliPlus/pages/rcmd/controller.dart';
import 'package:PiliPlus/http/member.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:PiliPlus/grpc/dm.dart';
import 'package:PiliPlus/grpc/bilibili/community/service/dm/v1.pb.dart'
    show DmSegMobileReply, SubtitleType;
import 'package:PiliPlus/http/api.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/pages/scan/view.dart';
import 'package:PiliPlus/grpc/bilibili/main/community/reply/v1.pb.dart'
    show Content, Emote, ReplyInfo;
import 'package:PiliPlus/pages/video/introduction/pgc/controller.dart';
import 'package:PiliPlus/models_new/video/video_ai_conclusion/model_result.dart'
    show AiConclusionResult;
import 'package:PiliPlus/models_new/video/video_detail/episode.dart' as ugc;
import 'package:PiliPlus/pages/common/common_intro_controller.dart'
    show CommonIntroController;
import 'package:PiliPlus/pages/video/introduction/pgc/view.dart'
    show PgcIntroPage;
import 'package:PiliPlus/pages/video/introduction/ugc/controller.dart'
    show UgcIntroController;
import 'package:PiliPlus/pages/video/introduction/ugc/view.dart'
    show UgcIntroPanel;
import 'package:PiliPlus/pages/common/publish/publish_route.dart'
    show PublishRoute;
import 'package:PiliPlus/pages/video/reply/controller.dart';
import 'package:PiliPlus/services/translate/comment_translator.dart';
import 'package:PiliPlus/common/widgets/comments/comment_translation.dart';
import 'package:PiliPlus/models/common/comment_translation_display.dart';
import 'package:PiliPlus/services/translate/text_language.dart';
import 'package:PiliPlus/utils/wbi_sign.dart';
import 'package:PiliPlus/http/video.dart';
import 'package:PiliPlus/models/common/subtitle_source_preference.dart';
import 'package:PiliPlus/models/common/member/contribute_type.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:PiliPlus/pages/member_contribute/controller.dart';
import 'package:PiliPlus/pages/member_contribute/view.dart';
import 'package:PiliPlus/pages/member_video/view.dart';
import 'package:PiliPlus/models/common/subtitle_source.dart';
import 'package:PiliPlus/models/common/video/source_type.dart';
import 'package:PiliPlus/models/common/video/video_quality.dart';
import 'package:PiliPlus/models/model_hot_video_item.dart';
import 'package:PiliPlus/models_new/download/bili_download_entry_info.dart';
import 'package:PiliPlus/models_new/member/search_archive/data.dart';
import 'package:PiliPlus/models_new/space/space_archive/data.dart';
import 'package:PiliPlus/models_new/video/video_detail/data.dart';
import 'package:PiliPlus/models_new/video/video_detail/section.dart';
import 'package:PiliPlus/models/common/video/video_type.dart';
import 'package:PiliPlus/models/video/play/url.dart';
import 'package:PiliPlus/models_new/video/video_play_info/subtitle.dart'
    as bili_sub;
import 'package:PiliPlus/pages/danmaku/controller.dart';
import 'package:PiliPlus/pages/download/detail/widgets/item.dart'
    show DetailItem;
import 'package:PiliPlus/pages/download/search/controller.dart'
    show DownloadSearchController;
import 'package:PiliPlus/pages/download/view.dart' show DownloadPage;
import 'package:PiliPlus/pages/login/geetest/gaia_webview_dialog.dart';
import 'package:PiliPlus/pages/login/geetest/geetest_webview_dialog.dart';
import 'package:PiliPlus/models/common/search/search_type.dart';
import 'package:PiliPlus/http/search.dart';
import 'package:PiliPlus/pages/danmaku/view.dart' show PlDanmaku;
import 'package:canvas_danmaku/base_danmaku_painter.dart';
import 'package:canvas_danmaku/canvas_danmaku.dart' show DanmakuScreen;
import 'package:canvas_danmaku/scroll_danmaku_painter.dart';
import 'package:canvas_danmaku/utils/utils.dart' show DmUtils;
import 'package:PiliPlus/common/widgets/video_card/video_card_h.dart';
import 'package:PiliPlus/pages/local/favs.dart';
import 'package:PiliPlus/pages/local/feed.dart';
import 'package:PiliPlus/pages/local/view.dart';
import 'package:PiliPlus/pages/video/controller.dart';
import 'package:PiliPlus/pages/video/download_panel/view.dart'
    show seasonRecordOf;
import 'package:PiliPlus/pages/video/introduction/local/controller.dart';
import 'package:PiliPlus/pages/video/reply/widgets/reply_item_grpc.dart';
import 'package:PiliPlus/pages/youtube/comments/yt_comment_pane.dart'
    show YtCommentPane;
import 'package:PiliPlus/pages/youtube/invidious_gate.dart';
import 'package:PiliPlus/pages/youtube/search/controller.dart';
import 'package:PiliPlus/pages/youtube/video/controller.dart';
import 'package:PiliPlus/pages/youtube/channel/controller.dart';
import 'package:PiliPlus/pages/youtube/channel/widgets/post_card.dart';
import 'package:PiliPlus/pages/youtube/widgets/video_tile.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/utils/fullscreen.dart'
    show exitDesktopFullScreen;
import 'package:PiliPlus/plugin/pl_player/models/data_status.dart'
    show DataStatus;
import 'package:PiliPlus/plugin/pl_player/view/view.dart' show PLVideoPlayer;
import 'package:PiliPlus/plugin/pl_player/widgets/spaced_subtitle_view.dart';
import 'package:PiliPlus/plugin/pl_player/models/play_status.dart';
import 'package:PiliPlus/plugin/pl_player/utils/danmaku_options.dart';
import 'package:PiliPlus/services/debug_overlay.dart';
import 'package:PiliPlus/services/download/download_extras.dart';
import 'package:PiliPlus/services/download/download_service.dart';
import 'package:PiliPlus/services/download/download_sync.dart';
import 'package:PiliPlus/services/download/download_transcripts.dart';
import 'package:PiliPlus/services/download/preview_sheet.dart';
import 'package:PiliPlus/pages/history/local.dart';
import 'package:PiliPlus/services/local_history.dart';
import 'package:PiliPlus/services/local_library.dart';
import 'package:PiliPlus/services/background_transfer.dart';
import 'package:PiliPlus/services/event_log.dart';
import 'package:PiliPlus/services/ctl/ctl_app.dart';
import 'package:PiliPlus/services/youtube/invidious_instances.dart';
import 'package:PiliPlus/services/local_player.dart';
import 'package:PiliPlus/pages/video/widgets/on_device_menu.dart';
import 'package:PiliPlus/pages/video/widgets/asr_entry.dart';
import 'package:PiliPlus/pages/setting/pages/local_models.dart';
import 'package:PiliPlus/services/asr/asr_cue.dart';
import 'package:PiliPlus/models/common/platform_mode.dart';
import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/services/platform_service.dart';
import 'package:PiliPlus/services/youtube/youtube.dart';
import 'package:PiliPlus/services/youtube/stream_relay.dart';
import 'package:PiliPlus/plugin/pl_player/models/data_source.dart';
import 'package:PiliPlus/services/youtube/yt_pair_transfer.dart';
import 'package:PiliPlus/services/youtube/yt_quality_tier.dart';
import 'package:PiliPlus/services/download/download_platform_yt.dart';
import 'package:PiliPlus/services/download/yt_extras.dart';
import 'package:PiliPlus/services/youtube/yt_source_store.dart';
import 'package:PiliPlus/models_new/download/yt_download_entry.dart';
import 'package:PiliPlus/pages/youtube/video/download_sheet.dart';
import 'package:PiliPlus/services/asr/audio_extract.dart';
import 'package:PiliPlus/services/asr/model_catalog.dart';
import 'package:PiliPlus/services/asr/asr_schedule.dart';
import 'package:PiliPlus/services/asr/asr_service.dart';
import 'package:PiliPlus/services/asr/model_store.dart';
import 'package:PiliPlus/services/model_bench/bench_advice.dart';
import 'package:PiliPlus/services/model_bench/model_bench.dart';
import 'package:PiliPlus/services/asr/transcriber.dart';
import 'package:PiliPlus/services/asr/transcript_files.dart';
import 'package:PiliPlus/services/asr/transcript_store.dart';
import 'package:PiliPlus/services/translate/translation_session.dart';
import 'package:PiliPlus/services/subtitle_cache/subtitle_cache.dart';
import 'package:media_kit/media_kit.dart';
import 'package:PiliPlus/utils/font_utils.dart';
import 'package:PiliPlus/utils/soft_decode.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/services/subtitle_choice/subtitle_choice.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/id_utils.dart';
import 'package:PiliPlus/utils/video_utils.dart';
import 'package:PiliPlus/utils/codec_support.dart';
import 'package:PiliPlus/services/translate/translation_languages.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/app_scheme.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/settings_import.dart';
import 'package:PiliPlus/utils/self_test_window.dart';
import 'package:PiliPlus/utils/self_test_probe.dart';
import 'package:PiliPlus/utils/self_test_watch.dart';
import 'package:PiliPlus/utils/subtitle_utils.dart';
import 'package:collection/collection.dart';
import 'package:flutter/gestures.dart'
    show
        GestureBinding,
        HitTestResult,
        PointerAddedEvent,
        PointerDeviceKind,
        PointerDownEvent,
        PointerHoverEvent,
        PointerScrollEvent,
        PointerUpEvent;
import 'package:fixnum/fixnum.dart' show Int64;
import 'package:flutter/services.dart'
    show
        KeyDownEvent,
        KeyMessage,
        KeyRepeatEvent,
        KeyUpEvent,
        LogicalKeyboardKey,
        PhysicalKeyboardKey,
        ServicesBinding;
import 'package:flutter/rendering.dart' show OffsetLayer, TextureBox;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/widgets.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart'
    show SmartDialog;
import 'package:material_ui/material_ui.dart'
    show
        AlertDialog,
        AppBar,
        IconButton,
        InkWell,
        PopupMenuButton,
        Scaffold,
        SimpleDialog,
        Tooltip,
        showDialog,
        showModalBottomSheet;
import 'package:get/get.dart';
import 'package:path/path.dart' as path;
import 'package:PiliPlus/common/widgets/scale_app.dart';
import 'package:window_manager/window_manager.dart';
import 'package:PiliPlus/utils/app_exit.dart';
import 'package:PiliPlus/utils/android/bindings.g.dart' show AndroidHelper;
import 'package:PiliPlus/utils/device_utils.dart';
import 'package:screen_brightness_platform_interface/screen_brightness_platform_interface.dart';
import 'package:PiliPlus/services/translate/llama_engine.dart';
import 'package:PiliPlus/services/translate/translation_layout.dart';
import 'package:PiliPlus/services/translate/translation_models.dart';
import 'package:PiliPlus/services/translate/translation_service.dart';
import 'package:PiliPlus/services/translate/caption_source.dart';
import 'package:PiliPlus/services/translate/translation_track.dart';
import 'package:PiliPlus/services/translate/translation_engine.dart';
import 'package:PiliPlus/services/parallel_fetch.dart';

part 'self_test_yt_download.dart';
part 'self_test_yt_extras.dart';
part 'self_test_download_sync.dart';

/// Command-line self test (LibrePili), for scripted checks of a real build:
///
///   LibrePili.exe --selftest [--download BVxxx] [--qn 80] [--local]
///                 [--keep] [--out result.json]
///   LibrePili.exe --selftest --ci-smoke --profile ci --out result.json
///
/// Runs after the app has started normally, writes a JSON report and exits
/// with 0 when every check passed, 1 otherwise. With no check flags nothing
/// is checked and the report passes: that only says the app started.
/// Stands between the player and a CDN and cuts the file short at [cutAt]
/// bytes, the way a broken copy on one host did (BV16Ltu6wELb on akamai,
/// 2026-09-24): the body stops there, and a request that starts at or past
/// it gets its connection dropped with no response.
final class _CuttingProxy {
  _CuttingProxy(
    this.cutAt, {
    this.bytesPerSecond,
    this.oneHost = true,
    this.throttleFor,
    this.throttleAfter,
    this.hangAfter,
    this.hangFor,
    this.refuseWith,
  });

  /// A request from [cutAt] on answered with this status (`--cut-answer
  /// 502`), as akamai answered the reopen after its cut in the user's copy
  /// (2026-10-17), instead of the connection dropped.
  final int? refuseWith;

  /// From this long after the start on, the host stops answering without
  /// hanging up: transfers under way send nothing more, new requests get no
  /// reply — reads time out (mpv's `-138`), as on akamai in the user's copy
  /// (2026-10-16, both tracks at once). For [hangFor], or for good.
  final Duration? hangAfter;
  final Duration? hangFor;

  bool get _hanging {
    final after = hangAfter;
    if (after == null) return false;
    final t = _since.elapsed;
    return t >= after && (hangFor == null || t < after + hangFor!);
  }

  /// Until the host answers again (or for a minute at most).
  Future<void> _whileHanging() async {
    final until = _since.elapsed + const Duration(minutes: 1);
    while (_hanging && _since.elapsed < until) {
      await Future.delayed(const Duration(milliseconds: 200));
    }
  }

  /// [bytesPerSecond] only from this long after the start on: a network that
  /// slows down once the buffer has filled.
  final Duration? throttleAfter;

  /// How long [bytesPerSecond] holds from the start; after that the host is
  /// as fast as it is. Null: for good.
  final Duration? throttleFor;
  final _since = Stopwatch()..start();

  /// Only the first host's streams pass through (see [wrap]).
  final bool oneHost;

  final int cutAt;

  /// Hands the bytes over no faster than this: a host that delivers, only
  /// slower than the stream plays.
  final int? bytesPerSecond;
  late final HttpServer _server;
  final requests = <String>[];

  /// Bytes handed to the player, all requests together.
  var bytesSent = 0;

  /// The network gone: every request and every transfer under way dropped.
  bool get down => _down;
  var _down = false;
  final _open = <Socket>{};
  set down(bool value) {
    _down = value;
    if (value) {
      for (final socket in _open) {
        socket.destroy();
      }
      _open.clear();
    }
  }

  /// The host the broken copy is on: the first one wrapped. A stream opened
  /// again from another host is whole, as it was in the case this copies.
  String? _host;

  String wrap(String url) {
    final host = Uri.tryParse(url)?.host;
    _host ??= host;
    if (oneHost && host != _host) return url;
    return 'http://127.0.0.1:${_server.port}/cut?u=${Uri.encodeComponent(url)}';
  }

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server.listen(_serve);
  }

  Future<void> close() => _server.close(force: true);

  Future<void> _serve(HttpRequest request) async {
    final upstream = request.uri.queryParameters['u'];
    final range = request.headers.value(HttpHeaders.rangeHeader);
    final from =
        int.tryParse(
          RegExp(r'bytes=(\d+)-').firstMatch(range ?? '')?.group(1) ?? '',
        ) ??
        0;
    requests.add('${request.method} range=$range');
    if (_hanging) {
      requests.add('  (no answer: hanging)');
      await _whileHanging();
      try {
        (await request.response.detachSocket(writeHeaders: false)).destroy();
      } catch (_) {}
      return;
    }
    if (refuseWith case final status?
        when upstream != null && from >= cutAt && !_down) {
      requests.add('  (answered $status)');
      request.response.statusCode = status;
      await request.response.close();
      return;
    }
    if (upstream == null || from >= cutAt || _down) {
      final socket = await request.response.detachSocket(writeHeaders: false);
      socket.destroy();
      return;
    }
    final client = HttpClient()..userAgent = BrowserUa.pc;
    try {
      final out = await client.openUrl(request.method, Uri.parse(upstream));
      out.headers.set(HttpHeaders.refererHeader, HttpString.baseUrl);
      if (range != null) out.headers.set(HttpHeaders.rangeHeader, range);
      final answer = await out.close();
      final response = request.response
        ..statusCode = answer.statusCode
        ..contentLength = answer.contentLength;
      for (final name in const [
        'content-range',
        'content-type',
        'accept-ranges',
      ]) {
        if (answer.headers.value(name) case final value?) {
          response.headers.set(name, value);
        }
      }
      final socket = await response.detachSocket(writeHeaders: true);
      _open.add(socket);
      var left = cutAt - from;
      var sent = 0;
      Stopwatch? paced;
      await for (final chunk in answer) {
        if (_hanging) await _whileHanging();
        if (bytesPerSecond case final rate?
            when (throttleFor == null || _since.elapsed < throttleFor!) &&
                (throttleAfter == null || _since.elapsed >= throttleAfter!)) {
          // paced from when the throttle began on this connection
          final pace = paced ??= Stopwatch()..start();
          final due = Duration(microseconds: sent * 1000000 ~/ rate);
          if (due > pace.elapsed) await Future.delayed(due - pace.elapsed);
          sent += chunk.length;
        }
        if (chunk.length >= left) {
          socket.add(chunk.sublist(0, left));
          bytesSent += left;
          break;
        }
        socket.add(chunk);
        bytesSent += chunk.length;
        left -= chunk.length;
        // only as fast as the player reads: without waiting, everything the
        // CDN sent was counted (and buffered) even after the player had
        // hung up — every probe run showed the whole file downloaded
        try {
          await socket.flush();
        } catch (_) {
          break;
        }
      }
      await socket.flush();
      socket.destroy();
      _open.remove(socket);
    } catch (_) {
      try {
        (await request.response.detachSocket(writeHeaders: false)).destroy();
      } catch (_) {}
    } finally {
      client.close(force: true);
    }
  }
}

abstract final class SelfTest {
  static bool isRequested(List<String> args) => args.contains('--selftest');

  /// The profile folder for this run (see [selfTestProfileDir]). Only
  /// letters, digits, `-` and `_` are kept from `--profile`, so the name can
  /// never climb out of the app's data folder.
  static String profileDir(List<String> args) {
    final name = (_arg(args, '--profile') ?? '').replaceAll(
      RegExp(r'[^A-Za-z0-9_-]'),
      '',
    );
    return name.isEmpty ? 'selftest' : 'selftest-$name';
  }

  /// `--ci-smoke`: the checks that need nothing from outside the build — no
  /// network, no models, no camera — run together, so CI can start the real
  /// app on a fresh runner and fail the job when it breaks. Each one also
  /// has its own flag; this only switches them all on at once, so the set
  /// CI runs is named in one place.
  static const ciSmokeFlags = {
    '--local',
    '--dialog-probe',
    '--settings-reachable',
    '--platform-search',
    '--metrics',
  };

  /// Inverse text normalisation for probe runs; see [AsrJob.itn].
  static bool _itn = true;

  /// How often the key probe samples mpv, in ms (`--probe-sample-ms`).
  static int probeSampleMs = 20;

  /// What a running scenario is waiting on, written every few seconds to
  /// `<out>.progress` beside the report: a run on a phone that stopped
  /// moving otherwise says nothing until its deadline, half an hour on.
  static Map<String, Object?> Function()? _progress;

  static String? _arg(List<String> args, String name) {
    final i = args.indexOf(name);
    return i != -1 && i + 1 < args.length ? args[i + 1] : null;
  }

  /// Writes the `started` marker so a caller can tell "app never started"
  /// from "test still running". `--out` comes from the args alone, so this
  /// works before storage (and everything else) is up.
  static void markStarted(List<String> args) {
    if (_arg(args, '--out') case final out?) {
      try {
        File(out).writeAsStringSync(jsonEncode({'stage': 'started'}));
      } catch (_) {}
    }
  }

  /// The app could not start (e.g. storage init failed): the run is recorded
  /// as failed and the process exits non-zero, so a scripted caller checking
  /// the exit code does not read a broken build as a pass.
  static Never abort(List<String> args, Object error) {
    if (_arg(args, '--out') case final out?) {
      try {
        File(out).writeAsStringSync(
          jsonEncode({'stage': 'error', 'pass': false, 'error': '$error'}),
        );
      } catch (_) {}
    }
    appExit(1);
  }

  /// Schedules the run once the first frame is on screen.
  /// Every framework error seen during a run.
  ///
  /// The self-test used to assert on controller state alone, so a page that
  /// rendered as Flutter's red error box still reported `pass: true` — three
  /// separate crashes on the YouTube page were found by a human opening the
  /// app, not by this. A build that throws is a failure whatever the
  /// controllers say.
  static final uiErrors = <String>[];

  /// The same errors, one object each (design §5 「uiErrors」, the report
  /// shape test/mutants/WP_REPORT_SHAPE.md §4): `text` is the entry of
  /// [uiErrors] as it is, the rest is read from the error itself, uncut:
  /// `kind` (the first sentence), `widget` and `origin` (the
  /// "error-causing widget" and where it was created, repo-relative when
  /// it lies under the repository's `lib/`; null without one), `context`
  /// and the first app `frames`. Kept in step with [uiErrors] (an entry is
  /// added and taken out with its string): the watch-page checks write
  /// these ([wpChecks]), every other check the strings as before.
  static final uiErrorEntries = <Map<String, Object?>>[];

  /// The checks of the watch-page plan (design §5 S0b): their report is
  /// test/mutants/WP_REPORT_SHAPE.md's. `uiErrors` is always written, as
  /// [uiErrorEntries], and does not make `pass` false (the online page has
  /// a known overflow in its related-video cards; the runner compares the
  /// errors with the unmutated run instead, design §5 「uiErrors」);
  /// `measured` is the boolean the check set, false when it set none. Every
  /// other check keeps today's report: the string entries, written only
  /// when there are some, and `pass` false with any (the download plan
  /// counts on that). Keyed by the check's name, as design §5 「uiErrors」
  /// has it, so a standalone `--open-offline` / `--open-bili` run reports
  /// this way too and no longer fails on a UI error (the online page's
  /// known overflow failed every one of them); the S0a 「核对」 runs today's
  /// self-test on S0a and its parent, so it is not affected.
  static final wpChecks = <String>{
    'openOffline',
    'openBili',
    'wpRead',
    'wpSteps',
    // R9's judging check (design §6.4 R9: --covered-query, part 3b)
    'coveredQuery',
  };

  static void _watchForUiErrors() {
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      // overflow is reported through the same channel and is just as much a
      // broken screen
      final where = details.context?.toDescription() ?? '';
      // the "relevant error-causing widget" is what identifies an overflow
      final info = details.informationCollector
          ?.call()
          .map((n) => n.toString())
          .firstWhere(
            (line) => line.contains('widget'),
            orElse: () => '',
          );
      final text =
          // keep enough of the report to name the widget and its file:line —
          // the first line alone said "a RenderFlex overflowed" and nothing else
          '${details.toString().replaceAll(RegExp(r'\s+'), ' ').trim().substring(0, math.min(320, details.toString().replaceAll(RegExp(r'\s+'), ' ').trim().length))}'
          '${where.isEmpty ? '' : ' @ $where'}'
          '${(info ?? '').isEmpty ? '' : ' :: ${info!.replaceAll(RegExp(r'\s+'), ' ').trim()}'}'
          // the frames that say whose code it was: an assertion inside the
          // framework names no widget, and its first line names no file
          '${_appFrames(details.stack)}';
      uiErrors.add(text);
      uiErrorEntries.add(_uiErrorEntry(details, text, where));
      previous?.call(details);
    };
  }

  /// One framework error as the watch-page report holds it (see
  /// [uiErrorEntries]). The creation location comes from the "relevant
  /// error-causing widget" block the widget inspector adds in a debug
  /// build (`debugTransformDebugCreator`): `<Widget> file:///…/x.dart:L:C`.
  static Map<String, Object?> _uiErrorEntry(
    FlutterErrorDetails details,
    String text,
    String where,
  ) {
    String? widget;
    String? origin;
    String? originUri;
    try {
      for (final node in details.toDiagnosticsNode().getProperties()) {
        if (node.name != 'The relevant error-causing widget was') continue;
        final children = node.getChildren();
        if (children.isEmpty) break;
        final line = children.first.toDescription().trim();
        widget = RegExp(r'^[A-Za-z_$][\w$]*').firstMatch(line)?.group(0);
        final at = RegExp(r'(\S+\.dart:\d+(?::\d+)?)$').firstMatch(line);
        if (at != null) {
          // `Row:file:///…` (the location's name first) when it has one
          originUri = at.group(1)!;
          if (originUri.indexOf('file:///') case final i when i > 0) {
            originUri = originUri.substring(i);
          }
          var p = originUri;
          if (p.startsWith('file:///')) p = Uri.decodeFull(p.substring(8));
          p = p.replaceAll(r'\', '/');
          // repo-relative only under this app's checkout; a widget created
          // in a package (the pub cache, packages/…) keeps its URI and the
          // runner strips what it knows
          origin = _repoRelative(p) ?? originUri;
        }
        break;
      }
    } catch (_) {}
    String kind;
    try {
      kind = details.summary.toDescription();
    } catch (_) {
      kind = '${details.exception}';
    }
    kind = kind.replaceAll(RegExp(r'\s+'), ' ').trim();
    final stop = kind.indexOf('. ');
    if (stop >= 0) kind = kind.substring(0, stop);
    if (kind.endsWith('.')) kind = kind.substring(0, kind.length - 1);
    return {
      'text': text,
      'kind': kind,
      'widget': widget,
      'origin': origin,
      if (originUri != null && originUri != origin) 'originUri': originUri,
      'context': where.isEmpty ? null : where,
      'frames': _appFrameList(details.stack),
    };
  }

  /// The roots seen, and whether each is this app's checkout.
  static final _checkoutRoots = <String, bool>{};

  /// [path] (a source file, `/` separated) relative to the app's checkout
  /// when it lies in that checkout's `lib/`, else null. The root is the
  /// part before the last `/lib/` (the app has no `lib` folder inside
  /// `lib/`), taken as the checkout when its pubspec names this package:
  /// a package's own `lib/` (material_ui in the pub cache,
  /// packages/canvas_danmaku) is not. A debug build bakes in the paths of
  /// the checkout it was built from.
  static String? _repoRelative(String path) {
    final lib = path.lastIndexOf('/lib/');
    if (lib < 0) return null;
    final root = path.substring(0, lib);
    final ours = _checkoutRoots[root] ??= () {
      try {
        return File('$root/pubspec.yaml')
            .readAsLinesSync()
            .any((l) => l.trim() == 'name: PiliPlus');
      } catch (_) {
        return false;
      }
    }();
    return ours ? path.substring(lib + 1) : null;
  }

  /// Up to four stack frames from outside the Flutter framework.
  static String _appFrames(StackTrace? stack) {
    final frames = _appFrameList(stack);
    return frames.isEmpty ? '' : ' ## ${frames.join(' | ')}';
  }

  static List<String> _appFrameList(StackTrace? stack) {
    if (stack == null) return const [];
    return stack
        .toString()
        .split('\n')
        .where((l) => l.contains('package:') && !l.contains('package:flutter/'))
        .take(4)
        .map((l) => l.replaceAll(RegExp(r'\s+'), ' ').trim())
        .toList();
  }

  // ------------------------------------------------------------ driving UI
  //
  // A probe that only calls controller methods proves the controller works.
  // Every panel defect so far was in a widget the probe never built: the
  // menu entry that rendered as a grey box, the row that overflowed. These
  // walk the live element tree and dispatch real pointer events, so a panel
  // that throws when opened fails the run instead of never being opened.

  static Element? _findElement(bool Function(Element) test) {
    Element? found;
    void visit(Element element) {
      if (found != null) return;
      if (test(element)) {
        found = element;
        return;
      }
      element.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
    return found;
  }

  /// True when some [Text] on screen reads exactly [label].
  static bool _seesText(String label) => _findElement(_isText(label)) != null;

  /// Prefix, not equality: most labels in these panels carry their value
  /// ('字体大小 100.0%'), and an exact match on the name alone finds nothing.
  static bool _seesLabel(String prefix) =>
      _findElement(
        (e) => e.widget is Text && _textOf(e.widget as Text).startsWith(prefix),
      ) !=
      null;

  static bool Function(Element) _isText(String label) =>
      (e) => e.widget is Text && _textOf(e.widget as Text) == label;

  /// The words a [Text] shows, whether it was given a string or a span tree.
  /// A Text.rich has a null `data`, so reading that alone finds nothing in
  /// any of the rich rows this app builds.
  static String _textOf(Text text) {
    if (text.data case final data?) return data;
    final buffer = StringBuffer();
    text.textSpan?.visitChildren((span) {
      if (span is TextSpan) buffer.write(span.text ?? '');
      return true;
    });
    return buffer.toString();
  }

  /// Every [Text] currently in the tree, for when an expected label is not
  /// found and the question becomes "then what IS on screen?".
  static List<String> _visibleTexts() {
    final seen = <String>[];
    void visit(Element element) {
      if (element.widget case final Text text) {
        final d = _textOf(text);
        if (d.trim().isNotEmpty && !seen.contains(d)) seen.add(d);
      }
      element.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
    return seen;
  }

  static RenderBox? _boxOf(bool Function(Element) test) {
    final box = _findElement(test)?.renderObject;
    return box is RenderBox && box.hasSize && box.attached ? box : null;
  }

  /// Moves a synthetic mouse to [position]. The desktop player shows its
  /// controls on hover, so this is the only way to check that from a probe.
  static Future<void> _hover(Offset position) async {
    const device = 7301;
    final binding = GestureBinding.instance;
    if (!_mouseAdded) {
      _mouseAdded = true;
      binding.handlePointerEvent(
        const PointerAddedEvent(kind: PointerDeviceKind.mouse, device: device),
      );
    }
    binding.handlePointerEvent(
      PointerHoverEvent(
        kind: PointerDeviceKind.mouse,
        device: device,
        position: position,
      ),
    );
    await Future.delayed(const Duration(milliseconds: 400));
  }

  static var _mouseAdded = false;

  /// Renders the current page at [width] logical pixels for [hold], and
  /// returns any framework errors that appeared while it was that narrow.
  ///
  /// Desktop probes run in a wide window, so a layout that only breaks at
  /// phone width never got built. The errors are taken out of [uiErrors] and
  /// returned rather than left there, so the caller can say *where* they
  /// happened instead of just that the run failed.
  /// The width the app was actually laid out at during the last [_atWidth].
  static double? narrowLogicalWidth;

  static Future<List<String>> _atWidth(double width, Duration hold) async {
    if (!Platform.isWindows && !Platform.isLinux && !Platform.isMacOS) {
      return const [];
    }
    final before = await windowManager.getSize();
    final seen = uiErrors.length;
    try {
      await SelfTestWindow.setSize(Size(width, before.height));
      await Future.delayed(hold);
      // what the app actually laid out at, so a resize that silently did
      // nothing cannot read as "no overflow at phone width"
      final view = WidgetsBinding.instance.platformDispatcher.views.first;
      narrowLogicalWidth = view.physicalSize.width / view.devicePixelRatio;
      return uiErrors.sublist(seen).toList();
    } finally {
      uiErrors.removeRange(seen, uiErrors.length);
      uiErrorEntries.removeRange(seen, uiErrorEntries.length);
      await SelfTestWindow.setSize(before);
      await Future.delayed(const Duration(milliseconds: 600));
    }
  }

  static int _countElements(bool Function(Element) test) {
    var count = 0;
    void visit(Element element) {
      if (test(element)) count++;
      element.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
    return count;
  }

  /// Turns the mouse wheel over [position], [times] notches of [dy].
  ///
  /// The comment list asks for its next page when the row at the end is
  /// built, so the only way to test pagination is to reach the end the way
  /// a reader does.
  static Future<void> _scroll(
    Offset position,
    double dy, {
    int times = 6,
  }) async {
    const device = 7302;
    final binding = GestureBinding.instance;
    for (var i = 0; i < times; i++) {
      binding.handlePointerEvent(
        PointerScrollEvent(
          kind: PointerDeviceKind.mouse,
          device: device,
          position: position,
          scrollDelta: Offset(0, dy),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 250));
    }
    await Future.delayed(const Duration(milliseconds: 600));
  }

  static int _pointer = 9100;

  /// Taps the centre of the first widget [test] accepts. Returns false when
  /// nothing matched or it has no box to tap.
  static Future<bool> _tap(bool Function(Element) test) async {
    final element = _findElement(test);
    final box = element?.renderObject;
    if (box is! RenderBox || !box.hasSize || !box.attached) return false;
    final position = box.localToGlobal(box.size.center(Offset.zero));
    final pointer = ++_pointer;
    final binding = GestureBinding.instance
      ..handlePointerEvent(
        PointerDownEvent(pointer: pointer, position: position),
      );
    await Future.delayed(const Duration(milliseconds: 80));
    binding.handlePointerEvent(
      PointerUpEvent(pointer: pointer, position: position),
    );
    // long enough for a route transition (350ms) plus a frame or two
    await Future.delayed(const Duration(milliseconds: 900));
    return true;
  }

  /// Taps the button carrying [tooltip] — how the player's bar labels every
  /// one of its buttons.
  static Future<bool> _tapTooltip(String tooltip) => _tap(
    (e) => switch (e.widget) {
      Tooltip(message: final m) => m == tooltip,
      IconButton(tooltip: final m) => m == tooltip,
      PopupMenuButton(tooltip: final m) => m == tooltip,
      _ => false,
    },
  );

  static Future<bool> _tapText(String label) => _tap(_isText(label));

  static void schedule(List<String> args) {
    markStarted(args);
    _watchForUiErrors();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(seconds: 2), () => _run(args));
    });
  }

  static Future<void> _run(List<String> args) async {
    final out = _arg(args, '--out') ?? path.join(tmpDirPath, 'selftest.json');
    _itn = _arg(args, '--asr-itn') != '0';
    debugFocusProbe = args.contains('--focus-probe');
    debugCommentsProbe = args.contains('--comments-probe');
    debugCommentsFirst = args.contains('--comments-first');
    // a model file given directly (a phone test build has none installed:
    // its data is its own), for the translation probes
    PlPlayerController.debugLongPressRelease = _arg(
      args,
      '--longpress-release',
    );
    probeSampleMs = int.tryParse(_arg(args, '--probe-sample-ms') ?? '') ?? 20;
    // mpv options on top of the app's, repeatable: `--mpv-opt audio-buffer=0.05`
    PlPlayerController.debugMpvOptions = {
      for (var i = 0; i < args.length - 1; i++)
        if (args[i] == '--mpv-opt' && args[i + 1].contains('='))
          args[i + 1].split('=').first: args[i + 1]
              .split('=')
              .skip(1)
              .join('='),
    };
    // `--relay-trace`: every request through the YouTube relay, in and out
    YtStreamRelay.trace = args.contains('--relay-trace');
    // `--events-max N`: the event log keeps N lines, not 300
    if (int.tryParse(_arg(args, '--events-max') ?? '') case final n?) {
      EventLog.max = n;
    }
    // `--mpv-verbose`: mpv's log at `v`, not `warn`
    if (args.contains('--mpv-verbose')) {
      PlPlayerController.debugMpvLogLevel = MPVLogLevel.v;
    }
    // weights repacked for the CPU (or not), whatever the platform's default
    if (_arg(args, '--translate-repack') case final repack?) {
      LlamaTranslationEngine.debugRepack = repack == '1';
    }
    if (_arg(args, '--translate-model') case final model?) {
      TranslationService.to.useModelFile(model);
    }
    if (_arg(args, '--native') case final native?) {
      TextLanguage.debugNative = native.split('+');
    }
    debugDumpUrls = args.contains('--dump-urls');
    // `--dl-transcribe off`: no background transcript after a download
    // (it is on by default). The download scenarios compared across builds
    // (feature-logs/download-platforms AC1) run with it off, so what they
    // report does not depend on how far a transcript got meanwhile; saved
    // in the profile, so a later run in it keeps it. Only `on` and `off`:
    // a typo must not leave it on and the run look like one with it off
    String? argError;
    switch (_arg(args, '--dl-transcribe')) {
      case null:
        break;
      case final on && ('on' || 'off'):
        await GStorage.setting.put(SettingBoxKey.dlTranscribe, on == 'on');
      case final other:
        argError = '--dl-transcribe takes on or off, not "$other"';
    }
    // the watch-page hooks of S0a (feature-logs/watch-page-shell/design.md
    // §5 S0a), set before any page opens; what was set goes into the
    // report's "hooks"
    final hooks = <String, Object?>{};
    argError ??= _setWatchPageHooks(args, hooks);
    // what a check that leaves its page open for --wp-read puts back after
    // the reading, not before (its proxy, its hooks, its settings)
    final afterWpRead = <Future<void> Function()>[];
    final report = <String, dynamic>{
      'startedAt': DateTime.now().toIso8601String(),
      'args': args,
      // isolated profile: never the user's own data (see isSelfTestProfile)
      'dataDir': appSupportDirPath,
      'downloadDir': downloadPath,
      'dlTranscribe': Pref.dlTranscribe,
      'checks': <Map<String, dynamic>>[],
    };
    final checks = report['checks'] as List<Map<String, dynamic>>;
    var ok = true;
    if (argError != null) {
      report['error'] = argError;
      ok = false;
    }
    if (hooks.isNotEmpty) report['hooks'] = hooks;

    Future<void> scenario(
      String name,
      Future<Map<String, dynamic>> Function() body,
    ) async {
      final sw = Stopwatch()..start();
      void writeProgress() {
        try {
          File('$out.progress').writeAsStringSync(
            const JsonEncoder.withIndent('  ').convert({
              'scenario': name,
              'ms': sw.elapsedMilliseconds,
              'at': DateTime.now().toIso8601String(),
              'status': _progress?.call(),
              'player': switch (PlPlayerController.instance) {
                final player? => {
                  'position': player.position.value,
                  'buffered': player.buffered.value,
                  'buffering': player.isBuffering.value,
                  'status': player.playerStatus.value.name,
                },
                null => null,
              },
              'asr':
                  Get.isRegistered<AsrService>() &&
                      !Get.isPrepared<AsrService>()
                  ? AsrService.to.debugCurrent?.debugStatus
                  : null,
              'translation':
                  Get.isRegistered<TranslationService>() &&
                      !Get.isPrepared<TranslationService>()
                  ? TranslationService.to.debugCurrent?.debugStatus
                  : null,
              'eventLog': EventLog.recent.reversed.take(40).toList(),
            }),
          );
        } catch (_) {}
      }

      final progress = Timer.periodic(
        const Duration(seconds: 5),
        (_) => writeProgress(),
      );
      Map<String, dynamic> result;
      try {
        result = await body();
      } catch (e, s) {
        result = {'pass': false, 'error': '$e', 'stack': '$s'};
      } finally {
        progress.cancel();
        _progress = null;
      }
      // the framework owns these three keys; a scenario that writes them
      // loses its own value silently (a channel's name once came back as
      // "youtubeChannel")
      assert(!result.containsKey('name'), 'scenario $name wrote "name"');
      result['name'] = name;
      result['ms'] = sw.elapsedMilliseconds;
      if (wpChecks.contains(name)) {
        // the watch-page report (WP_REPORT_SHAPE.md): measured only as the
        // boolean true, uiErrors always and as objects, and not in pass
        assert(
          !result.containsKey('uiErrors'),
          'scenario $name wrote "uiErrors"',
        );
        result
          ..['measured'] = result['measured'] == true
          ..['uiErrors'] = List<Map<String, Object?>>.from(uiErrorEntries);
      } else if (uiErrors.isNotEmpty) {
        // a scenario that drove the UI into an error state did not pass,
        // whatever else it measured
        result
          ..['pass'] = false
          ..['uiErrors'] = List<String>.from(uiErrors);
      }
      uiErrors.clear();
      uiErrorEntries.clear();
      ok &= result['pass'] == true;
      checks.add(result);
    }

    final smoke = args.contains('--ci-smoke');
    bool on(String flag) =>
        args.contains(flag) || (smoke && ciSmokeFlags.contains(flag));
    if (smoke) {
      report['smoke'] = ciSmokeFlags.toList();
      await scenario('startup', _startup);
    }

    if (args.contains('--home-probe')) {
      // the home page's first load, as the user meets it at startup: how
      // long until it shows something, and what (the slow and failed
      // requests on the way are in the report's eventLog)
      await scenario('homeProbe', () async {
        final clock = Stopwatch()..start();
        while (!Get.isRegistered<RcmdController>() &&
            clock.elapsed < const Duration(seconds: 30)) {
          await Future.delayed(const Duration(milliseconds: 100));
        }
        if (!Get.isRegistered<RcmdController>()) {
          return {'pass': false, 'reason': 'home page never built'};
        }
        final controller = Get.find<RcmdController>();
        while (controller.loadingState.value is Loading &&
            clock.elapsed < const Duration(seconds: 120)) {
          await Future.delayed(const Duration(milliseconds: 100));
        }
        final state = controller.loadingState.value;
        final items = switch (state) {
          Success(:final response) => response?.length,
          _ => null,
        };
        return {
          'pass': (items ?? 0) > 0,
          'appRcmd': controller.appRcmd,
          'ms': clock.elapsedMilliseconds,
          'state': state.runtimeType.toString(),
          'items': items,
          'error': state is Error ? state.errMsg : null,
        };
      });
    }
    if (_arg(args, '--local-feed-probe') case final mid?) {
      await scenario('localFeed', () => _localFeedProbe(int.parse(mid)));
    }
    if (_arg(args, '--feed') case final mid?) {
      await scenario('feed', () => _feed(int.parse(mid)));
    }
    if (on('--local')) {
      await scenario('localLibrary', _localLibrary);
    }
    if (_arg(args, '--open-local') case final target?) {
      final hold = int.tryParse(_arg(args, '--hold') ?? '') ?? 15;
      await scenario(
        'openLocal',
        () => _openLocal(target, hold, play: args.contains('--play')),
      );
    }
    if (_arg(args, '--sub-autospace') case final target?) {
      _shots = _arg(args, '--shots') ?? _shots;
      // `--sub-font NAME`: subtitles in another face bundled with the app;
      // `--sub-font system`: in the system's, as before Source Han Sans
      if (_arg(args, '--sub-font') case final font?) {
        SpacedSubtitleView.fontFamily = font == 'system' ? null : font;
        // halfway down to YaHei's CJK face, as before
        if (font == 'system') SpacedSubtitleView.latinDrop = 0.065;
      }
      // `--window-size 431x900`: the window at a phone's size first (desktop
      // only), so the subtitles are laid out in an area as small as the
      // phone's and the two can be compared (user 2026-10-21)
      if (_arg(args, '--window-size')?.split('x') case [final w, final h]
          when double.tryParse(w) != null && double.tryParse(h) != null) {
        await SelfTestWindow.setSize(Size(double.parse(w), double.parse(h)));
        await Future.delayed(const Duration(seconds: 1));
      }
      await scenario(
        'subAutospace',
        () => _subAutospace(
          target,
          text: _arg(args, '--sub-text')?.replaceAll(r'\n', '\n'),
          scale: double.tryParse(_arg(args, '--sub-scale') ?? ''),
          tracking: [
            for (final s in (_arg(args, '--cjk-tracking') ?? '').split(','))
              if (_subVariant(s) case final v?) v,
          ],
        ),
      );
    }
    // `--open-offline [--entry N | --entry cid:C | --entry avid:A]
    // [--window-size WxH [--monitor WxH@DPI]] [--tab N] [--hold S] ...`:
    // a completed download opened as from the download list (the first one
    // with its file there, or the one --entry names); --window-size sets
    // the window's content to that logical size first (WpWindow)
    if (args.contains('--open-offline')) {
      final hold = int.tryParse(_arg(args, '--hold') ?? '') ?? 15;
      final tab = int.tryParse(_arg(args, '--tab') ?? '');
      _shots = _arg(args, '--shots') ?? _shots;
      await scenario(
        'openOffline',
        () => _inWindow(
          args,
          () => _openOffline(
            hold,
            tab: tab,
            entry: _arg(args, '--entry'),
            play: args.contains('--play'),
            replyDetail: args.contains('--reply-detail'),
            fullscreenReplyCheck: args.contains('--fullscreen-reply'),
            fullscreenEscCheck: args.contains('--fullscreen-esc'),
          ),
        ),
      );
    }
    // `--open-captcha [--hold N] [--shots DIR]`: the geetest dialog a
    // search's risk check opens (RequestUtils.validate), with a gt and a
    // challenge from the login's captcha endpoint; passes when the page
    // shows any of the captcha (its `[captcha]` lines). With
    // `--captcha-search KEYWORD` the search itself, which opens it only
    // when the risk check asks (the path a user meets). With `--captcha-gt
    // GT` that id instead (a geetest v4 one, which gettype.php does not
    // know): passes when the dialog closes itself with the reason. With
    // `--captcha-voucher V` bilibili's own captcha component on V (a made
    // up one: passes when the component loaded and the server, not the
    // browser, refused it)
    if (args.contains('--open-captcha')) {
      final hold = int.tryParse(_arg(args, '--hold') ?? '') ?? 15;
      _shots = _arg(args, '--shots') ?? _shots;
      await scenario(
        'openCaptcha',
        () => _openCaptcha(
          hold,
          search: _arg(args, '--captcha-search'),
          v4Gt: _arg(args, '--captcha-gt'),
          voucher: _arg(args, '--captcha-voucher'),
        ),
      );
    }
    if (_arg(args, '--download') case final bvid?) {
      final qn = int.tryParse(_arg(args, '--qn') ?? '') ?? 80;
      await scenario(
        'download',
        () => _download(bvid, qn, keep: args.contains('--keep')),
      );
    }
    // every part of a video, kept, no deadline (a long multi-part video
    // downloaded by a separate instance; user 2026-11-22 「你再开一个实例下载」)
    if (_arg(args, '--download-all') case final bvid?) {
      final qn = int.tryParse(_arg(args, '--qn') ?? '') ?? 80;
      if (args.contains('--no-comments')) {
        await GStorage.setting.put(SettingBoxKey.dlSaveComments, false);
      }
      await scenario('downloadAll', () => _downloadAll(bvid, qn));
    }
    // 「同步弹幕和评论」 (feature-logs/download-sync design §8)
    if (_arg(args, '--download-sync-probe') case final bvid?) {
      await scenario('downloadSyncProbe', () => _DlSync.probe(bvid));
    }
    if (_arg(args, '--download-sync') case final bvid?) {
      final qn = int.tryParse(_arg(args, '--qn') ?? '') ?? 16;
      await scenario(
        'downloadSync',
        () => _DlSync.run(bvid, _arg(args, '--season'), qn),
      );
    }
    if (_arg(args, '--download-queue') case final first?) {
      final i = args.indexOf('--download-queue');
      _shots = _arg(args, '--shots') ?? _shots;
      await scenario(
        'downloadQueue',
        () => _downloadQueue(
          first,
          args.elementAtOrNull(i + 2) ?? '',
          damageTimes: int.tryParse(_arg(args, '--damage-times') ?? '') ?? 99,
        ),
      );
    }
    if (_arg(args, '--download-list-shots') case final fixtures?) {
      _shots = _arg(args, '--shots') ?? _shots;
      await scenario('downloadListShots', () => _downloadListShots(fixtures));
    }
    if (_arg(args, '--download-transcribe') case final bvid?) {
      await scenario(
        'downloadTranscribe',
        () => _downloadTranscribe(
          bvid,
          yieldAt: double.tryParse(_arg(args, '--yield-at') ?? ''),
        ),
      );
    }
    if (_arg(args, '--asr-download-files') case final bvid?) {
      await scenario(
        'asrDownloadFiles',
        () => _asrDownloadFiles(
          bvid,
          stopAt: double.tryParse(_arg(args, '--asr-stop-at') ?? '') ?? 30,
        ),
      );
    }
    if (_arg(args, '--dump-captions') case final video?) {
      final dir = _arg(args, '--dir') ?? path.join(tmpDirPath, 'captions');
      await scenario('dumpCaptions', () => _dumpCaptions(video, dir));
    }
    if (_arg(args, '--bili-subtitles') case final bvid?) {
      await scenario('biliSubtitles', () => _biliSubtitles(bvid));
    }
    if (_arg(args, '--asr-latency') case final video?) {
      await scenario('asrLatency', () => _asrLatency(video));
    }
    if (_arg(args, '--translate-latency') case final video?) {
      final seconds = int.tryParse(_arg(args, '--watch') ?? '') ?? 90;
      await scenario(
        'translateLatency',
        () => _translateLatency(video, _arg(args, '--model'), seconds),
      );
    }
    if (_arg(args, '--translate-file') case final file?) {
      await scenario(
        'translateFile',
        () => _translateFile(
          file,
          _arg(args, '--translate-out'),
          from: _arg(args, '--translate-from'),
        ),
      );
    }
    if (_arg(args, '--keepgoing-probe') case final video?) {
      await scenario(
        'keepGoingProbe',
        () => _keepGoingProbe(
          video,
          seconds: int.tryParse(_arg(args, '--hold') ?? '') ?? 90,
        ),
      );
    }
    if (_arg(args, '--remembered-probe') case final file?) {
      _shots = _arg(args, '--shots');
      await scenario(
        'rememberedProbe',
        () => _rememberedProbe(
          file,
          offHold: int.tryParse(_arg(args, '--hold-off') ?? '') ?? 20,
          hold: int.tryParse(_arg(args, '--hold') ?? '') ?? 60,
        ),
      );
    }
    if (_arg(args, '--switch-probe') case final file?) {
      await scenario(
        'switchProbe',
        () => _switchProbe(
          file,
          offAt: int.tryParse(_arg(args, '--off-at') ?? '') ?? 20,
          hold: int.tryParse(_arg(args, '--hold') ?? '') ?? 150,
        ),
      );
    }
    if (_arg(args, '--ctl-probe') case final file?) {
      await scenario(
        'ctlProbe',
        () => _ctlProbe(
          file,
          hold: int.tryParse(_arg(args, '--hold') ?? '') ?? 90,
          holdOff: int.tryParse(_arg(args, '--hold-off') ?? '') ?? 15,
        ),
      );
    }
    if (_arg(args, '--translate-page') case final video?) {
      _shots = _arg(args, '--shots');
      final hold = int.tryParse(_arg(args, '--hold') ?? '') ?? 45;
      final bv = IdUtils.bvRegex.firstMatch(video)?.group(0);
      // a file opens in the same page, in its local mode
      final local = File(video).existsSync();
      await scenario(
        'translatePage',
        () => bv != null || local
            ? _translatePageBili(
                local ? video : 'https://www.bilibili.com/video/$bv',
                hold,
                auto: args.contains('--auto'),
                into: _arg(args, '--into'),
              )
            : _translatePage(
                video,
                hold,
                auto: args.contains('--auto'),
                into: _arg(args, '--into'),
              ),
      );
    }
    if (_arg(args, '--translate-probe') case final gguf?) {
      await scenario('translateProbe', () => _translateProbe(gguf));
    }
    if (args.contains('--bench-models')) {
      await scenario(
        'benchModels',
        () => _benchModels(
          asrModels: _arg(args, '--asr-models'),
          translationFile: _arg(args, '--translate-model'),
        ),
      );
    }
    if (_arg(args, '--caption-compare') case final video?) {
      await scenario('captionCompare', () => _captionCompare(video));
    }
    // `--debug-overlay [--shots DIR]`: 调试模式 on in this profile for the
    // scenarios that follow (`--open-bili URL`), its lines sampled and the
    // app shot while they run; judged after them all
    _OverlayWatch? overlayWatch;
    if (args.contains('--debug-overlay')) {
      await GStorage.setting.put(SettingBoxKey.debugMode, true);
      DebugOverlay.setEnabled(true);
      _shots ??= _arg(args, '--shots');
      overlayWatch = _OverlayWatch()..start();
    }
    if (_arg(args, '--open-bili') case final url?) {
      final hold = int.tryParse(_arg(args, '--hold') ?? '') ?? 20;
      // which file is played decides whether a broken copy on a CDN is hit:
      // the one that froze at 9 s was the AVC one (`--codecs AVC`)
      final codecs = _arg(args, '--codecs');
      // a broken copy on the first CDN, on demand
      _CuttingProxy? cut;
      final cutAt = int.tryParse(_arg(args, '--cut-video-at') ?? '');
      final kbps = int.tryParse(_arg(args, '--throttle-video-kbps') ?? '');
      // `--throttle-all-hosts`
      final allHosts = args.contains('--throttle-all-hosts');
      // `--hang-after S [--hang-for T]`: the first host stops answering S s
      // in, both tracks (see _CuttingProxy.hangAfter)
      final hangAfter = int.tryParse(_arg(args, '--hang-after') ?? '');
      final hangFor = int.tryParse(_arg(args, '--hang-for') ?? '');
      if (cutAt != null || kbps != null || hangAfter != null) {
        final at = cutAt ?? 1 << 50;
        final throttleFor = int.tryParse(_arg(args, '--throttle-for') ?? '');
        cut = _CuttingProxy(
          at,
          bytesPerSecond: kbps == null ? null : kbps * 1000 ~/ 8,
          oneHost: !allHosts,
          throttleFor: throttleFor == null
              ? null
              : Duration(seconds: throttleFor),
          throttleAfter: switch (int.tryParse(
            _arg(args, '--throttle-after') ?? '',
          )) {
            final after? => Duration(seconds: after),
            null => null,
          },
          hangAfter: hangAfter == null ? null : Duration(seconds: hangAfter),
          hangFor: hangFor == null ? null : Duration(seconds: hangFor),
          refuseWith: int.tryParse(_arg(args, '--cut-answer') ?? ''),
        );
        await cut.start();
        if (args.contains('--via-parallel')) {
          // behind the parallel fetch, as the user's copy reads: the player
          // talks to the fetch, the fetch to this proxy
          final proxy = cut;
          ParallelFetch.debugUpstream = (uri) =>
              Uri.parse(proxy.wrap(uri.toString()));
        } else if (allHosts || hangAfter != null) {
          // every stream of every host, the ones switched to included: the
          // network rather than one CDN slow (the user's copy, 2026-10-16:
          // 4.6 and 5.2 Mbps)
          PlPlayerController.debugWrapAll = cut.wrap;
        } else {
          VideoUtils.debugWrapVideoUrl = cut.wrap;
        }
      }
      PlPlayerController.debugNoHandover = args.contains('--no-handover');
      PlPlayerController.debugNoParallel = args.contains('--no-parallel');
      PlPlayerController.debugNoHealthSteps = args.contains('--no-health');
      // `--fetch-stall-first 8`: the parallel fetch answers the player's
      // first request 8 s late (the player gives up after 5)
      if (int.tryParse(_arg(args, '--fetch-stall-first') ?? '') case final s?) {
        ParallelFetch.debugStallFirst = Duration(seconds: s);
      }
      _rate = double.tryParse(_arg(args, '--rate') ?? '');
      _rateAt = int.tryParse(_arg(args, '--rate-at') ?? '') ?? 5;
      _playAt = int.tryParse(_arg(args, '--play-at') ?? '');
      _pauseAt = int.tryParse(_arg(args, '--pause-at') ?? '');
      // `--jumps 40+95,110+230`: 40 s in, a jump 95 s forward from wherever
      // playback is, then 110 s in another 230 s on — as a viewer drags the
      // bar, whether or not the first has finished buffering
      _jumps = [
        for (final jump in (_arg(args, '--jumps') ?? '').split(','))
          if (jump.split('+') case [final at, final by]
              when int.tryParse(at) != null && int.tryParse(by) != null)
            (int.parse(at), int.parse(by)),
      ];
      _frameProbeAt = int.tryParse(_arg(args, '--frame-probe') ?? '');
      _fullScreenAt = int.tryParse(_arg(args, '--fullscreen-at') ?? '');
      BaseDanmakuPainter.debugLegacyMotion = args.contains('--danmaku-legacy');
      DmUtils.debugCountMade = true;
      PlPlayerController.debugNoHeldPicture = args.contains('--no-hold');
      _shots = _arg(args, '--shots') ?? _shots;
      _switchWatchMs =
          int.tryParse(_arg(args, '--switch-watch-ms') ?? '') ?? 9000;
      _switches = [
        for (final s in (_arg(args, '--switch-at') ?? '').split(','))
          if (s.split(':') case [final at, final kind]
              when int.tryParse(at) != null)
            (int.parse(at), kind),
      ];
      VideoDetailController.debugTriedHosts = {
        ...?_arg(args, '--tried-hosts')?.split(','),
      };
      // started the way a viewer's page starts it, so what the page does
      // for playback (resuming after a CDN switch) is what is tested: the
      // page's own autoplay, the profile's setting (`--pref
      // autoPlayEnable:bool=…`, design §5 S0b), not written here.
      // `--autoplay` says the run needs it on, and is refused with it off
      // (_autoplayRefusal); without it the page is opened as the setting
      // has it, autoplay off included, and nothing presses play. Before S0b
      // the test wrote the setting from `--autoplay` and, without it,
      // pressed play itself before the player existed (DEV_LOG 2026-10-27)
      // `--video-qa 16`: the quality opened with (360P), as a viewer's
      // default quality setting would have it
      final videoQa = int.tryParse(_arg(args, '--video-qa') ?? '');
      if (videoQa != null)
        PlPlayerController.getInstance().cacheVideoQa = videoQa;
      // `default`: no preference saved, as for someone who never set one
      final codecsDefault = codecs == 'default';
      final overrides = <String, Object>{
        if (!codecsDefault) SettingBoxKey.preferCodecs: ?codecs?.split(','),
        SettingBoxKey.defaultVideoQa: ?videoQa,
        // moving comments over a frozen picture would look like playback
        // to anything comparing frames
        if (args.contains('--no-danmaku'))
          SettingBoxKey.enableShowDanmaku: false,
        // 中英文间距 off: the control for the page's shots
        if (args.contains('--no-autospace')) SettingBoxKey.cjkAutospace: false,
      };
      final before = {
        for (final key in overrides.keys) key: GStorage.setting.get(key),
        if (codecsDefault)
          SettingBoxKey.preferCodecs: GStorage.setting.get(
            SettingBoxKey.preferCodecs,
          ),
      };
      await GStorage.setting.putAll(overrides);
      if (codecsDefault) {
        await GStorage.setting.delete(SettingBoxKey.preferCodecs);
      }
      try {
        await scenario(
          'openBili',
          () => _inWindow(
            args,
            () async =>
                _autoplayRefusal(
                  '--open-bili --autoplay',
                  needed: args.contains('--autoplay'),
                ) ??
                await _openBili(
                  url,
                  hold,
                  keepPage: args.contains('--wp-read'),
                  recovery: !args.contains('--no-recovery'),
                  sampleMs:
                      int.tryParse(_arg(args, '--sample-ms') ?? '') ?? 2000,
                  sampleSeconds:
                      int.tryParse(_arg(args, '--sample-for') ?? '') ?? 50,
                  seekTo: int.tryParse(_arg(args, '--seek-to') ?? ''),
                  seekAfterMs:
                      int.tryParse(_arg(args, '--seek-after') ?? '') ?? 0,
                  dumpUrls: args.contains('--dump-urls'),
                  noHostSwitch: args.contains('--no-host-switch'),
                ),
          ),
        );
      } finally {
        Future<void> cleanUp() async {
          VideoUtils.debugWrapVideoUrl = null;
          PlPlayerController.debugWrapAll = null;
          PlPlayerController.debugNoHandover = false;
          PlPlayerController.debugNoHealthSteps = false;
          ParallelFetch.debugUpstream = null;
          if (cut != null) {
            stderr.writeln('cutting proxy: ${cut.requests.join(' | ')}');
            await cut.close();
          }
          for (final MapEntry(:key, :value) in before.entries) {
            value == null
                ? await GStorage.setting.delete(key)
                : await GStorage.setting.put(key, value);
          }
        }

        // the page is kept for --wp-read: what it plays through stays
        // until the reading is done
        if (args.contains('--wp-read')) {
          afterWpRead.add(cleanUp);
        } else {
          await cleanUp();
        }
      }
    }
    // `--wp-open SPEC --wp-steps "STEP;STEP;..."`: the watch-page behaviour
    // checks of design §6.4 (S0b): one page opened and driven step by
    // step, read at the steps' moments (see _wpSteps for both lists)
    if (args.contains('--wp-open')) {
      _shots = _arg(args, '--shots') ?? _shots;
      await scenario('wpSteps', () => _inWindow(args, () => _wpSteps(args)));
    }
    // `--wipe-profile NAME` (repeatable; Android): the named self-test
    // profiles' folders deleted (see _wipeProfiles)
    if (args.contains('--wipe-profile')) {
      await scenario('wipeProfiles', () => _wipeProfiles(args));
    }
    // `--wp-read [--wp-tag T] [--wp-hold S] [--wp-rounds N]`: opens
    // nothing; run after `--open-offline` / `--open-bili` (in the same
    // command line), it records every accessor reading of the page named T
    // (its heroTag), or of every mounted watch page without --wp-tag, S s
    // (0) after the checks before it, N times 1 s apart (1; the last is
    // reported). A recording check: pass = measured. With `--wp-walks off`
    // (u#11's control) the readings walk nothing and answer walksOff; with
    // --wp-walks either way the F0 recorder runs and `control.rebuilds`
    // holds the pages' rebuild counts, to compare a run with walks on with
    // one with them off.
    if (args.contains('--wp-read')) {
      await scenario(
        'wpRead',
        () => _wpRead(
          tag: _arg(args, '--wp-tag'),
          hold: int.tryParse(_arg(args, '--wp-hold') ?? '') ?? 0,
          rounds: int.tryParse(_arg(args, '--wp-rounds') ?? '') ?? 1,
        ),
      );
    }
    for (final cleanUp in afterWpRead) {
      await cleanUp();
    }
    afterWpRead.clear();
    if (_arg(args, '--danmaku-probe') case final bv?) {
      // the reverse checks: each assertion has to fail without its fix
      PlDanmaku.debugFollowBuffering = !args.contains('--no-buffer-follow');
      PlDanmaku.debugRefill = !args.contains('--no-refill');
      // shown, whatever an earlier run (`--open-bili --no-danmaku`) left in
      // this profile; put back after
      final shown = GStorage.setting.get(SettingBoxKey.enableShowDanmaku);
      await GStorage.setting.put(SettingBoxKey.enableShowDanmaku, true);
      // the tracks as the renderer fills them without overlap (massive
      // mode piles danmaku onto them regardless)
      final massive = DanmakuOptions.danmakuMassiveMode;
      if (args.contains('--no-massive')) {
        DanmakuOptions.danmakuMassiveMode = false;
      }
      try {
        await scenario(
          'danmakuProbe',
          () => _danmakuProbe(
            bv,
            seekTo: int.tryParse(_arg(args, '--seek-to') ?? '') ?? 120,
          ),
        );
      } finally {
        PlDanmaku.debugFollowBuffering = true;
        PlDanmaku.debugRefill = true;
        DanmakuOptions.danmakuMassiveMode = massive;
        shown == null
            ? await GStorage.setting.delete(SettingBoxKey.enableShowDanmaku)
            : await GStorage.setting.put(
                SettingBoxKey.enableShowDanmaku,
                shown,
              );
      }
    }
    if (_arg(args, '--hover-controls') case final video?) {
      await scenario('hoverControls', () => _hoverControls(video));
    }
    // `--yt-source invidious|direct`: the YouTube video pages from that
    // source alone
    YtVideoController.debugSourceMode = switch (_arg(args, '--yt-source')) {
      'invidious' => YtSourceMode.fallbackOnly,
      'direct' => YtSourceMode.directOnly,
      _ => YtSourceMode.auto,
    };
    if (_arg(args, '--yt-replies') case final video?) {
      await scenario('ytReplies', () => _ytReplies(video));
    }
    // the YouTube downloads (stage-2 plan §5): through the queue
    if (_arg(args, '--yt-download') case final video?) {
      await scenario(
        'ytDownload',
        () => _YtDl.download(args, video, mode: 'download'),
      );
    }
    if (_arg(args, '--yt-resume') case final video?) {
      await scenario(
        'ytResume',
        () => _YtDl.download(args, video, mode: 'resume'),
      );
    }
    if (_arg(args, '--yt-download-transcribe') case final video?) {
      await scenario(
        'ytDownloadTranscribe',
        () => _YtDl.download(args, video, mode: 'transcribe'),
      );
    }
    // the YouTube download extras (design §6, stage 4)
    if (_arg(args, '--yt-caption-list') case final video?) {
      await scenario('ytCaptionList', () => _YtX.captionList(video));
    }
    if (_arg(args, '--yt-extras-probe') case final video?) {
      await scenario('ytExtrasProbe', () => _YtX.probe(args, video));
    }
    if (_arg(args, '--yt-extras-wait') case final video?) {
      await scenario('ytExtrasWait', () => _YtX.extrasWait(video));
    }
    if (_arg(args, '--yt-panel') case final video?) {
      _shots = _arg(args, '--shots') ?? _shots;
      await scenario('ytPanel', () => _YtDl.panel(args, video));
    }
    if (_arg(args, '--yt-open') case final video?) {
      await scenario('ytOpen', () => _YtDl.open(video));
    }
    if (_arg(args, '--yt-fav') case final video?) {
      await scenario('ytFav', () => _ytFav(video));
    }
    if (_arg(args, '--yt-search-ui') case final query?) {
      await scenario('ytSearchUi', () => _ytSearchUi(query));
    }
    if (args.contains('--import-settings')) {
      await scenario('importSettings', _importSettings);
    }
    if (_arg(args, '--models-page') case final dir?) {
      _shots = dir;
      await scenario('modelsPage', _modelsPage);
    }
    if (_arg(args, '--bench-models-ui') case final dir?) {
      _shots = dir;
      await scenario('benchModelsUi', _benchModelsUi);
    }
    if (on('--settings-reachable')) {
      await scenario('settingsReachable', _settingsReachable);
    }
    if (on('--metrics')) {
      await scenario('metrics', _uiMetrics);
    }
    if (on('--platform-search')) {
      await scenario('platformSearch', _platformSearch);
    }
    if (_arg(args, '--yt-steps') case final video?) {
      await scenario(
        'ytSteps',
        () => _ytSteps(
          video,
          (_arg(args, '--steps') ?? 'off,asr,zh').split(','),
          int.tryParse(_arg(args, '--step-hold') ?? '') ?? 20,
        ),
      );
    }
    if (_arg(args, '--yt-channel') case final channel?) {
      await scenario('youtubeChannel', () => _youtubeChannel(channel));
    }
    if (_arg(args, '--yt-playlist') case final playlist?) {
      await scenario('youtubePlaylist', () => _youtubePlaylist(playlist));
    }
    if (_arg(args, '--yt-post-probe') case final channel?) {
      await scenario('youtubePostProbe', () => _youtubePostProbe(channel));
    }
    // LibrePili (yt-channel-tabs): side-by-side screenshots of the bilibili
    // space / lists and the YouTube channel, for the shared-component check
    if (_arg(args, '--ui-shots') case final dir?) {
      _shots = dir;
      await scenario(
        'uiShots',
        () => _uiShots(
          mid: _arg(args, '--shots-mid') ?? '946974',
          bvid: _arg(args, '--shots-bv') ?? 'BV1GJ411x7h7',
          channel: _arg(args, '--shots-yt') ?? 'UCsXVk37bltHxD1rDPwtNM8Q',
          query: _arg(args, '--shots-query') ?? '黑洞',
        ),
      );
    }
    if (_arg(args, '--yt-search') case final query?) {
      await scenario('youtubeSearch', () => _youtubeSearch(query));
    }
    // `--paused-open BV`: paused before its first frame, then played
    if (_arg(args, '--paused-open') case final bvid?) {
      await scenario('pausedOpen', () => _pausedOpen(bvid));
    }
    // `--stacked-history A B [--stack-seek S] [--stack-after N]`: B opened
    // on top of A while A played at 50 s (or S), N s (6) after the seek
    if (_arg(args, '--stacked-history') case final first?) {
      final i = args.indexOf('--stacked-history');
      final second = i + 2 < args.length ? args[i + 2] : '';
      await scenario(
        'stackedHistory',
        () => _stackedHistory(
          first,
          second,
          seekTo: int.tryParse(_arg(args, '--stack-seek') ?? '') ?? 50,
          after: int.tryParse(_arg(args, '--stack-after') ?? '') ?? 6,
        ),
      );
    }
    // `--covered-query A B [--query-delay S] [--paused-before C]`: A's
    // play URL held S s (12), B pushed over A meanwhile; with
    // --paused-before, A is opened from C, played and paused first (R9d)
    if (_arg(args, '--covered-query') case final first?) {
      final i = args.indexOf('--covered-query');
      final second = i + 2 < args.length ? args[i + 2] : '';
      // autoplay is the profile's, as for --open-bili (design §6.4 R9)
      try {
        await scenario(
          'coveredQuery',
          () async =>
              _autoplayRefusal('--covered-query', needed: true) ??
              await _coveredQuery(
                first,
                second,
                delay: int.tryParse(_arg(args, '--query-delay') ?? '') ?? 12,
                pausedBefore: _arg(args, '--paused-before'),
              ),
        );
      } finally {
        VideoDetailController.debugQueryDelay = null;
      }
    }
    if (_arg(args, '--history-probe') case final bili?) {
      // a fresh profile does not start the player on its own: without it
      // the bilibili page never opens a source to record
      final autoplayBefore = GStorage.setting.get(SettingBoxKey.autoPlayEnable);
      await GStorage.setting.put(SettingBoxKey.autoPlayEnable, true);
      try {
        await scenario(
          'localHistory',
          () => _historyProbe(
            bili,
            yt: _arg(args, '--history-yt') ?? 'dQw4w9WgXcQ',
            paused: _arg(args, '--history-paused') ?? 'BV1xx411c7mD',
            seekTo: int.tryParse(_arg(args, '--seek-to') ?? '') ?? 60,
          ),
        );
      } finally {
        autoplayBefore == null
            ? await GStorage.setting.delete(SettingBoxKey.autoPlayEnable)
            : await GStorage.setting.put(
                SettingBoxKey.autoPlayEnable,
                autoplayBefore,
              );
      }
    }
    if (_arg(args, '--open-yt') case final video?) {
      final hold = int.tryParse(_arg(args, '--hold') ?? '') ?? 20;
      await scenario('openYouTube', () => _openYouTube(video, hold));
    }
    // a pause past the play URLs' expiry (user 2026-10-01: paused 9.5 h, it
    // would not play again): `--renew-pause BILI_URL|yt:ID`, the URLs made
    // to expire `--expire-after` s after they are opened
    if (_arg(args, '--ux-tour') case final target?) {
      _shots = _arg(args, '--shots') ?? _shots;
      // YouTube refusing the first URLs (403), as it once did
      YtVideoController.debugRefuseFirstOpen = args.contains(
        '--yt-refuse-first',
      );
      // the quality, not the host, is what is to change
      VideoDetailController.debugNoHostSwitch = args.contains(
        '--no-host-switch',
      );
      // a host slower than the stream plays (the video stream only)
      _CuttingProxy? slow;
      final kbps = int.tryParse(_arg(args, '--throttle-video-kbps') ?? '');
      if (kbps != null) {
        final after = int.tryParse(_arg(args, '--throttle-after') ?? '');
        slow = _CuttingProxy(
          1 << 50,
          bytesPerSecond: kbps * 1000 ~/ 8,
          throttleAfter: after == null ? null : Duration(seconds: after),
        );
        await slow.start();
        VideoUtils.debugWrapVideoUrl = slow.wrap;
      }
      try {
        await scenario(
          'uxTour',
          () => _uxTour(target, int.tryParse(_arg(args, '--seed') ?? '') ?? 1),
        );
      } finally {
        VideoUtils.debugWrapVideoUrl = null;
        VideoDetailController.debugNoHostSwitch = false;
        await slow?.close();
      }
    }
    if (_arg(args, '--yt-blocked-ui') case final id?) {
      _shots = _arg(args, '--shots') ?? _shots;
      await scenario('ytBlockedUi', () => _ytBlockedUi(id));
    }
    if (_arg(args, '--outage') case final target?) {
      await scenario('outage', () => _outage(target));
    }
    if (args.contains('--mine-entries')) {
      _shots = _arg(args, '--shots') ?? _shots;
      await scenario('mineEntries', _mineEntries);
    }
    if (_arg(args, '--broken-reopen') case final target?) {
      await scenario('brokenReopen', () => _brokenReopen(target));
    }
    if (_arg(args, '--subs-reopen') case final target?) {
      await scenario('subsReopen', () => _subsReopen(target));
    }
    if (_arg(args, '--renew-pause') case final target?) {
      await scenario(
        'renewPause',
        () => _renewPause(
          target,
          int.tryParse(_arg(args, '--expire-after') ?? '') ?? 75,
          toggle: args.contains('--resume-toggle'),
          refused: args.contains('--check-refused'),
        ),
      );
    }
    if (_arg(args, '--yt') case final video?) {
      await scenario('youtube', () => _youtube(video));
    }
    // `--yt-seek VIDEO --seek-to S [--refuse-from BYTES [--refuse-with 429]]
    // [--refuse-times 2]] [--sample-for N] [--seek-paused]
    // [--old-seek-failure]`: a YouTube video played a few seconds, then
    // sent to S s as the progress bar sends it, and where it is each second
    // after (user 2026-10-22: a jump to 10:30 went to the end — the
    // companion answered the seek 429). `--refuse-from`: the relay answers
    // so itself for bytes from there on, that many times. `--seek-paused`:
    // paused first, played again halfway through. `--old-seek-failure`: a
    // failed seek handled as before, to compare with.
    if (_arg(args, '--yt-seek') case final video?) {
      YtStreamRelay.debugRefuseFrom = int.tryParse(
        _arg(args, '--refuse-from') ?? '',
      );
      YtStreamRelay.debugRefuseWith =
          int.tryParse(_arg(args, '--refuse-with') ?? '') ?? 429;
      YtStreamRelay.debugRefuseTimes =
          int.tryParse(_arg(args, '--refuse-times') ?? '') ?? 2;
      PlPlayerController.debugOldSeekFailure = args.contains(
        '--old-seek-failure',
      );
      try {
        await scenario(
          'ytSeek',
          () => _ytSeek(
            video,
            seekTo: int.tryParse(_arg(args, '--seek-to') ?? '') ?? 630,
            sampleFor: int.tryParse(_arg(args, '--sample-for') ?? '') ?? 25,
            paused: args.contains('--seek-paused'),
          ),
        );
      } finally {
        YtStreamRelay.debugRefuseFrom = null;
        PlPlayerController.debugOldSeekFailure = false;
      }
    }
    // `--yt-step-down VIDEO [--step-at 15] [--sample-for 25]
    // [--old-step-down]`: a YouTube video played, then stepped down as the
    // health watch steps it, with the relay refusing (429) the requests the
    // second player makes — as an Invidious companion answered it in the
    // user's copy (2026-11-05: the reopen after threw 19 s of buffer away
    // for 38.8 s of loading). Passes when the streams playing are kept and
    // play on, at the height they had. `--old-step-down`: reopened as before.
    if (_arg(args, '--yt-step-down') case final video?) {
      PlPlayerController.debugOldStepDown = args.contains('--old-step-down');
      try {
        await scenario(
          'ytStepDown',
          () => _ytStepDown(
            video,
            stepAt: int.tryParse(_arg(args, '--step-at') ?? '') ?? 15,
            sampleFor: int.tryParse(_arg(args, '--sample-for') ?? '') ?? 25,
          ),
        );
      } finally {
        PlPlayerController.debugOldStepDown = false;
        YtStreamRelay.debugRefuseFrom = null;
      }
    }
    // `--yt-dry-hold VIDEO [--cut-mb 8] [--old-dry]`: the video stream of
    // every URL the page gets cut short and answered 403 from there, the
    // sound whole — as inv-us2.nadeko.net's companion did (the user's copy,
    // 2026-11-06: the sound played on for 20 s over a picture standing at
    // 399 s, and each new source was asked for where the sound had got to).
    // Passes when, once the track runs dry, the playhead stands and the
    // next URLs are asked for where the picture stopped. `--old-dry`: the
    // sound plays on, as before.
    if (_arg(args, '--yt-dry-hold') case final video?) {
      PlPlayerController.debugOldDry = args.contains('--old-dry');
      // in the relay: a proxy in front of it is a hop it refuses (not https)
      YtStreamRelay.debugCutVideoAt =
          ((double.tryParse(_arg(args, '--cut-mb') ?? '') ?? 8) * (1 << 20))
              .round();
      // the hold alone: no recovery to another host, no step in quality —
      // the transport recovery switched hosts at the cut before the sound
      // ran past the picture (2026-11-06 run). Where the next source would
      // open is read from the player: what the page's failover asks at
      PlPlayerController.debugDisableRecovery = true;
      PlPlayerController.debugNoHealthSteps = true;
      try {
        await scenario('ytDryHold', () => _ytDryHold(video));
      } finally {
        YtStreamRelay.debugCutVideoAt = null;
        PlPlayerController.debugOldDry = false;
        PlPlayerController.debugDisableRecovery = false;
        PlPlayerController.debugNoHealthSteps = false;
      }
    }
    // `--yt-first-open-fails VIDEO [--sample-for 40]
    // [--old-open-failure]`: the first open's first request (the video's:
    // the EDL opens it first, and mpv stops there) answered 502 by the
    // relay, every request after it relayed. The YouTube page's first open
    // came to nothing so and sat at 0 s, nothing tried (2026-11-07).
    // Passes when it plays within 15 s of the page being ready.
    // `--old-open-failure`: left as before.
    if (_arg(args, '--yt-first-open-fails') case final video?) {
      PlPlayerController.debugOldOpenFailure = args.contains(
        '--old-open-failure',
      );
      YtStreamRelay.debugFailFirstOf = 1;
      try {
        await scenario(
          'ytFirstOpenFails',
          () => _ytFirstOpenFails(
            video,
            sampleFor: int.tryParse(_arg(args, '--sample-for') ?? '') ?? 40,
          ),
        );
      } finally {
        YtStreamRelay.debugFailFirstOf = 0;
        PlPlayerController.debugOldOpenFailure = false;
      }
    }
    // `--yt-host-refused VIDEO [--refuse-at 10] [--sample-for 40]
    // [--old-refused]`: a YouTube video played, then every request for the
    // host its video stream comes from answered 403 by the relay and the
    // streams reopened — an Invidious companion refusing this machine
    // (user 2026-11-06 「2改」: new URLs were asked of the same instance,
    // some 12 s before another host). Passes when another host plays within
    // 8 s of the reopen. `--old-refused`: new URLs first, as before.
    if (_arg(args, '--yt-host-refused') case final video?) {
      PlPlayerController.debugOldRefusal = args.contains('--old-refused');
      // `--yt-only-instances a.example,b.example`: those alone asked (the
      // last resort after a refusal is only reached with no other left)
      YtInvidiousSource.debugHosts = _arg(
        args,
        '--yt-only-instances',
      )?.split(',').map((h) => 'https://${h.trim()}').toList();
      try {
        await scenario(
          'ytHostRefused',
          () => _ytHostRefused(
            video,
            refuseAt: int.tryParse(_arg(args, '--refuse-at') ?? '') ?? 10,
            sampleFor: int.tryParse(_arg(args, '--sample-for') ?? '') ?? 40,
          ),
        );
      } finally {
        YtStreamRelay.debugRefuseHost = null;
        PlPlayerController.debugOldRefusal = false;
        YtInvidiousSource.debugHosts = null;
      }
    }
    // `--preview-sheet FILE`: the preview sheets of FILE written beside it
    // (PreviewSheet, user 2026-11-06). Passes when there is a frame for each
    // time asked, each taken within 0.25 s of it, the sheets are there and
    // progress was told of each frame. Their pixels are checked outside,
    // against ffmpeg's frames at the same times.
    if (_arg(args, '--preview-sheet') case final file?) {
      await scenario('previewSheet', () => _previewSheet(file));
    }
    // `--yt-gate-put VIDEO [--old-gate-put]`: the page fails with only a
    // gated instance left (user 2026-11-06: 只剩下需要验证的直接弹验证), the
    // in-app browser a stand-in that records what it is asked and is closed.
    // Passes when the gate is put to the viewer at once, once: a second
    // failure does not open it again. `--old-gate-put`: the button only.
    if (_arg(args, '--yt-gate-put') case final video?) {
      YtVideoController.debugNoGatePut = args.contains('--old-gate-put');
      try {
        await scenario('ytGatePut', () => _ytGatePut(video));
      } finally {
        YtVideoController.debugNoGatePut = false;
      }
    }
    // `--yt-gate-pass INSTANCE [--video ID]`: the instance's gate got past
    // in the app's own browser without a window, then the video asked of
    // that instance alone with it (user 2026-11-06: no outside browser).
    // Passes when the video is served. Gandalf (invidious.nerdvpn.de) goes
    // through by itself; a CAPTCHA (yt.chocolatemoo53.com) does not, and is
    // then among the gated hosts the page offers to verify.
    if (_arg(args, '--yt-gate-pass') case final host?) {
      await scenario(
        'ytGatePass',
        () => _ytGatePass(host, _arg(args, '--video') ?? 'FUIF16PhO50'),
      );
    }
    // `--give-up BILI_URL [--watch-for 45] [--old-give-up]`: every host cuts
    // the streams 2 MB in and answers 429 from there on, until 视频无法播放;
    // then whether anything more is tried by itself (the user's copy,
    // 2026-11-05: another host and new URLs every 12 s for minutes after).
    // Passes when nothing is. `--old-give-up`: the steps go on, as before.
    if (_arg(args, '--give-up') case final target?) {
      PlPlayerController.debugOldGiveUp = args.contains('--old-give-up');
      try {
        await scenario(
          'giveUp',
          () => _giveUp(
            target,
            watchFor: int.tryParse(_arg(args, '--watch-for') ?? '') ?? 45,
          ),
        );
      } finally {
        PlPlayerController.debugOldGiveUp = false;
      }
    }
    if (_arg(args, '--quality-codecs') case final video?) {
      await scenario('qualityCodecs', () => _qualityCodecs(video));
    }
    if (_arg(args, '--probe-playback') case final url?) {
      final seconds = int.tryParse(_arg(args, '--probe-secs') ?? '') ?? 20;
      await scenario('probePlayback', () => _probePlayback(url, seconds));
    }
    if (_arg(args, '--asr-download') case final dir?) {
      await scenario(
        'asrDownload',
        () => _asrDownload(dir, english: args.contains('--with-english')),
      );
    }
    if (args.contains('--comment-translate-probe')) {
      await scenario('commentTranslateProbe', _commentTranslateProbe);
    }
    // the per-comment button and the bilingual layout, as screenshots
    // (user 2026-10-01): `--comment-bilingual BILI_URL`,
    // `--yt-comment-bilingual ID`, with `--shots DIR`
    if (_arg(args, '--comment-bilingual') case final url?) {
      _shots = _arg(args, '--shots') ?? _shots;
      await scenario('commentBilingualBili', () => _commentBilingualBili(url));
    }
    if (_arg(args, '--yt-comment-bilingual') case final video?) {
      _shots = _arg(args, '--shots') ?? _shots;
      await scenario('commentBilingualYt', () => _commentBilingualYt(video));
    }
    // `--yt-shell-probe ID`: what the YouTube page does where the bilibili
    // page has a rule (Esc in fullscreen, D, the screen ratio, 返回主页 in
    // fullscreen; the watch-page inventory, 2026-10-28)
    if (_arg(args, '--yt-shell-probe') case final video?) {
      await scenario('ytShellProbe', () => _ytShellProbe(video));
    }
    // `--yt-fullscreen-reply ID [--window-size WxH]`: the comments scrolled
    // down, fullscreen on and off; the list where it was (user 2026-10-28:
    // it came back at the top)
    if (_arg(args, '--yt-fullscreen-reply') case final video?) {
      Size? window;
      if (_arg(args, '--window-size')?.split('x') case [final w, final h]
          when double.tryParse(w) != null && double.tryParse(h) != null) {
        window = Size(double.parse(w), double.parse(h));
      }
      _shots = _arg(args, '--shots') ?? _shots;
      await scenario(
        'ytFullscreenReply',
        () => _ytFullscreenReply(video, window),
      );
    }
    if (_arg(args, '--net-probe') case final url?) {
      // the app's own sockets (Dart), to a host the player could not reach:
      // tells a blocked destination from a blocked player
      await scenario('netProbe', () async {
        final client = HttpClient()
          ..connectionTimeout = const Duration(seconds: 30);
        final clock = Stopwatch()..start();
        try {
          final request = await client.getUrl(Uri.parse(url));
          final connectedMs = clock.elapsedMilliseconds;
          request.headers
            ..set(HttpHeaders.userAgentHeader, BrowserUa.pc)
            ..set(HttpHeaders.refererHeader, 'https://www.bilibili.com')
            ..set(HttpHeaders.rangeHeader, 'bytes=0-1023');
          final response = await request.close();
          await response.drain<void>();
          return {
            'pass': true,
            'connectedMs': connectedMs,
            'status': response.statusCode,
            'totalMs': clock.elapsedMilliseconds,
          };
        } catch (e) {
          return {
            'pass': false,
            'error': '$e',
            'ms': clock.elapsedMilliseconds,
          };
        } finally {
          client.close(force: true);
        }
      });
    }
    if (on('--dialog-probe')) {
      // the app's own dialogs, shown in the real app: a widget test with a
      // plain MaterialApp let one built on the wrong material library pass
      await scenario('dialogProbe', () async {
        final context = Get.context!;
        showQrShare(
          context,
          url: 'https://www.bilibili.com/video/BV18yt46NEC5',
        );
        await Future.delayed(const Duration(seconds: 2));
        Get.back<void>();
        await Future.delayed(const Duration(milliseconds: 500));
        FailureReport.show('测试弹窗', '自测显示失败弹窗');
        await Future.delayed(const Duration(seconds: 2));
        await SmartDialog.dismiss(tag: 'failure:测试弹窗');
        await Future.delayed(const Duration(milliseconds: 500));
        return {'pass': true};
      });
    }
    if (args.contains('--scan-probe')) {
      await scenario('scanProbe', () async {
        ScanPage.debugProblem = null;
        ScanPage.debugFrames = 0;
        ScanPage.debugRead = null;
        // --scan-wait: time to hold a code up to the camera
        final wait = int.tryParse(_arg(args, '--scan-wait') ?? '') ?? 8;
        final read = scanQrCode();
        final clock = Stopwatch()..start();
        while (ScanPage.debugRead == null &&
            clock.elapsed < Duration(seconds: wait)) {
          await Future.delayed(const Duration(milliseconds: 200));
        }
        final result = {
          'pass': true,
          'problem': ScanPage.debugProblem,
          'frames': ScanPage.debugFrames,
          'read': ScanPage.debugRead,
          'readAfterMs': ScanPage.debugRead == null
              ? null
              : clock.elapsedMilliseconds,
        };
        // a code read closes the page by itself
        if (ScanPage.debugRead == null) Get.back<void>();
        await read;
        await Future.delayed(const Duration(seconds: 1));
        return result;
      });
    }
    if (_arg(args, '--asr-start-probe') case final given?) {
      // @path: the URL read from a file. On a phone the arguments come
      // through `am --esa`, which splits at every comma, and a stream URL
      // has commas (`uparams=e,mid,…`); the start list takes + for the same
      // reason
      final source = given.startsWith('@')
          ? File(given.substring(1)).readAsStringSync().trim()
          : given;
      await scenario(
        'asrStartProbe',
        () => _asrStartProbe(
          source,
          at: [
            for (final a in (_arg(args, '--at') ?? '0,120,300').split(
              RegExp('[,+]'),
            ))
              double.parse(a),
          ],
          window: double.tryParse(_arg(args, '--window') ?? '') ?? 40,
          dir: _arg(args, '--dir') ?? path.join(tmpDirPath, 'asr_probe'),
        ),
      );
    }
    if (_arg(args, '--asr-export-probe') case final file?) {
      await scenario(
        'asrExportProbe',
        () => _asrExportProbe(
          file,
          dir: _arg(args, '--export-dir') ?? path.join(tmpDirPath, 'export'),
        ),
      );
    }
    if (_arg(args, '--asr-leak') case final source?) {
      await scenario(
        'asrLeak',
        () => _asrLeak(
          source,
          cycles: int.tryParse(_arg(args, '--cycles') ?? '') ?? 20,
          settleMs: int.tryParse(_arg(args, '--settle-ms') ?? '') ?? 3000,
        ),
      );
    }
    if (_arg(args, '--asr-session') case final given?) {
      // @path: the URL read from a file (see --asr-start-probe)
      final source = given.startsWith('@')
          ? File(given.substring(1)).readAsStringSync().trim()
          : given;
      final playheadSpeed = double.tryParse(
        _arg(args, '--asr-playhead-speed') ?? '',
      );
      await scenario(
        'asrSession',
        () => _asrSession(
          source,
          srtOut: _arg(args, '--asr-srt'),
          power: asrSessionPower(
            _arg(args, '--asr-power'),
            playhead: playheadSpeed != null,
          ),
          playheadSpeed: playheadSpeed,
          offAt: double.tryParse(_arg(args, '--asr-off-at') ?? ''),
          onAt: double.tryParse(_arg(args, '--asr-on-at') ?? ''),
          stopAt: double.tryParse(_arg(args, '--asr-stop-at') ?? ''),
          // as a bilibili FLV fallback or an Android document is: one run
          // from 0, restarted from 0 (TODO 31)
          seekable: !args.contains('--asr-unseekable'),
          english: switch (_arg(args, '--asr-english')) {
            '1' => true,
            '0' => false,
            _ => null,
          },
        ),
      );
    }
    if (_arg(args, '--asr-seam-probe') case final given?) {
      final source = given.startsWith('@')
          ? File(given.substring(1)).readAsStringSync().trim()
          : given;
      await scenario(
        'asrSeamProbe',
        () => _asrSeamProbe(
          source,
          at: [
            for (final a in (_arg(args, '--at') ?? '240+120').split(
              RegExp('[,+]'),
            ))
              double.parse(a),
          ],
          lead: double.tryParse(_arg(args, '--lead') ?? '') ?? 45,
          out: _arg(args, '--seam-out'),
        ),
      );
    }
    if (_arg(args, '--asr-seek-probe') case final given?) {
      // @path: the URL read from a file (see --asr-start-probe)
      final source = given.startsWith('@')
          ? File(given.substring(1)).readAsStringSync().trim()
          : given;
      await scenario(
        'asrSeekProbe',
        () => _asrSeekProbe(
          source,
          seeks: [
            for (final a in (_arg(args, '--seek') ?? '1800').split(
              RegExp('[,+]'),
            ))
              double.parse(a),
          ],
          window: double.tryParse(_arg(args, '--window') ?? '') ?? 30,
          dwell: int.tryParse(_arg(args, '--dwell') ?? '') ?? 0,
        ),
      );
    }
    if (_arg(args, '--asr') case final source?) {
      await scenario(
        'asr',
        () => _asr(
          source,
          modelDir: _arg(args, '--asr-models'),
          forceLanguage: _arg(args, '--asr-language'),
          srtOut: _arg(args, '--asr-srt'),
          pcmOut: _arg(args, '--asr-pcm'),
        ),
      );
    }

    if (overlayWatch != null) {
      await scenario('debugOverlay', overlayWatch.finish);
    }

    // the hooks' outcome, the F0 record, and the screen the watch-page
    // checks ran on (runner 补充⑦: reports of two screens are not compared)
    if (hooks.containsKey('failOpenCid')) {
      hooks['failOpenCidUsed'] = PlPlayerController.debugFailOpenCid == null;
    }
    if (SelfTestProbe.recorder case final recorder?) {
      recorder.stop();
      report['fsRecord'] = recorder.toJson();
    }
    if (checks.any((c) => wpChecks.contains(c['name']))) {
      final display = await WpRead.display().timeout(
        const Duration(seconds: 5),
        onTimeout: () => WpRead.unread('display: no answer'),
      );
      // not written off Windows: a missing display is "not checked"
      if (!(display is Map && display[r'$unread'] == 'notWindows')) {
        report['display'] = display;
      }
    }
    report
      ..['pass'] = ok
      // what the app noted on the way (slow and failed requests, the
      // player's errors): the report says why, not only that
      ..['eventLog'] = EventLog.recent
      ..['finishedAt'] = DateTime.now().toIso8601String();
    await File(out).writeAsString(
      const JsonEncoder.withIndent('  ', _reportEncodable).convert(report),
    );
    appExit(ok ? 0 : 1);
  }

  /// JSON has no NaN or infinity: a reading that comes out as one is
  /// written as a reading that could not be taken
  /// (test/mutants/WP_REPORT_SHAPE.md 「Unreadable readings」). Left to the
  /// encoder it throws, no report is written and the app never exits (an
  /// offline page's comment tab once did, with a NaN among its readings).
  static Object? _reportEncodable(Object? value) => value is double
      ? {r'$unread': 'nonFinite:$value'}
      : (value as dynamic).toJson();

  // ------------------------------------------------------------ watch page
  //
  // The base the watch-page checks stand on (design §5 S0b; the report
  // shape is test/mutants/WP_REPORT_SHAPE.md, the readings
  // lib/utils/self_test_watch.dart).

  /// The S0a hooks' self-test options, set at the start of the run:
  ///
  /// - `--fail-open-cid C`: the player's next open of part C fails, once
  ///   ([PlPlayerController.debugFailOpenCid], R10b);
  /// - `--fs-scope`: the probe scope on the bilibili page
  ///   ([SelfTestProbe.fsScope], F0), inserted from the page's first build;
  /// - `--fs-record`: the F0 record ([FsProbeRecorder]) from the start of
  ///   the run, written into the report's `fsRecord`;
  /// - `--wp-walks on|off`: the readings walk the tree or not (u#11's
  ///   control, [WpRead.walks]); either starts the F0 record, whose
  ///   `rebuilds` the control compares;
  /// - `--release-gate S|covered [--release-gate-tag T]`: the subtitle gate
  ///   of bilibili page T (the first one mounted without a tag) let down
  ///   ([VideoDetailController.debugReleaseGate], R9c) S s after the page
  ///   is mounted, or the moment another route covers it.
  ///
  /// Returns what is wrong with them, or null; [hooks] gets what was set.
  static String? _setWatchPageHooks(
    List<String> args,
    Map<String, Object?> hooks,
  ) {
    if (_arg(args, '--fail-open-cid') case final cid?) {
      final n = int.tryParse(cid);
      if (n == null) return '--fail-open-cid takes a cid, not "$cid"';
      PlPlayerController.debugFailOpenCid = n;
      hooks['failOpenCid'] = n;
    }
    if (args.contains('--fs-scope')) {
      SelfTestProbe.fsScope = true;
      hooks['fsScope'] = true;
    }
    switch (_arg(args, '--wp-walks')) {
      case null:
        break;
      case final w && ('on' || 'off'):
        WpRead.walks = w == 'on';
        hooks['wpWalks'] = w;
      case final other:
        return '--wp-walks takes on or off, not "$other"';
    }
    if (args.contains('--fs-record') || args.contains('--wp-walks')) {
      SelfTestProbe.recorder = FsProbeRecorder()..start();
      hooks['fsRecord'] = true;
    }
    if (_arg(args, '--release-gate') case final at?) {
      if (at != 'covered' && int.tryParse(at) == null) {
        return '--release-gate takes seconds or "covered", not "$at"';
      }
      final release = <String, Object?>{'when': at};
      hooks['releaseGate'] = release;
      unawaited(
        _releaseGateWhen(at, _arg(args, '--release-gate-tag'), release),
      );
    }
    return null;
  }

  /// Waits for the bilibili page [tag] (the first one mounted), then for
  /// [when], and lets its gate down; [out] records when and on which page.
  static Future<void> _releaseGateWhen(
    String when,
    String? tag,
    Map<String, Object?> out,
  ) async {
    final seconds = int.tryParse(when);
    final clock = Stopwatch()..start();
    // the page, chosen once: the one named, or the first bilibili page
    // mounted (the page table keeps the order pages were mounted in)
    String? locked = tag;
    Stopwatch? mounted;
    while (clock.elapsed < const Duration(minutes: 30)) {
      await Future.delayed(const Duration(milliseconds: 50));
      locked ??= WpRead.mountOrder().firstWhereOrNull(
        (t) => WpRead.find(t).page?.kind == 'bili',
      );
      final t = locked;
      if (t == null) continue;
      final page = WpRead.find(t).page;
      if (page == null || page.kind != 'bili') {
        // the page it waits for went away (or never came, when named)
        if (mounted != null) {
          out
            ..['tag'] = t
            ..['error'] = 'the page went away before the gate was let down';
          return;
        }
        continue;
      }
      mounted ??= Stopwatch()..start();
      final now = seconds != null
          ? mounted.elapsedMilliseconds >= seconds * 1000
          : !identical(Ctl.routes.stack.lastOrNull, page.route);
      if (!now) continue;
      final ctr = Get.find<VideoDetailController>(tag: t);
      final up = ctr.asrPending.value;
      ctr.debugReleaseGate();
      out
        ..['tag'] = t
        ..['atMs'] = clock.elapsedMilliseconds
        ..['gateWasUp'] = up;
      EventLog.add('selftest', 'gate let down ($when) on $t; it was up: $up');
      return;
    }
    out['error'] = 'no bilibili page for the gate within 30 min';
  }

  /// The rule for a check that needs the page to start playback itself
  /// (design §5 S0b, §6.4 R9: `--covered-query`, and `--open-bili` with
  /// `--autoplay`): [needed] and autoplay off in the profile, it is not run
  /// (its report says why, and measured is false), instead of the test
  /// writing the setting, or pressing play, itself. Not [needed], the
  /// check runs with the profile's setting.
  static Map<String, dynamic>? _autoplayRefusal(
    String option, {
    required bool needed,
  }) => !needed || Pref.autoPlayEnable
      ? null
      : {
          'pass': false,
          'measured': false,
          'error':
              '$option needs autoplay on in the profile '
              '(--pref ${SettingBoxKey.autoPlayEnable}:bool=true)',
        };

  /// [body] in the window `--window-size` / `--monitor` ask for (WpWindow),
  /// or refused when the window cannot be made that size; the check's
  /// `window` is the window at its end (`logical` as the app lays out) and
  /// what was asked.
  static Future<Map<String, dynamic>> _inWindow(
    List<String> args,
    Future<Map<String, dynamic>> Function() body,
  ) async {
    final asked = await WpWindow.apply((name) => _arg(args, name));
    if (asked?['error'] case final error?) {
      return {
        'pass': false,
        'measured': false,
        'error': error,
        'window': {...WpRead.appWindow(), 'asked': asked},
      };
    }
    final result = await body();
    result['window'] = {...WpRead.appWindow(), 'asked': ?asked};
    return result;
  }

  static Object _rebuilds() => switch (SelfTestProbe.recorder) {
    final recorder? => Map.of(recorder.rebuilds),
    null => WpRead.unread('noRecorder'),
  };

  /// `--wp-read`: see where it is parsed.
  static Future<Map<String, dynamic>> _wpRead({
    String? tag,
    int hold = 0,
    int rounds = 1,
  }) async {
    await Future.delayed(Duration(seconds: hold));
    final before = _rebuilds();
    Map<String, Object?> one = const {};
    Map<String, Object?> pages = const {};
    for (var i = 0; i < math.max(1, rounds); i++) {
      if (i > 0) await Future.delayed(const Duration(seconds: 1));
      if (tag != null) {
        one = WpRead.read(tag);
      } else {
        pages = WpRead.readAll();
      }
    }
    // a frame or two after the last walk, so a rebuild it caused is counted
    await Future.delayed(const Duration(seconds: 1));
    final bool measured;
    final Object end;
    if (tag != null) {
      measured = one['measured'] == true;
      end = one;
    } else {
      measured =
          pages.isNotEmpty &&
          pages.values.every((p) => p is Map && p['measured'] == true);
      end = pages.length == 1
          ? pages.values.single!
          : WpRead.unread(pages.isEmpty ? 'noPage' : 'severalPages');
    }
    return {
      'pass': measured,
      'measured': measured,
      'tags': WpRead.tags(),
      'end': end,
      if (tag == null) 'pages': pages,
      'window': WpRead.appWindow(),
      'control': {
        'walks': WpRead.walks ? 'on' : 'off',
        'rebuildsBefore': before,
        'rebuilds': _rebuilds(),
      },
    };
  }

  // ------------------------------------------------------------ wp steps

  /// `--wp-open SPEC --wp-steps "STEP;STEP;..." [--wp-ready play|page]
  /// [--wp-hold S] [--wp-query-delay S] [--window-size WxH] [--shots DIR]`:
  /// the watch-page behaviour checks of design §6.4 (S0b), check `wpSteps`.
  /// One page is opened in the window --window-size sets (its first build
  /// is at that size), waited for (`play`: until it plays, refused up front
  /// with autoplay off; `page`: only until it validates; at most S s, 30),
  /// then driven by the steps in order. Every reading is WpRead's of that
  /// page by its tag (self_test_watch.dart): its lists keyed by role, every
  /// list seen earlier in the run still there (`absent: true`, every key
  /// `absent`), plus `kept`: whether the player State, the tab area's
  /// State and each list's Scrollable (same keys) are the same objects as
  /// at the first reading. A recording check: pass = measured = the page
  /// opened and every step ran, every reading validated and every
  /// `require` held. What a regression can change is a value, never a
  /// stop: a step with nothing to act on is skipped and recorded
  /// (events.skipped, and the step's own event); only the harness stops a
  /// run (the window refused, the page never opened, a list that cannot
  /// be seeded, a design precondition). Field tables: test/mutants/wp_fields/.
  ///
  /// SPEC: `offline:<cid:C | avid:A | N>` (a completed download, tag
  /// selftest_wp), `downloads:<cid:C>` (the download page pushed first, so
  /// its controller gives the offline page its whole list, then that
  /// entry opened as the page does), `bili:<url>` (PiliScheme),
  /// `bvid:<BV>:<cid>:vert0|vert1` (PageUtils.toVideoPage with that
  /// isVertical and no dimension, tag selftest_wp, design §6.4 R1
  /// 「isVertical 变化」), `yt:<id>`.
  ///
  /// STEP (`moments`, `events`, `shots` are the report's):
  /// - `read:L` moments[L] = a reading; `shot:L` a screenshot (--shots)
  /// - `settle` (no metrics change for 1 s, then a frame); `wait:MS`
  /// - `size:WxH` the window's content (logical); `maximize`, `restore`
  ///   (these cover a screen: fullscreen batch only). In fullscreen each of
  ///   these reads moments[before:<step>] first (§6.2)
  /// - `fs:inapp|native` reads enterBefore, asks fullscreen as the player's
  ///   button does, reads enterDone once it is done (§6.2: the flag at its
  ///   value, fsProcessing false, 1 s without didChangeMetrics, a frame);
  ///   `fsexit` reads exitBefore and exitDone the same way and records
  ///   events.exitCleared. From the ask to 1 s after exitDone every frame
  ///   is recorded (`frames`, record only)
  /// - `tab:R` the first tab bar's controller to the tab of role R (or
  ///   `#N`); `taptab:R` a tap on that tab, as a pointer does
  /// - `seed:R=PX` list of role R moved to PX (or its end) and verified off
  ///   0 (events[seed:R]; a list that cannot be seeded stops the run);
  ///   `scroll:R=PX|max` the same unverified; `wheel:R=DY*N` N mouse-wheel
  ///   notches of DY over it
  /// - `waitlist:R[@MS]` until list R is there with content and its extent
  ///   unchanged for 1 s (the data / layout milestone; events[step])
  /// - `play`, `pause`, `seek:MS`
  /// - `waitfor:C[@MS]` C one of playing, paused, url, querying, vertical,
  ///   tabs=N, pixels:R>N, max:R>N (20 s by default; events[step] whether
  ///   it came; never a stop)
  /// - `require:C` a design precondition, C as for waitfor or notvertical,
  ///   r5f (R5f's premises; a file stands for the play URL offline),
  ///   grew:A:B (the tab count was A, later B); false = not measured
  /// - `tapbar`, `tapsettings` the portrait branch's collapsed bar (R5)
  ///   and its 「更多设置」 (events.tapbar, events.settings: did a sheet
  ///   open; not built = `{"$unread": "not built"}`, skipped)
  /// - `nullplayed`, `nullurl` the test's own state injections of R5f /
  ///   R5e (playedTime, videoUrl set to null)
  /// - `expandplay[:N]` collapse, play and watch the expand animation, up
  ///   to N attempts for one whose sampled tick lies in the informative
  ///   range (events.expandStarted, events.expand; R5b, M1, T3; see
  ///   _WpRun._expandPlay)
  /// - `tabwatch` records every change of the tab set or index with the
  ///   season panels built (events.tabSeq, R4a; `--wp-tabwatch` starts it
  ///   as soon as the page validates); `snap:L` the controller's scalars
  ///   now, unsettled (events[snap:L]); `opens:mark`, `opens:delta`
  ///   (events.opensDelta: the player's opens since the mark, R5f / R5g)
  /// - `nextep` the pgc page's next episode as the episode panel picks it,
  ///   until the page's cid changes (同步调用 T1)
  ///
  /// The second half's (R7-R15, part 3b; readings in the reading's `more`):
  /// - `push:SPEC` a page over the current one (a SPEC as above, or
  ///   `blank`: no watch page, so the one under it is covered and keeps its
  ///   player); a watch page becomes the current page, named `top`;
  ///   `pop` the route pushed last popped as a back button does;
  ///   `on:main|top` which page the steps after act on and read
  /// - `delay:BV=S|off` that video's play URL held S s (the query-delay
  ///   hook, per video: only the page on top held, R9 / R10)
  /// - `releasegate` the current page's subtitle gate let down (R9c);
  ///   `skipgate` its 先播放视频 (the page's own skipSubtitleGate)
  /// - `playcb:L` the app's play callback called as the lock screen does:
  ///   which page answered (events[playcb:L], R9); `callbacks:L` the play
  ///   callback's log lines since the last push (whether the page under was
  ///   called while the pushed one opened); `hooks:L` which page's the
  ///   player's hooks are (R9 钩子: the public four by method, onReopen and
  ///   onSourceExpired by the values each page had when it was added);
  ///   `state:L` the page there or not, its controller, the routes,
  ///   fullscreen / pip / lock, with no walk
  /// - `key:K` (space, d, enter, escape, l) pressed as a keyboard does;
  ///   `back:L` the navigator's maybePop (the popScope decides; T2, R8);
  ///   both waited out by events (the page gone, or fsProcessing false and
  ///   the window quiet), read before and after in fullscreen or picture in
  ///   picture (`before:<step>`, `after:<step>`, `{gone: true}` for a page
  ///   that went), and recorded with the back handling's log lines and
  ///   `state` (_WpRun._navigate)
  /// - `lock`, `unlock` the controls; `tapcover` the autoplay-off cover
  ///   tapped (handlePlay); `hit:back` a hit test at the top bar's 返回
  ///   (which slot layer gets it, P1)
  /// - `popup:KIND` a bottom sheet opened as its button does (episodes,
  ///   viewpoints, medialist, post, notes, member, pgcdetail, ai, settings,
  ///   reply: see _WpRun._popup); `closesheet` the open one closed as a
  ///   back does
  /// - `probes:L` the Invidious source's range probes so far (their
  ///   statuses, the hosts left out); `--yt-source invidious|direct` picks
  ///   the YouTube page's source from the first open
  /// - `pip`, `pipexit` desktop picture in picture (covers a screen: batch)
  /// - conditions for waitfor / require, beside the ones above: owns,
  ///   notowns, dserror, standin, playerup (the stand-in gone), gate,
  ///   season, viewpoints, medialist, ytready, ytfailed
  ///
  /// Android (part 6a, design §6.3 and §6.4's phone items; the driver is
  /// test/android/wp_adb.ps1, the tables test/android/wp_fields/). Every
  /// reading has an `android` part there (self_test_watch.dart), and
  /// events.android the settings the run started with:
  /// - `fs:inapp|native@portrait|landscape|any`, `fsexit@...`: on Android
  ///   the orientation the step asks for is part of 「完成」 (§6.2 v13: the
  ///   window's orientation as well, at most 5 s after the flag, else not
  ///   measured); events[<moment>Rotation] the ask, the flag, the
  ///   orientation's arrival (ms on the run's clock) and every size the
  ///   frames saw from the ask (F0). After fsexit the frames go on 3 s (F0:
  ///   at least 2 s after the exit). Required on Android, refused off it
  /// - `host:ACTION` the host does ACTION (rotate:0|1|2|3: user_rotation;
  ///   home; front: the activity brought back; landscape, portrait: the
  ///   window made that shape the way the driver was told, R8): the test
  ///   writes `<out>.host` {n, token, action}, the driver does it and sets
  ///   `debug.librepili.ack` to the token, the test waits for that (60 s,
  ///   else stopped); events[host:ACTION#n] the two times
  /// - `sys:L` events[sys:L] the system's side with no page
  ///   (WpRead.androidSystem): after a page has gone
  /// - `syspip` system picture in picture as the player's button asks it
  ///   (PlPlayerController.enterPip); waits for the activity to be in it
  ///   (events.syspip). Conditions `pip`, `nopip`, `portrait`, `landscape`
  /// - `setbrightness:V` the app's brightness set as the brightness swipe
  ///   does (PLVideoPlayer.setBrightness without its indicator);
  ///   `brightness:L` events[brightness:L]: whether the app's brightness is
  ///   changed, and to what (R9)
  /// - `closeall` the top bar's 返回主页 (onCloseAll); events.closeall
  /// `--wipe-profile NAME` (repeatable): the named self-test profiles'
  /// folders deleted, both of them, beside this run's own: the data folder
  /// (`<files>/selftest-NAME`, Hive, downloads) and the temp one
  /// (`<cache>/LibrePili/selftest-NAME`). For the phone (design §6.3
  /// 「交替与 profile」: each pass's profiles deleted after it): a release
  /// build's private storage is out of the shell's reach (`run-as` needs a
  /// debuggable package), so the app deletes them, run by
  /// test/android/wp_adb.ps1 under its own fixed profile. Only names
  /// starting `wp` (the driver's), of letters, digits, `-` and `_`, never
  /// this run's own; anything else is refused, not cleaned. pass = every
  /// folder that was there is gone.
  static Future<Map<String, dynamic>> _wipeProfiles(List<String> args) async {
    if (!Platform.isAndroid) {
      return {'pass': false, 'error': '--wipe-profile: Android only'};
    }
    final names = [
      for (var i = 0; i < args.length - 1; i++)
        if (args[i] == '--wipe-profile') args[i + 1],
    ];
    final own = selfTestProfileDir;
    final dataRoot = Directory(appSupportDirPath).parent.path;
    final tempRoot = Directory(tmpDirPath).parent.path;
    final out = <Map<String, Object?>>[];
    var ok = names.isNotEmpty;
    for (final name in names) {
      final folder = 'selftest-$name';
      if (!RegExp(r'^wp[A-Za-z0-9_-]*$').hasMatch(name) || folder == own) {
        out.add({'name': name, 'refused': true});
        ok = false;
        continue;
      }
      final dirs = <String, Object?>{};
      for (final root in [dataRoot, tempRoot]) {
        final dir = Directory(path.join(root, folder));
        if (!dir.existsSync()) {
          dirs[dir.path] = 'absent';
          continue;
        }
        try {
          await dir.delete(recursive: true);
          dirs[dir.path] = dir.existsSync() ? 'still there' : 'deleted';
        } catch (e) {
          dirs[dir.path] = 'error: $e';
        }
        if (dirs[dir.path] != 'deleted') ok = false;
      }
      out.add({'name': name, 'dirs': dirs});
    }
    return {
      'pass': ok,
      'own': own,
      'dataRoot': dataRoot,
      'tempRoot': tempRoot,
      'profiles': out,
    };
  }

  static Future<Map<String, dynamic>> _wpSteps(List<String> args) async {
    final spec = _arg(args, '--wp-open') ?? '';
    final steps = [
      for (final s in (_arg(args, '--wp-steps') ?? '').split(';'))
        if (s.trim().isNotEmpty) s.trim(),
    ];
    final run = _WpRun(spec, steps)..hostOut = _arg(args, '--out');
    if (Platform.isAndroid) {
      // the settings the phone items depend on (§6.3 「转屏」: every Android
      // run reports them)
      run.events['android'] = {
        'sdk': DeviceUtils.sdkInt,
        'horizontalScreen': Pref.horizontalScreen,
        'fullScreenMode': Pref.fullScreenMode.name,
        'enableVerticalExpand': Pref.enableVerticalExpand,
        'removeSafeArea': Pref.removeSafeArea,
        'autoPiP': Pref.autoPiP,
        'setSystemBrightness': Pref.setSystemBrightness,
      };
    }
    // `--yt-source invidious|direct` as the other YouTube checks take it
    // (set later in the run for them): the YouTube page's source from the
    // first open (§6.4 YouTube 不同: the Invidious probe)
    switch (_arg(args, '--yt-source')) {
      case 'invidious':
        YtVideoController.debugSourceMode = YtSourceMode.fallbackOnly;
        run.events['ytSource'] = 'invidious';
      case 'direct':
        YtVideoController.debugSourceMode = YtSourceMode.directOnly;
        run.events['ytSource'] = 'direct';
      case null:
        break;
      case final other:
        return run.result(
          error: '--yt-source takes invidious or direct, not "$other"',
        );
    }
    if (_arg(args, '--wp-query-delay') case final s?) {
      final seconds = int.tryParse(s);
      if (seconds == null) {
        return run.result(error: '--wp-query-delay takes seconds, not "$s"');
      }
      run.delay('*', seconds);
      run.events['queryDelay'] = seconds;
    }
    try {
      final tag = await _wpOpenPage(spec, run);
      if (tag == null) return run.result(error: run.error ?? 'no page');
      run
        ..tag = tag
        ..kind = WpRead.find(tag).page!.kind
        ..addPage('main', tag)
        ..note('opened $tag (${WpRead.find(tag).page!.kind})');
      // `--wp-tabwatch`: the tab watch from the moment the page validates,
      // before it is ready (R4a: the collection can come in the first
      // second)
      if (args.contains('--wp-tabwatch')) await run.step('tabwatch');
      await run.ready(
        _arg(args, '--wp-ready') ?? 'play',
        int.tryParse(_arg(args, '--wp-hold') ?? '') ?? 30,
      );
      for (final step in steps) {
        run.note(step);
        await run.step(step);
      }
      return run.result();
    } on _WpStop catch (stop) {
      return run.result(error: stop.reason);
    } catch (e, s) {
      return run.result(error: '$e', stack: '$s');
    } finally {
      run.dispose();
      VideoDetailController.debugQueryDelay = null;
    }
  }

  /// [spec]'s page opened (see [_wpSteps]); its tag once it validates, or
  /// null with [_WpRun.error] set.
  static Future<String?> _wpOpenPage(
    String spec,
    _WpRun run, {
    String fixedTag = 'selftest_wp',
  }) async {
    final before = WpRead.tags().toSet();
    final colon = spec.indexOf(':');
    final kind = colon < 0 ? spec : spec.substring(0, colon);
    final rest = colon < 0 ? '' : spec.substring(colon + 1);
    String? tag;
    switch (kind) {
      case 'offline':
        final entry = await _wpDownload(rest.isEmpty ? null : rest, run);
        if (entry == null) return null;
        tag = fixedTag;
        unawaited(
          PageUtils.toVideoPage(
            aid: entry.avid,
            cid: entry.cid,
            cover: entry.cover,
            title: entry.showTitle,
            isVertical: entry.pageData?.isVertical ?? false,
            extraArguments: {
              'sourceType': SourceType.file,
              'entry': entry,
              'dirPath': entry.entryDirPath,
              'heroTag': tag,
            },
          ),
        );
      case 'downloads':
        // the download page first: the offline page's list (and its jump
        // to the one playing) comes from its controller (design §5 素材)
        unawaited(Get.toNamed('/download'));
        final clock = Stopwatch()..start();
        while (clock.elapsed < const Duration(seconds: 20) &&
            !(Get.isRegistered<DownloadPageController>() &&
                Get.find<DownloadPageController>().pages.isNotEmpty)) {
          await Future.delayed(const Duration(milliseconds: 100));
        }
        if (!Get.isRegistered<DownloadPageController>()) {
          run.error = 'the download page did not open';
          return null;
        }
        run.events['downloadPageRows'] =
            Get.find<DownloadPageController>().pages.length;
        await Future.delayed(const Duration(seconds: 1));
        final entry = await _wpDownload(rest, run);
        if (entry == null) return null;
        unawaited(
          Get.find<DownloadService>().platformOf(entry).openOffline(entry),
        );
      case 'bili':
        unawaited(PiliScheme.routePushFromUrl(rest));
      case 'bvid':
        final parts = rest.split(':');
        final cid = parts.length == 3 ? int.tryParse(parts[1]) : null;
        if (cid == null || (parts[2] != 'vert0' && parts[2] != 'vert1')) {
          run.error = '--wp-open bvid:<BV>:<cid>:vert0|vert1, not "$spec"';
          return null;
        }
        tag = fixedTag;
        unawaited(
          PageUtils.toVideoPage(
            bvid: parts[0],
            cid: cid,
            isVertical: parts[2] == 'vert1',
            extraArguments: {'heroTag': tag},
          ),
        );
      case 'archive':
        // archive:<BV>:<cid>:<aid>:<mid>: the page opened with the
        // arguments that make it ask the UP's list (mediaList, R7c 播放列表):
        // sourceType archive, mediaId the UP's mid, oid the aid,
        // isContinuePlaying. The UP page's 播放全部 (member_video
        // controller.dart) passes more: the video's title and dimension,
        // its own favTitle and sort, and oid as a String; none of them
        // decides whether mediaList comes back
        final parts = rest.split(':');
        final ids = [for (final p in parts.skip(1)) int.tryParse(p)];
        if (parts.length != 4 || ids.contains(null)) {
          run.error = '--wp-open archive:<BV>:<cid>:<aid>:<mid>, not "$spec"';
          return null;
        }
        tag = fixedTag;
        unawaited(
          PageUtils.toVideoPage(
            bvid: parts[0],
            cid: ids[0]!,
            extraArguments: {
              'sourceType': SourceType.archive,
              'mediaId': ids[2],
              'oid': ids[1],
              'favTitle': 'selftest: 播放全部',
              'desc': false,
              'isContinuePlaying': true,
              'heroTag': tag,
            },
          ),
        );
      case 'yt':
        // the page keeps the bare id as its tag when it is the first; a
        // second page of the same video gets a hero tag, found as the page
        // mounted after `before`
        tag = before.contains(rest) ? null : rest;
        unawaited(Get.toNamed('/ytVideo', parameters: {'id': rest}));
      default:
        run.error =
            '--wp-open takes offline:, downloads:, bili:, bvid:, archive: or '
            'yt:, not "$spec"';
        return null;
    }
    final clock = Stopwatch()..start();
    while (clock.elapsed < const Duration(seconds: 30)) {
      await Future.delayed(const Duration(milliseconds: 100));
      final t =
          tag ??
          WpRead.mountOrder().firstWhereOrNull(
            (t) => !before.contains(t) && WpRead.find(t).page != null,
          );
      if (t != null && WpRead.find(t).page != null) return t;
    }
    run.error =
        'the page did not validate within 30 s: '
        '${tag == null ? 'no new page' : WpRead.find(tag).why}';
    return null;
  }

  /// A completed download with its file there, as `--entry` picks one.
  static Future<BiliDownloadEntryInfo?> _wpDownload(
    String? entry,
    _WpRun run,
  ) async {
    final service = Get.find<DownloadService>();
    await service.waitForInitialization;
    final completed = service.downloadList
        .whereType<BiliDownloadEntryInfo>()
        .where((e) => e.mergedPath != null && File(e.mergedPath!).existsSync())
        .toList();
    final found = switch (entry?.split(':')) {
      null => completed.firstOrNull,
      [final n] when (int.tryParse(n) ?? -1) >= 0 => completed.elementAtOrNull(
        int.parse(n),
      ),
      ['cid', final c] when int.tryParse(c) != null =>
        completed.firstWhereOrNull((e) => e.cid == int.parse(c)),
      ['avid', final a] when int.tryParse(a) != null =>
        completed.firstWhereOrNull((e) => e.avid == int.parse(a)),
      _ => null,
    };
    if (found == null) {
      run.error =
          'no completed download for "${entry ?? 'the first'}" '
          '(${completed.length} with a video file)';
    } else {
      run.events['entry'] = {
        'index': completed.indexOf(found),
        'of': completed.length,
        'cid': found.cid,
      };
    }
    return found;
  }

  /// Taps [e]'s centre as a pointer does; false when it has no box.
  static Future<bool> _wpTapElement(Element e) async {
    final box = e.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return false;
    final position = box.localToGlobal(box.size.center(Offset.zero));
    final pointer = ++_pointer;
    final binding = GestureBinding.instance
      ..handlePointerEvent(
        PointerDownEvent(pointer: pointer, position: position),
      );
    await Future.delayed(const Duration(milliseconds: 60));
    binding.handlePointerEvent(
      PointerUpEvent(pointer: pointer, position: position),
    );
    await Future.delayed(const Duration(milliseconds: 300));
    return true;
  }

  // ------------------------------------------------------------ scenarios

  /// LibrePili: did the app come up as far as a person would see it?
  ///
  /// The first thing the CI smoke asks. A run that reached this point has
  /// a process, storage and a first frame; what is left to check is that
  /// the frame is the app — a navigator with a route, a view with a size,
  /// and some text in the tree — and not a blank window, which on a
  /// runner with no desktop is the likeliest way to fail. Framework errors
  /// thrown while the home page built are charged to this check by
  /// [scenario], since nothing earlier collects them.
  static Future<Map<String, dynamic>> _startup() async {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final texts = _visibleTexts();
    return {
      'pass':
          Get.context != null &&
          Get.currentRoute.isNotEmpty &&
          !view.physicalSize.isEmpty &&
          texts.isNotEmpty,
      'route': Get.currentRoute,
      'physicalSize': '${view.physicalSize.width}x${view.physicalSize.height}',
      'devicePixelRatio': view.devicePixelRatio,
      'textsOnScreen': texts.length,
      'someTexts': texts.take(12).toList(),
      // a CI runner's service session has no interactive desktop; recorded
      // so a failure there can be told from one on a real machine
      if (Platform.isWindows)
        'sessionName': Platform.environment['SESSIONNAME'],
    };
  }

  /// LibrePili: after toggling fullscreen, does moving the mouse over the
  /// video bring the control bars back?
  ///
  /// Reported: it does not — the pointer has to leave the player and come
  /// back. The first version of this probe passed, because it reset
  /// showControls to false before each hover and so made every hover a
  /// genuine change — which is exactly the condition the defect needs to be
  /// absent. It also asserted on showControls, and that flag was never the
  /// thing that was wrong: the bar's own position is.
  /// Plays [target] (a bilibili link, or `yt:ID`) a few seconds, pauses
  /// past the URLs' expiry, plays again. Pass: new URLs were asked for, and
  /// playback went on from where it was paused.
  /// [toggle]: paused and resumed the way the play/pause button and space
  /// do. [refused]: the URLs do not expire; instead, after a pause counted
  /// as long (10 s here), the one-byte check is answered 403 — a URL dead
  /// before its expiry, as a changed address leaves it.
  static Future<Map<String, dynamic>> _renewPause(
    String target,
    int expireAfter, {
    bool toggle = false,
    bool refused = false,
  }) async {
    if (refused) {
      PlPlayerController.longPause = const Duration(seconds: 10);
      PlPlayerController.debugCheckUrl = (url) =>
          url.replaceAllMapped(RegExp(r'upsig=[0-9a-f]+'), (_) => 'upsig=0');
      expireAfter = 25;
    } else {
      PlPlayerController.debugExpiresIn = Duration(seconds: expireAfter);
    }
    final start = DateTime.now();
    try {
      final PlPlayerController player;
      if (target.startsWith('yt:')) {
        final videoId = target.substring(3);
        unawaited(Get.toNamed('/ytVideo', parameters: {'id': videoId}));
        await Future.delayed(const Duration(seconds: 4));
        final page = Get.find<YtVideoController>(tag: videoId);
        for (var i = 0; i < 30 && page.stage.value != .ready; i++) {
          await Future.delayed(const Duration(seconds: 1));
        }
        player = page.plPlayerController;
      } else {
        await PiliScheme.routePushFromUrl(target);
        await Future.delayed(const Duration(seconds: 5));
        final page = Get.find<VideoDetailController>(
          tag: Get.parameters['heroTag'] ?? Get.arguments?['heroTag'],
        );
        for (var i = 0; i < 30 && !page.videoState.value; i++) {
          await Future.delayed(const Duration(seconds: 1));
        }
        player = page.plPlayerController;
      }
      final opened = DateTime.now();
      await player.play();
      for (var i = 0; i < 30 && player.position.value < 5; i++) {
        await Future.delayed(const Duration(seconds: 1));
      }
      if (toggle) {
        await player.onDoubleTapCenter();
      } else {
        await player.pause();
      }
      await Future.delayed(const Duration(seconds: 1));
      final pausedAt = player.position.value;
      // past the expiry, counted from the open
      final left =
          Duration(seconds: expireAfter + 5) -
          DateTime.now().difference(opened);
      if (left > Duration.zero) await Future.delayed(left);
      final resumed = DateTime.now();
      if (toggle) {
        await player.onDoubleTapCenter();
      } else {
        await player.play();
      }
      final timeline = <int>[];
      for (var i = 0; i < 20; i++) {
        await Future.delayed(const Duration(seconds: 1));
        timeline.add(player.position.value);
      }
      final events = [
        for (final (_, line) in EventLog.entries(since: start)) line,
      ];
      // the line comes in the same millisecond as the play: a little before
      final renewed =
          EventLog.entries(
            since: resumed.subtract(const Duration(seconds: 1)),
          ).any(
            (e) =>
                e.$2.contains('play URLs expired') ||
                e.$2.contains('pause the play URLs answer'),
          );
      // the first second after the reopen may still read where it opened
      final resumedFrom = timeline.firstWhere(
        (p) => p > 0,
        orElse: () => -1,
      );
      final went = timeline.last - resumedFrom;
      return {
        'pass': renewed && (resumedFrom - pausedAt).abs() <= 3 && went >= 10,
        'renewed': renewed,
        'resumedAt': resumed.toIso8601String(),
        'pausedAt': pausedAt,
        'resumedFrom': resumedFrom,
        'advancedSeconds': went,
        'timeline': timeline,
        'events': events,
      };
    } finally {
      PlPlayerController.debugExpiresIn = null;
      PlPlayerController.debugCheckUrl = null;
      PlPlayerController.longPause = const Duration(minutes: 5);
    }
  }

  /// `--subs-reopen BILI_URL`: a subtitle picked, then every way the player
  /// reopens the video under it — is the subtitle still on mpv after each?
  /// (user 2026-10-01: no subtitles after the stream was reopened)
  static Future<Map<String, dynamic>> _subsReopen(String target) async {
    final start = DateTime.now();
    await PiliScheme.routePushFromUrl(target);
    await Future.delayed(const Duration(seconds: 5));
    final page = Get.find<VideoDetailController>(
      tag: Get.parameters['heroTag'] ?? Get.arguments?['heroTag'],
    );
    for (var i = 0; i < 30 && !page.videoState.value; i++) {
      await Future.delayed(const Duration(seconds: 1));
    }
    for (var i = 0; i < 15 && page.subtitles.isEmpty; i++) {
      await Future.delayed(const Duration(seconds: 1));
    }
    final player = page.plPlayerController;
    String read(String name) {
      try {
        return player.videoPlayerController?.getProperty(name) ?? '';
      } catch (_) {
        return '';
      }
    }

    Map<String, Object?> now(String step) => {
      'step': step,
      'at': player.position.value,
      'sid': read('sid'),
      'subTracks': read('track-list/count'),
      'subText': read('sub-text'),
      'pageIndex': page.vttSubtitlesIndex.value,
    };

    final steps = <Map<String, Object?>>[];
    if (page.subtitles.isEmpty) {
      return {'pass': false, 'reason': 'no subtitles on this video'};
    }
    await page.setSubtitle(1);
    await player.play();
    await Future.delayed(const Duration(seconds: 8));
    steps.add(now('picked'));
    final ways = <String, Future<void> Function()>{
      'refreshPlayer': () async => player.refreshPlayer(),
      'onReopen': () async => player.onReopen?.call(),
      'onCdnFailover': () async => player.onCdnFailover?.call(),
      'onSourceExpired': () async => player.onSourceExpired?.call(
        Duration(seconds: player.position.value),
      ),
    };
    for (final way in ways.entries) {
      await way.value();
      await Future.delayed(const Duration(seconds: 10));
      if (!player.playerStatus.isPlaying) await player.play();
      // what follows a reopen (a hand over to a faster host) settles too
      await Future.delayed(const Duration(seconds: 10));
      steps.add(now(way.key));
    }
    final lost = [
      for (final s in steps)
        if (s['sid'] == 'no' || s['sid'] == '') s['step'],
    ];
    return {
      'pass': lost.isEmpty,
      'lostAfter': lost,
      'steps': steps,
      'events': [
        for (final (_, line) in EventLog.entries(since: start)) line,
      ],
    };
  }

  /// `--broken-reopen BILI_URL`: 20 s in, the page reopens on URLs every
  /// host refuses (403, as past their expiry), with no other host to try.
  /// Does the player then call it watched to the end — the heartbeat that
  /// makes bilibili open it at the start? (user 2026-10-01: reopened after
  /// a failure, it started over)
  static Future<Map<String, dynamic>> _brokenReopen(String target) async {
    final start = DateTime.now();
    await PiliScheme.routePushFromUrl(target);
    await Future.delayed(const Duration(seconds: 5));
    final page = Get.find<VideoDetailController>(
      tag: Get.parameters['heroTag'] ?? Get.arguments?['heroTag'],
    );
    for (var i = 0; i < 30 && !page.videoState.value; i++) {
      await Future.delayed(const Duration(seconds: 1));
    }
    final player = page.plPlayerController;
    await player.play();
    for (var i = 0; i < 40 && player.position.value < 20; i++) {
      await Future.delayed(const Duration(seconds: 1));
    }
    final before = player.position.value;
    String broken(String url) =>
        url.replaceAllMapped(RegExp(r'upsig=[0-9a-f]+'), (_) => 'upsig=0');
    page
      ..videoUrl = broken(page.videoUrl!)
      ..audioUrl = page.audioUrl == null ? null : broken(page.audioUrl!);
    PlPlayerController.debugDisableRecovery = true;
    final timeline = <Map<String, Object?>>[];
    try {
      player.onReopen?.call();
      for (var i = 0; i < 40; i++) {
        await Future.delayed(const Duration(seconds: 1));
        timeline.add({
          's': i + 1,
          'position': player.position.value,
          'status': player.playerStatus.value.name,
          'completed': player.videoPlayerController?.state.completed,
        });
      }
    } finally {
      PlPlayerController.debugDisableRecovery = false;
    }
    final events = [
      for (final (_, line) in EventLog.entries(since: start)) line,
    ];
    final completedBeat = events.any((e) => e.contains('heartbeat: completed'));
    return {
      // a failure is not the end of the video
      'pass': !completedBeat,
      'completedHeartbeat': completedBeat,
      'positionBefore': before,
      'timeline': timeline,
      'events': events,
    };
  }

  /// `--mine-entries`: the buttons on 我的 as the viewer sees them (a new
  /// profile is logged out), and that 观看记录 opens the history kept on
  /// this device (user 2026-10-01: logged out, it had no way in).
  static Future<Map<String, dynamic>> _mineEntries() async {
    unawaited(Get.to(() => const MinePage(showBackBtn: true)));
    await Future.delayed(const Duration(seconds: 3));
    final shown = [
      for (final title in const ['离线缓存', '观看记录', '我的订阅', '稍后再看'])
        if (_findElement(_isText(title)) != null) title,
    ];
    final mine = await _shot('mine');
    final tapped = await _tapText('观看记录');
    await Future.delayed(const Duration(seconds: 3));
    final route = Get.currentRoute;
    final history = await _shot('history');
    Get.back();
    await Future.delayed(const Duration(milliseconds: 500));
    Get.back();
    return {
      'pass': tapped && route == '/history' && !shown.contains('稍后再看'),
      'loggedIn': Accounts.main.isLogin,
      'shown': shown,
      'tapped': tapped,
      'route': route,
      'shots': [mine, history],
    };
  }

  /// `--ux-tour BILI_URL|yt:ID [--seed N]`: watched the way a viewer
  /// watches, with Chinese picked as the subtitle language (the user's
  /// setting): played a while, 10 s on, played a while, 10 s back, played a
  /// while, a jump past what is buffered, played a while — the seeks apart,
  /// not one after another (user 2026-10-01). Every second: where playback
  /// is, buffering, quality and host, the subtitle on mpv and its text, the
  /// transcript and translation; for every seek, how long until playback
  /// moves on and until a subtitle line shows. The event log comes with it.
  static Future<Map<String, dynamic>> _uxTour(String target, int seed) async {
    final rng = math.Random(seed);
    final start = DateTime.now();
    int ms() => DateTime.now().difference(start).inMilliseconds;
    final choiceBefore = GStorage.setting.get(SettingBoxKey.subtitleChoice);
    await GStorage.setting.put(SettingBoxKey.subtitleChoice, 'zh');
    try {
      final PlPlayerController player;
      if (target.startsWith('yt:')) {
        final id = target.substring(3);
        unawaited(Get.toNamed('/ytVideo', parameters: {'id': id}));
        await Future.delayed(const Duration(seconds: 4));
        final page = Get.find<YtVideoController>(tag: id);
        for (var i = 0; i < 40 && page.stage.value != .ready; i++) {
          await Future.delayed(const Duration(seconds: 1));
        }
        player = page.plPlayerController;
      } else {
        await PiliScheme.routePushFromUrl(target);
        await Future.delayed(const Duration(seconds: 3));
        final page = Get.find<VideoDetailController>(
          tag: Get.parameters['heroTag'] ?? Get.arguments?['heroTag'],
        );
        for (var i = 0; i < 40 && !page.videoState.value; i++) {
          await Future.delayed(const Duration(seconds: 1));
        }
        player = page.plPlayerController;
      }
      String mpv(String name) {
        try {
          return player.videoPlayerController?.getProperty(name) ?? '';
        } catch (_) {
          return '';
        }
      }

      // the first time the picture moves: what the viewer waits for
      int? playingMs;
      final startPos = player.position.value;
      // how the open went: every change of status, buffering and position
      final openStates = <String>[];
      String? lastState;
      var nudged = false;
      for (var i = 0; i < 600 && playingMs == null; i++) {
        final state =
            '${player.playerStatus.value.name} buf=${player.isBuffering.value} pos=${mpv('time-pos')}';
        if (state.split(' pos=').first != lastState?.split(' pos=').first) {
          openStates.add('${ms()} ms $state');
        }
        lastState = state;
        if (player.playerStatus.isPlaying &&
            !player.isBuffering.value &&
            (double.tryParse(mpv('time-pos')) ?? 0) > startPos + 0.5) {
          playingMs = ms();
        }
        if (i == 100 && !player.playerStatus.isPlaying) {
          nudged = true;
          await player.play();
        }
        await Future.delayed(const Duration(milliseconds: 100));
      }
      // what the viewer is looking at when nothing plays
      final failedShot = playingMs == null ? await _shot('open-failed') : null;
      final openBitrate = player.streamBitrate;
      final timeline = <Map<String, Object?>>[];
      String? lastPage;
      void sample() {
        final status = Ctl.status();
        final pages = status['pages'] as List? ?? const [];
        final page = pages.isEmpty ? null : pages.first as Map;
        final text = mpv('sub-text').trim();
        final row = <String, Object?>{
          't': ms() ~/ 1000,
          'pos': player.position.value,
          'buffering': player.isBuffering.value,
          'bufferedTo': player.buffered.value,
          'status': player.playerStatus.value.name,
          'sid': mpv('sid'),
          'sub': text.isEmpty
              ? null
              : text.length > 24
              ? text.substring(0, 24)
              : text,
        };
        // what changes rarely, only when it does
        if (page != null) {
          final onDevice = page['onDevice'];
          final keep = <String, Object?>{
            for (final k in const [
              'quality',
              'codec',
              'videoHost',
              'audioHost',
              'subtitles',
              'transcription',
              'translation',
            ])
              k: page[k],
            'onDevice': onDevice is Map
                ? {
                    for (final e in onDevice.entries)
                      if (e.key != 'menu') e.key: e.value,
                  }
                : null,
          };
          final encoded = jsonEncode(keep);
          if (encoded != lastPage) {
            row['page'] = keep;
            lastPage = encoded;
          }
        }
        timeline.add(row);
      }

      Future<void> watch(int seconds) async {
        for (var i = 0; i < seconds; i++) {
          await Future.delayed(const Duration(seconds: 1));
          sample();
        }
      }

      final seeks = <Map<String, Object?>>[];
      Future<void> seek(String kind, int to) async {
        final from = player.position.value;
        final bufferedTo = player.buffered.value;
        final at = ms();
        // as the arrow keys and the progress bar seek (without waiting for
        // a buffer update first)
        await player.seekTo(Duration(seconds: to), isSeek: false);
        int? movedMs;
        int? subMs;
        String? firstSub;
        for (var i = 0; i < 300 && (movedMs == null || subMs == null); i++) {
          await Future.delayed(const Duration(milliseconds: 100));
          final pos = double.tryParse(mpv('time-pos')) ?? -1;
          if (movedMs == null &&
              !player.isBuffering.value &&
              player.playerStatus.isPlaying &&
              pos > to + 0.3) {
            movedMs = ms() - at;
          }
          final text = mpv('sub-text').trim();
          if (subMs == null && text.isNotEmpty && (pos - to).abs() < 30) {
            subMs = ms() - at;
            firstSub = text.length > 24 ? text.substring(0, 24) : text;
          }
          if (i % 10 == 9) sample();
        }
        seeks.add({
          'kind': kind,
          'from': from,
          'to': to,
          'bufferedToBefore': bufferedTo,
          'beyondBuffer': to > bufferedTo,
          'msToMoving': movedMs,
          'msToSubtitle': subMs,
          'firstSub': firstSub,
          'landedAt': player.position.value,
        });
      }

      int between(int a, int b) => a + rng.nextInt(b - a + 1);
      await watch(between(50, 80));
      await seek('forward10', player.position.value + 10);
      await watch(between(45, 70));
      await seek('back10', math.max(0, player.position.value - 10));
      await watch(between(45, 70));
      // past what is buffered, well inside the video
      final duration = player.duration.value;
      final buffered = player.buffered.value;
      final room = duration - 90 - buffered;
      final far = room > 60
          ? buffered + 60 + rng.nextInt(room - 60)
          : math.max(buffered + 30, duration ~/ 2);
      await seek('unbuffered', far);
      await watch(60);
      final events = [
        for (final (_, line) in EventLog.entries(since: start)) line,
      ];
      return {
        'pass':
            playingMs != null && seeks.every((s) => s['msToMoving'] != null),
        'target': target,
        'seed': seed,
        'duration': duration,
        'msToPlaying': playingMs,
        'streamBitrateAtOpen': openBitrate,
        'failedShot': failedShot,
        'openStates': openStates,
        'playPressedByProbe': nudged,
        'seeks': seeks,
        'timeline': timeline,
        'events': events,
      };
    } finally {
      if (choiceBefore == null) {
        await GStorage.setting.delete(SettingBoxKey.subtitleChoice);
      } else {
        await GStorage.setting.put(SettingBoxKey.subtitleChoice, choiceBefore);
      }
      Get.back();
      await Future.delayed(const Duration(seconds: 2));
    }
  }

  /// `--yt-blocked-ui ID`: with YouTube refusing this network, what the
  /// page shows — the message, 在浏览器中打开 and 在 Invidious 中打开 — and
  /// the instance the second would open. Nothing is opened in a browser.
  static Future<Map<String, dynamic>> _ytBlockedUi(String id) async {
    unawaited(Get.toNamed('/ytVideo', parameters: {'id': id}));
    await Future.delayed(const Duration(seconds: 3));
    final page = Get.find<YtVideoController>(tag: id);
    for (var i = 0; i < 60 && page.stage.value == .loading; i++) {
      await Future.delayed(const Duration(seconds: 1));
    }
    await Future.delayed(const Duration(seconds: 1));
    final shot = await _shot('yt-blocked');
    final buttons = {
      for (final label in const ['重试', '在浏览器中打开', '在 Invidious 中打开'])
        label: _seesText(label),
    };
    final started = DateTime.now();
    final instance = await InvidiousInstances.pick();
    final pickMs = DateTime.now().difference(started).inMilliseconds;
    Get.back();
    return {
      'pass':
          page.stage.value != .failed ||
          !page.blocked.value ||
          (buttons.values.every((b) => b) && instance != null),
      'stage': page.stage.value.name,
      'blocked': page.blocked.value,
      'message': page.message.value,
      'buttons': buttons,
      'instance': instance,
      'pickMs': pickMs,
      'shot': shot,
    };
  }

  /// `--outage BILI_URL`: the network goes for 25 s, and the viewer seeks
  /// past the buffer meanwhile (user 2026-10-03: the router lost the
  /// internet, and the video never came back once it was back). The video
  /// stream goes through a proxy that drops everything while "down"; the
  /// player's reachability check asks the proxy. Passes when playback
  /// carries on by itself at the seek's target once the network is back.
  static Future<Map<String, dynamic>> _outage(String target) async {
    final start = DateTime.now();
    final proxy = _CuttingProxy(1 << 50, oneHost: false);
    await proxy.start();
    PlPlayerController.debugWrapAll = proxy.wrap;
    PlPlayerController.debugReachable = () async => !proxy.down;
    try {
      await PiliScheme.routePushFromUrl(target);
      await Future.delayed(const Duration(seconds: 3));
      final page = Get.find<VideoDetailController>(
        tag: Get.parameters['heroTag'] ?? Get.arguments?['heroTag'],
      );
      final player = page.plPlayerController;
      for (var i = 0; i < 40 && !page.videoState.value; i++) {
        await Future.delayed(const Duration(seconds: 1));
      }
      if (!player.playerStatus.isPlaying) await player.play();
      await Future.delayed(const Duration(seconds: 25));
      final before = player.position.value;
      final targetAt = before + 200;
      final timeline = <Map<String, Object?>>[];
      void sample(String phase) => timeline.add({
        'phase': phase,
        't': DateTime.now().difference(start).inSeconds,
        'pos': player.position.value,
        'buffering': player.isBuffering.value,
        'status': player.playerStatus.value.name,
      });
      proxy.down = true;
      final downAt = DateTime.now();
      await Future.delayed(const Duration(seconds: 2));
      await player.seekTo(Duration(seconds: targetAt), isSeek: false);
      for (var i = 0; i < 23; i++) {
        await Future.delayed(const Duration(seconds: 1));
        sample('down');
      }
      proxy.down = false;
      final upAt = DateTime.now();
      int? resumedMs;
      for (var i = 0; i < 45; i++) {
        await Future.delayed(const Duration(seconds: 1));
        sample('up');
        if (resumedMs == null &&
            player.playerStatus.isPlaying &&
            !player.isBuffering.value &&
            player.position.value > targetAt &&
            player.position.value <= targetAt + 15) {
          resumedMs = DateTime.now().difference(upAt).inMilliseconds;
          break;
        }
      }
      final events = [
        for (final (_, line) in EventLog.entries(since: start)) line,
      ];
      Get.back();
      return {
        'pass': resumedMs != null,
        'positionBefore': before,
        'seekTarget': targetAt,
        'downSeconds': upAt.difference(downAt).inSeconds,
        'msToResumedAfterUp': resumedMs,
        'finalPosition': player.position.value,
        'waited': events.any((e) => e.contains('network unreachable')),
        'timeline': timeline,
        'events': events,
      };
    } finally {
      PlPlayerController.debugReachable = null;
      PlPlayerController.debugWrapAll = null;
      await proxy.close();
    }
  }

  static Future<Map<String, dynamic>> _hoverControls(String input) async {
    final videoId = tryParseYouTubeVideoId(input) ?? input;
    unawaited(Get.toNamed('/ytVideo', parameters: {'id': videoId}));
    await Future.delayed(const Duration(seconds: 4));
    final controller = Get.find<YtVideoController>(tag: videoId);
    for (var i = 0; i < 20 && controller.stage.value != .ready; i++) {
      await Future.delayed(const Duration(seconds: 1));
    }
    final player = controller.plPlayerController;

    RenderBox? playerBox() =>
        _boxOf((e) => e.widget.runtimeType.toString() == 'PLVideoPlayer');

    /// Is the header bar actually on the video, or slid off the top? The
    /// widget exists either way — SlideTransition only moves it — so its
    /// position is the only honest answer.
    bool headerShowing() {
      final box = playerBox();
      final header = _boxOf(
        (e) => switch (e.widget) {
          IconButton(tooltip: final t) => t == '更多设置',
          _ => false,
        },
      );
      if (box == null || header == null) return false;
      final top = box.localToGlobal(Offset.zero).dy;
      return header.localToGlobal(header.size.center(Offset.zero)).dy >= top;
    }

    final firstBox = playerBox();
    if (firstBox == null) {
      return {'pass': false, 'reason': 'player not found'};
    }
    final centre = firstBox.localToGlobal(firstBox.size.center(Offset.zero));

    // the state a user is in when they press the fullscreen button: the bar
    // is up, because they just moved the mouse to press it
    player.controls = true;
    await Future.delayed(const Duration(milliseconds: 400));
    final windowed = headerShowing();

    await player.triggerFullScreen(status: true);
    await Future.delayed(const Duration(seconds: 2));
    final fsBox = playerBox();
    final fsCentre = fsBox == null
        ? centre
        : fsBox.localToGlobal(fsBox.size.center(Offset.zero));

    // move the mouse, exactly as the user does — and change nothing else
    await _hover(fsCentre);
    await _hover(fsCentre + const Offset(9, 7));
    final hoverInFS = headerShowing();
    final flagInFS = player.showControls.value;

    // the workaround they found: leave the player and come back
    player.controls = false;
    await Future.delayed(const Duration(milliseconds: 300));
    player.controls = true;
    await Future.delayed(const Duration(milliseconds: 400));
    final afterReEnterFS = headerShowing();

    await player.triggerFullScreen(status: false);
    await Future.delayed(const Duration(seconds: 2));
    final backBox = playerBox();
    await _hover(
      backBox == null
          ? centre
          : backBox.localToGlobal(backBox.size.center(Offset.zero)),
    );
    final hoverAfterLeavingFS = headerShowing();

    Get.back();
    await Future.delayed(const Duration(seconds: 1));
    return {
      'pass': windowed && hoverInFS && hoverAfterLeavingFS,
      'windowed': windowed,
      'hoverInFS': hoverInFS,
      // true while hoverInFS is false is the whole defect: the flag says
      // "shown", the bar is off the top of the screen
      'flagInFS': flagInFS,
      'afterReEnterFS': afterReEnterFS,
      'hoverAfterLeavingFS': hoverAfterLeavingFS,
    };
  }

  /// LibrePili: where does a reply page keep its "show more" token?
  ///
  /// The thread panel reported no next page for a thread whose own label
  /// says it has 962 replies, so either the token is somewhere the comments
  /// parser does not look, or there is genuinely only one page. This reads
  /// the raw response rather than guessing between the two.
  static Future<Map<String, dynamic>> _ytReplies(String input) async {
    final videoId = tryParseYouTubeVideoId(input) ?? input;
    final source = YtDirectSource.create();
    final router = YtSourceRouter(source);

    final related = await router.run(
      (s) => (s as YtDirectSource).related(videoId),
    );
    final commentsToken = related.value?.commentsToken;
    if (commentsToken == null) {
      return {'pass': false, 'reason': 'no comments token'};
    }
    final page = await router.run(
      (s) => (s as YtDirectSource).comments(commentsToken),
    );
    final thread = page.value?.items.firstWhereOrNull((c) => c.hasReplies);
    if (thread == null) {
      return {'pass': false, 'reason': 'no thread with replies'};
    }

    // the raw JSON of the reply continuation, read directly
    final raw = await source.client.nextContinuation(thread.replyToken!);
    final json = raw.json;
    final parsed = parseComments(json);

    final triggers = <String, int>{};
    for (final r in collectObjects(json, 'continuationItemRenderer')) {
      final trigger = (r['trigger'] ?? '(none)').toString();
      triggers[trigger] = (triggers[trigger] ?? 0) + 1;
    }
    final buttonTokens = <String>[];
    for (final b in collectObjects(json, 'buttonRenderer')) {
      final tokens = collectContinuationTokens(b);
      if (tokens.isNotEmpty) {
        buttonTokens.add(readText(b['text']).trim());
      }
    }

    return {
      'pass': true,
      'threadLabel': thread.replyCountText,
      'repliesParsed': parsed.items.length,
      'parsedContinuation': parsed.continuation != null,
      'allTokens': collectContinuationTokens(json).length,
      'continuationItemTriggers': triggers,
      'buttonsWithTokens': buttonTokens,
      'hasCommentThreadRenderer': collectObjects(
        json,
        'commentThreadRenderer',
      ).isNotEmpty,
    };
  }

  /// LibrePili: favouriting a YouTube video, and opening it again from the
  /// folder it lands in.
  ///
  /// The folder renders every item with bilibili's VideoCardH, whose default
  /// tap pushes a bilibili page from a bvid. A YouTube item has no bvid, so
  /// the risk this checks is not "does it save" but "does the card that
  /// saved it still go somewhere real".
  static Future<Map<String, dynamic>> _ytFav(String input) async {
    final videoId = tryParseYouTubeVideoId(input) ?? input;
    unawaited(Get.toNamed('/ytVideo', parameters: {'id': videoId}));
    await Future.delayed(const Duration(seconds: 4));
    final controller = Get.find<YtVideoController>(tag: videoId);
    for (var i = 0; i < 20 && controller.stage.value != .ready; i++) {
      await Future.delayed(const Duration(seconds: 1));
    }

    final key = controller.favKey;
    final wasFav = LocalLibrary.isFav(key);
    await LocalLibrary.setFolders(key, controller.favData, {
      LocalLibrary.defaultFolderId,
    });
    controller.refreshFav();
    final saved = controller.isFav.value && LocalLibrary.isFav(key);

    // a bilibili-shaped item beside it: the folder has to render both, and
    // the layout fault this found is in the card, not in either platform's
    // data — putting one of each in makes that a measurement rather than an
    // argument.
    const biliKey = 'av000000001';
    final biliWasFav = LocalLibrary.isFav(biliKey);
    final biliData = LocalLibrary.buildFavData(
      aid: 1,
      bvid: 'BV1xx411c7mD',
      title: 'LibrePili selftest 的一条 B 站条目',
      durationSec: 125,
      author: 'selftest',
    );
    await LocalLibrary.setFolders(biliKey, biliData, {
      LocalLibrary.defaultFolderId,
    });

    final items = LocalLibrary.folderItems(LocalLibrary.defaultFolderId);
    final item = items.firstWhereOrNull((e) => e.key == key);
    final title = item?.title;
    final youtubeId = item?.youtubeId;

    Get.back();
    await Future.delayed(const Duration(seconds: 1));

    // the folder itself, rendered, and a tap on the card we just added
    unawaited(
      Get.to(
        () => LocalFavFolderPage(
          folder: LocalFavFolder(
            id: LocalLibrary.defaultFolderId,
            title: '默认收藏夹',
            order: 0,
            ctime: 0,
          ),
        ),
      ),
    );
    await Future.delayed(const Duration(seconds: 2));
    final cardShown = title != null && _seesText(title);
    final biliCardShown = _seesText('LibrePili selftest 的一条 B 站条目');
    var openedRoute = '';
    if (cardShown) {
      await _tapText(title);
      await Future.delayed(const Duration(milliseconds: 900));
      openedRoute = Get.currentRoute;
      if (openedRoute.startsWith('/ytVideo')) {
        Get.back();
        await Future.delayed(const Duration(milliseconds: 600));
      }
    }
    Get.back();
    await Future.delayed(const Duration(milliseconds: 600));

    // leave the library as it was found
    if (!wasFav) await LocalLibrary.setFolders(key, controller.favData, {});
    if (!biliWasFav) await LocalLibrary.setFolders(biliKey, biliData, {});

    return {
      'pass':
          saved &&
          youtubeId == videoId &&
          cardShown &&
          biliCardShown &&
          openedRoute.startsWith('/ytVideo'),
      'key': key,
      'saved': saved,
      'title': title,
      'youtubeId': youtubeId,
      'cardShown': cardShown,
      'biliCardShown': biliCardShown,
      'openedRoute': openedRoute,
      'cleanedUp': !wasFav && !LocalLibrary.isFav(key),
    };
  }

  /// LibrePili: the search pages, walked the way a user walks them.
  ///
  /// The box, the history chip it leaves behind, the results page it opens
  /// and the cards on it — all four were rebuilt to bilibili's shape, and
  /// the cards now take their height from a grid rather than their content,
  /// which is exactly the kind of change that overflows a row. Rendering
  /// them is the only way to find that out.
  static Future<Map<String, dynamic>> _ytSearchUi(String query) async {
    final platform = PlatformService.to;
    final before = platform.mode.value;
    await platform.set(PlatformMode.youtube);
    await Future.delayed(const Duration(seconds: 1));

    final pressed =
        await _tapTooltip('搜索') ||
        await _tap(
          (e) => e.widget is Icon && (e.widget as Icon).semanticLabel == '搜索',
        );
    await Future.delayed(const Duration(milliseconds: 700));
    final searchRoute = Get.currentRoute;

    String? resultRoute;
    var cards = 0;
    var historyChip = false;
    if (searchRoute == '/ytSearch') {
      Get.find<YtSearchController>(tag: 'yt').onClickKeyword(query);
      for (var i = 0; i < 15; i++) {
        await Future.delayed(const Duration(seconds: 1));
        cards = _countElements((e) => e.widget is YtVideoTile);
        if (cards > 0) break;
      }
      resultRoute = Get.currentRoute;

      Get.back();
      await Future.delayed(const Duration(milliseconds: 800));
      // the keyword should now be a chip on the page that sent us
      historyChip = _seesText(query);
      Get.back();
      await Future.delayed(const Duration(milliseconds: 600));
    }

    await platform.set(before);
    return {
      'pass':
          pressed &&
          searchRoute == '/ytSearch' &&
          // the route carries its query string: /ytSearchResult?keyword=…
          resultRoute?.startsWith('/ytSearchResult') == true &&
          cards > 0 &&
          historyChip,
      'pressed': pressed,
      'searchRoute': searchRoute,
      'resultRoute': resultRoute,
      'cards': cards,
      'historyChip': historyChip,
    };
  }

  /// LibrePili: does importing PiliPlus's preferences find them and land
  /// them in our box?
  ///
  /// Safe to run: --selftest has its own profile, so the writes go to the
  /// self test's settings box and not the user's. That isolation is also
  /// why the *source* path is searched for rather than computed — the
  /// profile is one directory deeper here than in a normal run, and a fixed
  /// number of parents would be right for one and wrong for the other.
  static Future<Map<String, dynamic>> _importSettings() async {
    final box = SettingsImport.findBox();
    if (box == null) {
      return {
        'pass': false,
        'reason': 'no PiliPlus box on this machine',
        'searchedFrom': appSupportDirPath,
      };
    }
    // the value that started all this: 字号, which PiliPlus had at 1.2 and
    // this app had never written at all
    final before = Pref.defaultTextScale;
    final result = await SettingsImport.run();
    final after = Pref.defaultTextScale;
    return {
      'pass': result.imported > 0,
      'source': box.path,
      'imported': result.imported,
      'skipped': result.skipped,
      'textScaleBefore': before,
      'textScaleAfter': after,
      'textScaleChanged': before != after,
    };
  }

  /// LibrePili: can every settings group actually be opened?
  ///
  /// The settings list is a hardcoded array; the group *types* are an enum
  /// with exhaustive switches over them. Adding a type and wiring the
  /// switches satisfies the analyser completely and still leaves the group
  /// with no way in — which is exactly what happened to the YouTube one.
  /// Nothing but opening each entry can tell.
  static Future<Map<String, dynamic>> _settingsReachable() async {
    unawaited(Get.toNamed('/setting'));
    await Future.delayed(const Duration(seconds: 2));

    final missing = <String>[];
    final unopened = <String>[];
    for (final type in SettingType.values) {
      if (!_seesText(type.title)) {
        missing.add(type.title);
        continue;
      }
      if (!await _tapText(type.title)) {
        unopened.add(type.title);
        continue;
      }
      await Future.delayed(const Duration(milliseconds: 500));
      // the group's own page shows its title; on a wide window it replaces
      // the right-hand pane instead of pushing, so both are accepted
      final opened =
          Get.currentRoute.contains('setting') || _seesText(type.title);
      if (!opened) unopened.add(type.title);
      if (Get.currentRoute != '/setting') {
        Get.back();
        await Future.delayed(const Duration(milliseconds: 400));
      }
    }

    Get.back();
    await Future.delayed(const Duration(milliseconds: 500));
    return {
      'pass': missing.isEmpty && unopened.isEmpty,
      'groups': SettingType.values.length,
      // a type the enum has but the list does not offer: unreachable
      'missingFromList': missing,
      'couldNotOpen': unopened,
    };
  }

  /// LibrePili: every caption track a YouTube video ships, written to disk
  /// as WebVTT, one file per track.
  ///
  /// For the translation benchmark: an author's track in another language
  /// is a human reference translation, and the automatic track is a clean
  /// source to set against our own recognised text.
  /// Loads a translation model in the app process itself and translates a
  /// few fixed lines, recording memory at each step.
  ///
  /// The benchmarks ran the model in a separate llama-server; this is the
  /// same model through the path the app uses (llamadart, patched), which is
  /// the only way to see what the app will actually hold — including whether
  /// weight repacking is really off on a phone: with it on, anonymous memory
  /// after loading grows by about 1.8 GB.
  static Future<Map<String, dynamic>> _translateProbe(String gguf) async {
    Map<String, Object?> memory() {
      if (Platform.isAndroid || Platform.isLinux) {
        final status = File('/proc/self/status').readAsLinesSync();
        int? kb(String key) => int.tryParse(
          status
              .firstWhere((l) => l.startsWith('$key:'), orElse: () => '')
              .replaceAll(RegExp(r'[^0-9]'), ''),
        );
        return {
          'rssMb': (kb('VmRSS') ?? 0) ~/ 1024,
          'anonMb': (kb('RssAnon') ?? 0) ~/ 1024,
          'fileMb': (kb('RssFile') ?? 0) ~/ 1024,
        };
      }
      return {'rssMb': ProcessInfo.currentRss ~/ (1024 * 1024)};
    }

    const lines = [
      'My name is Kate. I am a designer.',
      "But it's not really usable without this extra layer of instruction.",
      '私はこの提案に賛成しません。',
      '実は今日は朝早く起きることに成功して、セントラルパークに行くんです。',
      // as long as a unit of recognised speech usually is on a phone
      // (about 20 s, 11 units in V8's 5 minutes; noisy-speech §18)
      "I want to be upfront about this, because I don't want you to get the "
          'wrong idea of what the experience actually felt like. It looked '
          "packed in real time, but the pace really wasn't that fast, and "
          'between the rounds there was a lot of waiting around while they '
          'fixed the robots and swapped out the batteries.',
    ];
    final before = memory();
    final loadWatch = Stopwatch()..start();
    final engine = await LlamaTranslationEngine.load(gguf);
    final loadMs = loadWatch.elapsedMilliseconds;
    final loaded = memory();
    final outputs = <Map<String, Object?>>[];
    try {
      for (final line in lines) {
        final watch = Stopwatch()..start();
        final reply = await engine.complete(
          translationPrompt(line, target: 'zh'),
        );
        outputs.add({
          'source': line,
          'reply': reply,
          'cleaned': cleanTranslation(reply, source: line),
          'ms': watch.elapsedMilliseconds,
          if (engine.lastStats case final stats?)
            'stats': {
              'promptTokens': stats.promptTokens,
              'replyTokens': stats.replyTokens,
              'firstMs': stats.firstMs,
              'totalMs': stats.totalMs,
            },
        });
      }
    } finally {
      await engine.dispose();
    }
    final translated = memory();
    return {
      'pass': outputs.every((o) => o['cleaned'] != null),
      'model': gguf,
      'useExtraBuffers': LlamaTranslationEngine.repacks,
      'loadMs': loadMs,
      'memoryBefore': before,
      'memoryLoaded': loaded,
      'memoryAfterDispose': translated,
      'outputs': outputs,
    };
  }

  /// The models page's performance test (本地模型 → 性能测试), run the same
  /// way with no UI: the installed models — or those under [asrModels] and
  /// the GGUF [translationFile], for a phone test build with none of its own
  /// — timed alone and together, the advice the page would show, and the
  /// progress it reported. The result is not stored as the page's.
  static Future<Map<String, dynamic>> _benchModels({
    String? asrModels,
    String? translationFile,
  }) async {
    ModelBenchProgress? last;
    final labels = <String>[];
    final bench = ModelBench(
      asrStore: asrModels == null
          ? null
          : AsrModelStore(root: Directory(asrModels)),
      translationFile: translationFile,
      // unattended: a screen that turns off must not end it
      stopInBackground: false,
      onProgress: (p) {
        last = p;
        if (labels.isEmpty || labels.last != p.label) labels.add(p.label);
      },
    );
    _progress = () => {'fraction': last?.fraction, 'label': last?.label};
    final result = await bench.run();
    return {
      // measured something and finished: an install with no models passes
      // as a test of that path, with the advice saying so
      'pass': result.complete,
      'result': result.toJson(),
      'advice': [
        for (final a in benchAdvice(
          result,
          preferred: TranslationModelCatalog.platformDefault.id,
        ))
          {'level': a.level.name, 'text': a.text},
      ],
      'details': [
        for (final (label, value) in benchDetails(result)) '$label：$value',
      ],
      'steps': labels,
    };
  }

  static Future<Map<String, dynamic>> _dumpCaptions(
    String input,
    String dir,
  ) async {
    final videoId = tryParseYouTubeVideoId(input) ?? input;
    final router = YtSourceRouter(YtDirectSource.create());
    final detail = (await router.run((s) => s.detail(videoId))).value;
    if (detail == null) return {'pass': false, 'reason': 'no detail'};
    await Directory(dir).create(recursive: true);
    // the video's own words about itself: what a translator would be told
    // as background when the question is whether knowing the topic helps
    await File(path.join(dir, '$videoId.meta.json')).writeAsString(
      jsonEncode({'title': detail.title, 'description': detail.description}),
    );
    final written = <Map<String, Object?>>[];
    for (final track in detail.captionTracks) {
      final body = (await router.run((s) => s.captionContent(track))).value;
      final name =
          '$videoId.${track.languageCode}${track.isAutomatic ? '.auto' : ''}.vtt';
      if (body != null) {
        await File(path.join(dir, name)).writeAsString(body);
      }
      written.add({
        'file': name,
        'language': track.languageCode,
        'automatic': track.isAutomatic,
        'cues': body == null ? 0 : _parseVtt(body).length,
      });
    }
    return {
      'pass': written.any((w) => (w['cues'] as int) > 0),
      'videoId': videoId,
      'dir': dir,
      'tracks': written,
    };
  }

  /// LibrePili: what bilibili's player API actually returns for a video's
  /// subtitle list, anonymously.
  ///
  /// Written because "the list is empty" was reported as "you need to log
  /// in", which is a mechanism claim the empty list alone does not support:
  /// a risk-controlled request, an unsigned one and a genuinely captionless
  /// video all look identical from the parsed model. This dumps the raw
  /// response so the three can be told apart.
  static Future<Map<String, dynamic>> _biliSubtitles(String input) async {
    final bvid = IdUtils.bvRegex.firstMatch(input)?.group(0) ?? input;
    final intro = await VideoHttp.videoIntro(bvid: bvid);
    final detail = intro.dataOrNull;
    final cid = detail?.cid;
    if (cid == null) {
      return {
        'pass': false,
        'reason': 'no cid',
        'introState': intro.runtimeType.toString(),
        'introError': intro is Error ? intro.errMsg : null,
      };
    }

    // Which request shape actually returns the list. The app's own call
    // came back `code: 0` with `subtitles: []`, which rules out risk control
    // and a bad signature but not a wrong endpoint or a missing parameter —
    // so try the shapes the web player is known to use and report all of
    // them rather than concluding from one.
    final aid = detail?.aid;
    final attempts = <String, Map<String, Object>>{
      'wbi/v2 bvid+cid': {'bvid': bvid, 'cid': cid},
      if (aid != null) 'wbi/v2 aid+cid': {'aid': aid, 'cid': cid},
      'wbi/v2 +web_location': {
        'bvid': bvid,
        'cid': cid,
        'web_location': 1315873,
        'isGaiaAvoided': true,
      },
      if (aid != null)
        'wbi/v2 aid+bvid+cid +web_location': {
          'aid': aid,
          'bvid': bvid,
          'cid': cid,
          'web_location': 1315873,
        },
    };
    final tried = <Map<String, Object?>>[];
    Response<dynamic>? best;
    for (final attempt in attempts.entries) {
      final signed = await WbiSign.makSign(attempt.value);
      final r = await Request().get(Api.playInfo, queryParameters: signed);
      final body = r.data;
      final Object? env = body is Map ? body['data'] : null;
      final Object? sub = env is Map ? env['subtitle'] : null;
      final Object? list = sub is Map ? sub['subtitles'] : null;
      final count = list is List ? list.length : -1;
      tried.add({
        'shape': attempt.key,
        'code': body is Map ? body['code'] : null,
        'trackCount': count,
      });
      if (count > 0 && best == null) best = r;
    }
    // the plain (unsigned) endpoint, which older clients use
    final plain = await Request().get(
      '/x/player/v2',
      queryParameters: {'bvid': bvid, 'cid': cid, 'aid': ?aid},
    );
    {
      final body = plain.data;
      final Object? env = body is Map ? body['data'] : null;
      final Object? sub = env is Map ? env['subtitle'] : null;
      final Object? list = sub is Map ? sub['subtitles'] : null;
      tried.add({
        'shape': 'player/v2 (unsigned)',
        'code': body is Map ? body['code'] : null,
        'trackCount': list is List ? list.length : -1,
      });
      if (list is List && list.isNotEmpty && best == null) best = plain;
    }

    // Hypothesis: the anonymous request is missing `bili_ticket`.
    //
    // The app makes up its own buvid3 and activates it, but never asks for
    // the ticket the web front-end obtains on load. If that is what gates
    // the list, fetching one and retrying should change the count — and if
    // it does not, the ticket is not the reason and the empty list means
    // this video really has no tracks for an anonymous caller.
    String? ticketError;
    int? countWithTicket;
    try {
      final ts = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final sign = Hmac(
        sha256,
        utf8.encode('XgwSnGZ1p'),
      ).convert(utf8.encode('ts$ts')).toString();
      final ticketRes = await Request().post(
        'https://api.bilibili.com/bapis/bilibili.api.ticket.v1.Ticket/GenWebTicket',
        queryParameters: {
          'key_id': 'ec02',
          'hexsign': sign,
          'context[ts]': '$ts',
          'csrf': '',
        },
      );
      final body = ticketRes.data;
      final Object? env = body is Map ? body['data'] : null;
      final ticket = env is Map ? env['ticket'] as String? : null;
      if (ticket == null || ticket.isEmpty) {
        ticketError =
            'no ticket in response: ${body is Map ? body['code'] : body}';
      } else {
        final signed = await WbiSign.makSign({'bvid': bvid, 'cid': cid});
        final retry = await Request().get(
          Api.playInfo,
          queryParameters: signed,
          options: Options(headers: {'Cookie': 'bili_ticket=$ticket'}),
        );
        final rb = retry.data;
        final Object? renv = rb is Map ? rb['data'] : null;
        final Object? rsub = renv is Map ? renv['subtitle'] : null;
        final Object? rlist = rsub is Map ? rsub['subtitles'] : null;
        countWithTicket = rlist is List ? rlist.length : -1;
        tried.add({
          'shape': 'wbi/v2 + bili_ticket',
          'code': rb is Map ? rb['code'] : null,
          'trackCount': countWithTicket,
        });
        if (rlist is List && rlist.isNotEmpty && best == null) best = retry;
      }
    } catch (e) {
      ticketError = '$e';
    }

    // The path the app's video page actually uses when the REST list comes
    // back empty and nobody is logged in: the gRPC DmView interface. The
    // probe never called it, which is the whole reason "anonymous cannot get
    // the list" looked true — the app gets it, just not from this endpoint.
    List<Map<String, Object?>>? grpcTracks;
    String? grpcError;
    if (aid != null) {
      final view = await DmGrpc.dmView(aid, cid);
      switch (view) {
        case Success(:final response):
          grpcTracks = response.hasSubtitle()
              ? [
                  for (final t in response.subtitle.subtitles)
                    {
                      'lan': t.lan,
                      'lan_doc': t.lanDoc,
                      'isAi': t.type == SubtitleType.AI,
                      'hasUrl': t.subtitleUrl.isNotEmpty,
                    },
                ]
              : const [];
        case Error(:final errMsg):
          grpcError = errMsg;
        case Loading():
          grpcError = 'still loading';
      }
    }

    final res = best ?? plain;
    final data = res.data;
    // spelled out rather than chained: `a ? b?['c'] : d` parses the `?[` as
    // the start of another conditional and fails to compile
    final Object? envelope = data is Map ? data['data'] : null;
    final Object? subtitle = envelope is Map ? envelope['subtitle'] : null;
    final Object? tracks = subtitle is Map ? subtitle['subtitles'] : null;

    return {
      'pass':
          (tracks is List && tracks.isNotEmpty) ||
          (grpcTracks?.isNotEmpty ?? false),
      'bvid': bvid,
      'cid': cid,
      'loggedIn': Accounts.main.isLogin,
      // the envelope says which of the three cases this is
      'code': data is Map ? data['code'] : null,
      'message': data is Map ? data['message'] : null,
      'bodyIsHtml': data is String && data.trimLeft().startsWith('<'),
      'attempts': tried,
      'ticketError': ticketError,
      'trackCountWithTicket': countWithTicket,
      'grpcDmViewTracks': grpcTracks,
      'grpcDmViewCount': grpcTracks?.length,
      'grpcError': grpcError,
      'subtitleKeys': subtitle is Map ? subtitle.keys.toList() : null,
      'trackCount': tracks is List ? tracks.length : null,
      'tracks': tracks is List
          ? [
              for (final t in tracks.cast<Map>())
                {
                  'lan': t['lan'],
                  'lan_doc': t['lan_doc'],
                  'type': t['type'],
                  'hasUrl': (t['subtitle_url'] as String?)?.isNotEmpty == true,
                },
            ]
          : null,
    };
  }

  /// LibrePili: how long a real transcription takes to put its first
  /// subtitle on screen, and whether it still reaches the end of the audio.
  ///
  /// Runs the service the app runs, not a copy of it: the thing being
  /// measured is the overlap between extraction and recognition, and a probe
  /// that re-implemented that overlap would only prove its own copy works.
  ///
  /// Two numbers matter and they pull against each other. The first cue used
  /// to wait for the whole audio to be pulled — minutes on a throttled CDN.
  /// Reading a file while it is still being written fixes that, and the way
  /// it goes wrong is silent: the reader stops at the first empty read and
  /// the rest of the video is never transcribed, with no error anywhere. So
  /// the tail is checked as well as the latency.
  static Future<Map<String, dynamic>> _asrLatency(String input) async {
    final videoId = tryParseYouTubeVideoId(input) ?? input;
    final router = YtSourceRouter(YtDirectSource.create());
    final detail = (await router.run((s) => s.detail(videoId))).value;
    final streams = await router.run((s) => s.streams(videoId));
    final audioUrl = streams.value?.audioUrl;
    if (audioUrl == null || audioUrl.isEmpty) {
      return {'pass': false, 'reason': 'no audio stream'};
    }
    final durationSeconds = (detail?.duration.inSeconds ?? 0).toDouble();

    final service = AsrService.to;
    if (!service.modelsReady) {
      return {'pass': false, 'reason': 'models missing'};
    }

    final started = DateTime.now();
    int? firstCueMs;
    final session = await service.start(
      key: 'probe:$videoId',
      source: audioUrl,
    );
    final sub = session.cues.listen((_) {
      firstCueMs ??= DateTime.now().difference(started).inMilliseconds;
    });

    // the run is over when the service says so; cap it so a stall reports a
    // stall rather than hanging the probe
    final deadline = started.add(const Duration(minutes: 30));
    while (session.state.value.isBusy && DateTime.now().isBefore(deadline)) {
      await Future.delayed(const Duration(milliseconds: 200));
    }
    final doneMs = DateTime.now().difference(started).inMilliseconds;
    await sub.cancel();

    final cues = session.cues.toList();
    final lastCueEnd = cues.isEmpty ? 0.0 : cues.last.to;
    await service.stop();

    // the failure this exists to catch: transcription that ends early.
    // Anything more than a closing stretch of silence unaccounted for means
    // the reader stopped while the decoder was still writing.
    final tailGap = durationSeconds - lastCueEnd;
    return {
      'pass':
          cues.isNotEmpty &&
          firstCueMs != null &&
          (durationSeconds == 0 || tailGap < durationSeconds * 0.1),
      'videoId': videoId,
      'durationSeconds': durationSeconds,
      'msToFirstCue': firstCueMs,
      'msToDone': doneMs,
      // what the old design would have cost: nothing could appear before the
      // whole stream had been pulled
      'stage': session.state.value.stage.name,
      'cueCount': cues.length,
      'lastCueEndSeconds': lastCueEnd,
      'tailGapSeconds': tailGap,
      'cueStats': _cueStats(cues, durationSeconds),
    };
  }

  /// LibrePili: transcription and translation together, the way the player
  /// page runs them, up to the subtitles it would publish.
  ///
  /// The page itself is not opened: this drives the same service and the
  /// same [TranslationTrack] the page does, with a simulated playhead that
  /// starts when the translation is first ready (the page holds playback
  /// until then) and moves in real time for [watchSeconds]. What it checks is
  /// what a viewer would see: how long until the first translated line, and
  /// whether any line they reach during playback is still waiting.
  ///
  /// [gguf] imports the model if it is not installed yet (checked against
  /// the pinned hash like any import).
  static Future<Map<String, dynamic>> _translateLatency(
    String input,
    String? gguf,
    int watchSeconds,
  ) async {
    final translations = TranslationService.to;
    if (!translations.modelReady && gguf != null) {
      await translations.store.importFile(
        File(gguf),
        models: TranslationModelCatalog.all,
      );
    }
    if (!translations.modelReady) {
      return {'pass': false, 'reason': 'translation model missing'};
    }
    final asr = AsrService.to;
    if (!asr.modelsReady)
      return {'pass': false, 'reason': 'asr models missing'};
    final videoId = tryParseYouTubeVideoId(input) ?? input;
    final router = YtSourceRouter(YtDirectSource.create());
    final streams = await router.run((s) => s.streams(videoId));
    final audioUrl = streams.value?.audioUrl;
    if (audioUrl == null || audioUrl.isEmpty) {
      return {'pass': false, 'reason': 'no audio stream'};
    }

    final started = DateTime.now();
    int ms() => DateTime.now().difference(started).inMilliseconds;
    DateTime? playFrom;
    double position() => playFrom == null
        ? 0
        : DateTime.now().difference(playFrom!).inMilliseconds / 1000;
    int? readyMs;
    int? firstPublishMs;
    String? failure;
    String? lastVtt;
    final publishes = <Map<String, Object?>>[];
    // what the viewer reaches while watching: a waiting line at the playhead
    // is the failure this exists to catch
    var waitingSeen = 0;
    var samples = 0;

    final track = TranslationTrack(
      position: position,
      onPublish: (vtt, {required first}) {
        firstPublishMs ??= ms();
        lastVtt = vtt;
        publishes.add({
          'ms': ms(),
          'position': position(),
          'waiting': translationPendingMark.allMatches(vtt).length,
        });
      },
      onReady: () {
        readyMs ??= ms();
        playFrom ??= DateTime.now();
      },
      onFailed: (message) => failure = message,
    );
    final session = await asr.start(key: 'probe:$videoId', source: audioUrl);
    Worker? languageWorker;
    languageWorker = ever(session.state, (state) {
      if (state.language != null && track.session.value == null) {
        if (translations.needed(state.language)) track.start(session);
        languageWorker?.dispose();
      }
    });

    // until ready, capped the way the page caps its gate
    while (readyMs == null && failure == null && ms() < 30000) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    playFrom ??= DateTime.now();
    final end = DateTime.now().add(Duration(seconds: watchSeconds));
    while (DateTime.now().isBefore(end) && failure == null) {
      await Future.delayed(const Duration(seconds: 1));
      final vtt = lastVtt;
      if (vtt == null) continue;
      final now = position();
      samples++;
      if (_vttLineAt(vtt, now)?.contains(translationPendingMark) ?? false) {
        waitingSeen++;
      }
    }
    final current = track.session.value;
    final result = {
      'pass':
          failure == null &&
          readyMs != null &&
          firstPublishMs != null &&
          waitingSeen == 0,
      'videoId': videoId,
      'language': session.state.value.language,
      'msToReady': readyMs,
      'msToFirstPublish': firstPublishMs,
      'failure': failure,
      'watchedSeconds': position(),
      'secondsShowingWaitingLine': waitingSeen,
      'sampledSeconds': samples,
      'publishCount': publishes.length,
      'publishes': publishes,
      'units': current?.units.length,
      'translatedUnits': current?.results.values
          .where((r) => r.text != null)
          .length,
      'failedUnits': current?.results.values
          .where((r) => r.text == null)
          .length,
      'sample': current == null
          ? null
          : [
              for (final cue in current.cues().take(12))
                {'from': cue.from, 'to': cue.to, 'content': cue.content},
            ],
    };
    await track.stop();
    await asr.stop();
    return result;
  }

  /// LibrePili: the whole transcript and the whole translation of a local
  /// media [file], through the same service and [TranslationTrack] the page
  /// uses, written to [out] (JSON): the transcript as shown, the translated
  /// track as last handed to the player, and each translation unit with its
  /// source text and result.
  ///
  /// [_translateLatency] watches the first minute and a half as a viewer;
  /// this asks for everything (as a save does) so a whole stretch can be
  /// compared with a reference — burned-in subtitles, for one.
  ///
  /// A `.srt`/`.vtt` [file] is translated as a video's own captions, in the
  /// language [from] (`--translate-from`): the same model with nothing to
  /// recognise, which tells translation errors from recognition ones.
  static Future<Map<String, dynamic>> _translateFile(
    String file,
    String? out, {
    String? from,
  }) async {
    final translations = TranslationService.to;
    if (!translations.modelReady || !AsrService.to.modelsReady) {
      return {'pass': false, 'reason': 'models missing'};
    }
    final clock = Stopwatch()..start();
    String? failure;
    String? lastVtt;
    // the playhead stays at the start: every line past the lead comes from
    // the full coverage asked for below
    final track = TranslationTrack(
      position: () => 0,
      onPublish: (vtt, {required first}) => lastVtt = vtt,
      onReady: () {},
      onFailed: (message) => failure = message,
    );
    // a caption file (.srt/.vtt) takes the captions path instead: the same
    // model given a transcript nobody had to recognise
    if (RegExp(r'\.(srt|vtt)$', caseSensitive: false).hasMatch(file)) {
      final cues = parseCaptionCues(await File(file).readAsString());
      await track.startCaptions(cues, from: from);
      final session = track.session.value;
      if (session == null) return {'pass': false, 'reason': 'no session'};
      // everything, not only the lead ahead of a playhead that never moves
      session.requestFullCoverage();
      final deadline = DateTime.now().add(const Duration(minutes: 60));
      while (!session.translatedAll &&
          failure == null &&
          DateTime.now().isBefore(deadline)) {
        await Future.delayed(const Duration(milliseconds: 500));
      }
      await Future.delayed(const Duration(seconds: 2));
      final report = <String, dynamic>{
        'pass': failure == null && session.translatedAll,
        'file': file,
        'captions': cues.length,
        'model': translations.model.id,
        'ms': clock.elapsedMilliseconds,
        'failure': failure,
        // answers not in the language asked for: asked again, and failed
        'languageRetries': session.languageRetries,
        'languageFailures': session.languageFailures,
        'units': [
          for (final u in session.units)
            {
              'from': u.from,
              'to': u.to,
              'text': u.text,
              'result': session.results[u.key]?.text,
            },
        ],
        'translated': [
          for (final c in session.cues(markPending: false))
            {'from': c.from, 'to': c.to, 'content': c.content},
        ],
      };
      await track.stop();
      if (out != null) {
        await File(out).writeAsString(
          const JsonEncoder.withIndent('  ').convert(report),
        );
      }
      return {
        for (final e in report.entries)
          if (e.value is! List) e.key: e.value,
        'units': (report['units'] as List).length,
      };
    }
    final asr = await AsrService.to.start(
      key: 'selftest-translate-file',
      source: file,
      cache: SubtitleCacheKey.local(file),
    );
    final deadline = DateTime.now().add(const Duration(minutes: 60));
    while (asr.state.value.language == null &&
        asr.state.value.isBusy &&
        DateTime.now().isBefore(deadline)) {
      await Future.delayed(const Duration(milliseconds: 200));
    }
    await track.start(asr);
    final session = track.session.value;
    if (session == null) {
      await AsrService.to.stop(only: asr);
      return {'pass': false, 'reason': 'no translation session'};
    }
    session.requestFullCoverage();
    while (!session.translatedAll &&
        failure == null &&
        DateTime.now().isBefore(deadline)) {
      await Future.delayed(const Duration(milliseconds: 500));
    }
    session.endFullCoverage();
    // the final publish comes with the last result; give it its turn
    await Future.delayed(const Duration(seconds: 2));
    final report = <String, dynamic>{
      'pass': failure == null && session.translatedAll,
      'file': file,
      'language': asr.state.value.language,
      'model': translations.model.id,
      // what the subtitle cache gave (design 2026-09-26, 9B): the seconds
      // of transcript and the translations kept from before, and the
      // recogniser runs and model loads it took after
      'cachedSeconds': asr.cachedSeconds,
      'recogniserRuns': asr.runCount,
      'modelLoads': session.modelLoads,
      'unitsModel': session.units
          .where(
            (u) =>
                TranslationService.routeFor(u.language, translations.target) ==
                UnitRoute.model,
          )
          .length,
      'ms': clock.elapsedMilliseconds,
      'failure': failure,
      'languageRetries': session.languageRetries,
      'languageFailures': session.languageFailures,
      'transcript': [
        for (final c in asr.cues.toList().displayed)
          {'from': c.from, 'to': c.to, 'content': c.content},
      ],
      'segments': [
        for (final s in asr.segments)
          {'start': s.start, 'duration': s.duration},
      ],
      'units': [
        for (final u in session.units)
          {
            'from': u.from,
            'to': u.to,
            'text': u.text,
            'result': session.results[u.key]?.text,
          },
      ],
      'translated': [
        for (final c in session.cues(markPending: false))
          {'from': c.from, 'to': c.to, 'content': c.content},
      ],
      'vtt': lastVtt,
    };
    await track.stop();
    await AsrService.to.stop(only: asr);
    // what the cache got, on disk before the process ends
    await AsrService.to.cache.flush();
    if (out != null) {
      await File(out).writeAsString(
        const JsonEncoder.withIndent('  ').convert(report),
      );
    }
    return {
      for (final e in report.entries)
        if (e.value is! List && e.key != 'vtt') e.key: e.value,
      'units': (report['units'] as List).length,
    };
  }

  /// LibrePili: translation through the YouTube player page itself — the
  /// menu's path, picking 中文（端侧） ([YtVideoController.showTranslation])
  /// — and what the player ends up showing.
  ///
  /// [_translateLatency] drives the service and track without a page; this
  /// checks the wiring it skips: the page starting transcription for a
  /// translation, starting the translation once the language is known, and
  /// handing the player the translated track in place of the transcript.
  static Future<Map<String, dynamic>> _translatePage(
    String input,
    int holdSeconds, {
    required bool auto,
    String? into,
  }) async {
    // the language picked from the menu: the app's, or one under 其他语言
    final language = into ?? AsrService.appLanguage;
    if (!TranslationService.to.modelReady || !AsrService.to.modelsReady) {
      return {'pass': false, 'reason': 'models missing'};
    }
    await _setSwitch(auto ? language : SubtitleChoice.off);
    final videoId = tryParseYouTubeVideoId(input) ?? input;
    final started = DateTime.now();
    unawaited(Get.toNamed('/ytVideo', parameters: {'id': videoId}));
    await Future.delayed(const Duration(seconds: 2));
    final controller = Get.find<YtVideoController>(tag: videoId);
    final watch = _GateWatch(
      controller.asrPending,
      controller.asrGateSkippable,
      started,
      shot: 'yt_gate_$videoId',
      pageOpenedAt: () => controller.gateOpenedAt,
      pageSkippableAt: () => controller.gateSkippableAt,
    );
    int? gateOpenedMs;
    int? gateClosedMs;
    final gate = ever(controller.asrPending, (pending) {
      final ms = DateTime.now().difference(started).inMilliseconds;
      if (pending) {
        gateOpenedMs ??= ms;
      } else if (gateOpenedMs != null) {
        gateClosedMs ??= ms;
      }
    });
    // it may have started waiting before the listener was attached
    if (controller.asrPending.value) {
      gateOpenedMs ??= DateTime.now().difference(started).inMilliseconds;
    }
    for (var i = 0; i < 20 && controller.stage.value != .ready; i++) {
      await Future.delayed(const Duration(seconds: 1));
    }
    final ownCaptions = [
      for (final c in controller.captions)
        '${c.languageCode}${c.isAutomatic ? '(auto)' : ''}',
    ];
    // the menu's path: picking the language (its name, the default source)
    if (!auto) {
      await controller.chooseLanguage(language, controller.planFor(language));
    }
    int? firstTranslatedMs;
    final shown = <String>[];
    for (var i = 0; i < holdSeconds; i++) {
      await Future.delayed(const Duration(seconds: 1));
      final track = controller
          .plPlayerController
          .videoPlayerController
          ?.state
          .track
          .subtitle;
      final title = track?.title;
      if (title == onDeviceLabel(language)) {
        firstTranslatedMs ??= DateTime.now().difference(started).inMilliseconds;
      }
      if (shown.isEmpty || shown.last != '$title') shown.add('$title');
    }
    gate.dispose();
    watch.dispose();
    final session = controller.translation.session.value;
    final translated = session?.results.values
        .map((r) => r.text)
        .whereType<String>()
        .toList();
    // into Chinese, some of it must read as Chinese; into another language
    // there is no such cheap check, and a translation at all has to do
    final inLanguage = language == 'zh'
        ? translated?.any((t) => RegExp(r'[一-鿿]').hasMatch(t)) ?? false
        : translated?.isNotEmpty ?? false;
    final result = {
      'pass':
          firstTranslatedMs != null &&
          inLanguage &&
          controller.captionIndex.value == -2,
      'into': language,
      'sampleTranslations': translated?.take(3).toList(),
      'videoId': videoId,
      'mode': auto ? 'auto' : 'menu',
      'videoOwnCaptions': ownCaptions,
      // the video's own captions when it has foreign ones, else a transcript
      'translated': controller.asrSession.value == null
          ? 'captions'
          : 'transcript',
      'gateOpenedMs': gateOpenedMs,
      'gateClosedMs': gateClosedMs,
      'gate': watch.toJson(),
      'menu': [for (final r in OnDeviceMenu.rowsFor(controller)) r.toJson()],
      'asrLanguage': controller.asrSession.value?.state.value.language,
      'translationStage': session?.state.value.stage.name,
      'msToTranslatedTrack': firstTranslatedMs,
      'subtitleTracksShown': shown,
      'captionIndex': controller.captionIndex.value,
      'translatedUnits': translated?.length,
      'sample': translated?.take(4).toList(),
    };
    await controller.stopAsr();
    Get.back();
    return result;
  }

  /// `--yt-steps VIDEO --steps off,asr,zh [--step-hold N]`: the subtitle
  /// menu picked in order, as a viewer clicks it, N seconds apart — and after
  /// each pick, what is on screen and what the menu says (user 2026-09-30:
  /// 关闭 → 原文 → 中文 left English on screen and 中文 doing nothing).
  static Future<Map<String, dynamic>> _ytSteps(
    String input,
    List<String> steps,
    int holdSeconds,
  ) async {
    await _setSwitch(SubtitleChoice.off);
    final videoId = tryParseYouTubeVideoId(input) ?? input;
    unawaited(Get.toNamed('/ytVideo', parameters: {'id': videoId}));
    await Future.delayed(const Duration(seconds: 2));
    final controller = Get.find<YtVideoController>(tag: videoId);
    for (var i = 0; i < 20 && controller.stage.value != .ready; i++) {
      await Future.delayed(const Duration(seconds: 1));
    }
    await controller.plPlayerController.play();
    Map<String, Object?> snapshot() {
      final session = controller.translation.session.value;
      return {
        'subtitleOnScreen': controller
            .plPlayerController
            .videoPlayerController
            ?.state
            .track
            .subtitle
            .title,
        'captionIndex': controller.captionIndex.value,
        'translationActive': controller.translation.isActive,
        'translationStage': session?.state.value.stage.name,
        'translatedUnits': session?.results.values
            .where((r) => r.text != null)
            .length,
        'asrStage': controller.asrSession.value?.state.value.stage.name,
        'position': controller.plPlayerController.position.value,
        'menu': [
          for (final r in OnDeviceMenu.rowsFor(controller))
            {
              'label': r.label,
              'checked': r.checked,
              'status': r.status?.text,
            },
        ],
      };
    }

    final out = <Map<String, Object?>>[
      {'step': 'opened', ...snapshot()},
    ];
    for (final step in steps) {
      // `asr@device` / `zh@platform`: the row's source icon, as tapped
      final parts = step.split('@');
      final code = parts.first;
      final via = parts.length > 1
          ? SubtitleSourcePreference.values
                .where((v) => v.name == parts[1])
                .firstOrNull
          : null;
      if (code == 'off') {
        await controller.chooseOff();
      } else {
        await controller.chooseLanguage(
          code,
          controller.planFor(code, via: via),
        );
      }
      await Future.delayed(Duration(seconds: holdSeconds));
      out.add({'step': step, ...snapshot()});
    }
    await controller.stopAsr();
    Get.back();
    final last = out.last;
    return {
      'pass':
          !steps.last.startsWith('zh') ||
          last['subtitleOnScreen'] == onDeviceLabel('zh'),
      'videoId': videoId,
      'steps': out,
    };
  }

  /// `--ctl-probe FILE [--hold N] [--hold-off M]`: the command-line reader
  /// (CtlServer) against a page that is transcribing. The setting is turned
  /// on in this profile's own storage, FILE opens in the page's local mode
  /// and its transcript is asked for from the menu's path; the run then
  /// holds N seconds with the reader serving, so `librepili_ctl.py
  /// --profile NAME status` can be run against it from outside, and M more
  /// with the setting turned off again (no ctl.json).
  ///
  /// It also asks itself, so the run passes or fails on its own: a request
  /// without the token is refused, and `/status` shows the file's page with
  /// its transcription moving.
  static Future<Map<String, dynamic>> _ctlProbe(
    String file, {
    required int hold,
    required int holdOff,
  }) async {
    if (!AsrService.to.modelsReady) {
      return {'pass': false, 'reason': 'models missing'};
    }
    await GStorage.setting.putAll({
      SettingBoxKey.ctlServer: true,
      // nothing starts by itself: the transcript is asked for below
      SettingBoxKey.subtitleChoice: SubtitleChoice.off,
    });
    await Ctl.apply(true);
    final served = Ctl.servedFile;
    if (served == null) return {'pass': false, 'reason': 'not serving'};
    final port = served['port'] as int;
    final token = served['token'] as String;
    final ctlFile = File(path.join(appSupportDirPath, 'ctl.json'));

    Future<(int, Object?)> ask(String route, {bool withToken = true}) async {
      final client = HttpClient();
      try {
        final request = await client.getUrl(
          Uri.parse('http://127.0.0.1:$port$route'),
        );
        if (withToken) {
          request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
        }
        final response = await request.close();
        final body = await response.transform(utf8.decoder).join();
        return (response.statusCode, jsonDecode(body));
      } finally {
        client.close(force: true);
      }
    }

    const tag = 'selftest_ctl_local';
    unawaited(LocalPlayer.open(file, heroTag: tag));
    VideoDetailController? page;
    for (var i = 0; i < 20 && page == null; i++) {
      await Future.delayed(const Duration(milliseconds: 500));
      try {
        page = Get.find<VideoDetailController>(tag: tag);
      } catch (_) {}
    }
    if (page == null) return {'pass': false, 'reason': 'no page'};
    for (var i = 0; i < 20 && !page.videoState.value; i++) {
      await Future.delayed(const Duration(seconds: 1));
    }
    // the menu's path to 原文（端侧）
    await page.showTranscript();
    EventLog.add('selftest', 'ctl probe: serving on $port for $hold s');

    final (refused, _) = await ask('/status', withToken: false);
    final (healthCode, _) = await ask('/health', withToken: false);
    // the transcription stage as /status reports it, each change once
    final stages = <String>[];
    Map? lastPage;
    final labels = <String>{};
    for (var i = 0; i < hold; i++) {
      final (code, status) = await ask('/status');
      if (code == 200 && status is Map) {
        final top = (status['pages'] as List).firstOrNull as Map?;
        if (top != null) {
          lastPage = top;
          final stage =
              (top['transcription'] as Map?)?['stage'] as String? ?? 'none';
          if (stages.isEmpty || stages.last != stage) stages.add(stage);
          for (final row in (top['onDevice'] as Map)['menu'] as List) {
            labels.add((row as Map)['text'] as String);
          }
        }
      }
      await Future.delayed(const Duration(seconds: 1));
    }
    final (logCode, log) = await ask('/log');
    final (settingsCode, settings) = await ask('/settings');

    // off again: the server closes and its file goes
    await GStorage.setting.put(SettingBoxKey.ctlServer, false);
    await Ctl.apply(false);
    final fileGone = !ctlFile.existsSync();
    var refusedAfterOff = false;
    try {
      await ask('/health', withToken: false);
    } on SocketException {
      refusedAfterOff = true;
    }
    EventLog.add('selftest', 'ctl probe: reader off, holding $holdOff s');
    await Future.delayed(Duration(seconds: holdOff));

    final result = {
      'pass':
          refused == HttpStatus.unauthorized &&
          healthCode == 200 &&
          lastPage?['platform'] == 'local' &&
          stages.length >= 2 &&
          logCode == 200 &&
          (((log as Map?)?['count'] as int?) ?? 0) > 0 &&
          settingsCode == 200 &&
          !(jsonEncode(settings).contains('cookie')) &&
          fileGone &&
          refusedAfterOff,
      'port': port,
      'statusWithoutToken': refused,
      'health': healthCode,
      'stagesSeen': stages,
      'menuLabelsSeen': labels.toList(),
      'lastTranscription': lastPage?['transcription'],
      'title': lastPage?['title'],
      'logLines': (log as Map?)?['count'],
      'settingsKeys': (settings as Map?)?.length,
      'fileGoneWhenOff': fileGone,
      'refusedWhenOff': refusedAfterOff,
    };
    await page.stopAsr();
    Get.back();
    return result;
  }

  /// [_translatePage] on the bilibili page, which keeps a track list: the
  /// translation should arrive as its own 翻译 track after the transcript's,
  /// and be the one selected.
  ///
  /// With [auto] nothing is requested: automatic transcription and
  /// translation are switched on (in the self-test profile's own settings)
  /// and the page is left to start them itself, which is also the only way
  /// to see its loading gate hold for the translation.
  static Future<Map<String, dynamic>> _translatePageBili(
    String url,
    int holdSeconds, {
    required bool auto,
    String? into,
  }) async {
    final language = into ?? AsrService.appLanguage;
    if (!TranslationService.to.modelReady || !AsrService.to.modelsReady) {
      return {'pass': false, 'reason': 'models missing'};
    }
    await _setSwitch(auto ? language : SubtitleChoice.off);
    final opened = DateTime.now();
    int ms() => DateTime.now().difference(opened).inMilliseconds;
    // a local file: the page's local mode, where the video's own subtitles
    // are the files beside it (`<name>.<lang>.srt`)
    const localTag = 'selftest_translate_local';
    final local = File(url).existsSync();
    if (local) {
      unawaited(LocalPlayer.open(url, heroTag: localTag));
    } else {
      await PiliScheme.routePushFromUrl(url);
    }
    VideoDetailController? controller;
    for (var i = 0; i < 20 && controller == null; i++) {
      await Future.delayed(const Duration(milliseconds: 500));
      try {
        controller = Get.find<VideoDetailController>(
          tag: local
              ? localTag
              : Get.parameters['heroTag'] ?? Get.arguments?['heroTag'],
        );
      } catch (_) {
        if (local) continue;
        try {
          controller = Get.find<VideoDetailController>();
        } catch (_) {}
      }
    }
    if (controller == null) {
      return {'pass': false, 'reason': 'the page never opened'};
    }
    final page = controller;
    final watch = _GateWatch(
      page.asrPending,
      page.asrGateSkippable,
      opened,
      shot: 'bili_gate',
      pageOpenedAt: () => page.gateOpenedAt,
      pageSkippableAt: () => page.gateSkippableAt,
    );
    // how long the page holds itself in loading for the subtitles
    int? gateOpenedMs;
    int? gateClosedMs;
    final gate = ever(page.asrPending, (pending) {
      if (pending) {
        gateOpenedMs ??= ms();
      } else if (gateOpenedMs != null) {
        gateClosedMs ??= ms();
      }
    });
    if (page.asrPending.value) gateOpenedMs ??= ms();
    for (var i = 0; i < 20 && !page.videoState.value; i++) {
      await Future.delayed(const Duration(seconds: 1));
    }
    final ownSubtitles = [for (final s in page.subtitles) s.lanDoc];
    // `--comments-first`: the comments are being translated (the same
    // model) when the subtitles are asked for, as a viewer may well do
    Future<Map<String, Object?>>? comments;
    if (debugCommentsFirst) {
      comments = _commentsProbe(page);
      await Future.delayed(const Duration(seconds: 2));
    }
    // the menu's path: picking the language (its name, the default source)
    // shows it, making it first
    if (!auto) await page.chooseLanguage(language, page.planFor(language));

    int? translatedTrackMs;
    int? selectedMs;
    // every 5 s, how far ahead of the viewer the transcript and its
    // translation are: whether the two keep up with playback
    final timeline = <Map<String, Object?>>[];
    for (var i = 0; i < holdSeconds; i++) {
      await Future.delayed(const Duration(seconds: 1));
      if (i % 5 == 4) {
        final asr = page.asrSession.value;
        final tr = page.translation.session.value;
        final at = page.plPlayerController.position.value.toDouble();
        timeline.add({
          'ms': ms(),
          'playhead': at,
          'buffering': page.plPlayerController.isBuffering.value,
          'asrStage': asr?.state.value.stage.name,
          'asrTo': asr?.transcript.coveredEnd(at),
          'asrSpeed': asr?.pace.speed,
          'translationStage': tr?.state.value.stage.name,
          'translatedTo': tr?.settledFrom(at),
          'translatedUnits': tr?.results.values.where((r) => !r.passed).length,
        });
      }
      final index = page.subtitles.indexWhere(
        (s) =>
            s.source == SubtitleSource.device &&
            s.lan == 'asr-translated' &&
            s.lanDoc == onDeviceLabel(language),
      );
      if (index >= 0) {
        translatedTrackMs ??= ms();
        if (page.vttSubtitlesIndex.value == index + 1) selectedMs ??= ms();
      }
    }
    gate.dispose();
    watch.dispose();
    final session = page.translation.session.value;
    // by the model, and shown as they are — already in the language asked
    // for (design 2026-09-26, 2A)
    final translated = session?.results.values
        .where((r) => !r.passed)
        .map((r) => r.text)
        .whereType<String>()
        .toList();
    final passed = session?.results.values
        .where((r) => r.passed)
        .map((r) => r.source)
        .toList();
    final result = {
      'pass':
          translatedTrackMs != null &&
          selectedMs != null &&
          ((translated?.isNotEmpty ?? false) || (passed?.isNotEmpty ?? false)),
      if (comments != null)
        'comments': await comments.timeout(
          const Duration(seconds: 60),
          onTimeout: () => {'error': 'comments still translating after 60 s'},
        ),
      'subtitleLabel': page.menuStatus(language)?.text,
      'translationStarting':
          page.translation.isActive && page.translation.session.value == null,
      'mode': auto ? 'auto' : 'menu',
      'timeline': timeline,
      'local': local,
      'videoOwnSubtitles': ownSubtitles,
      // the video's own subtitles when foreign ones exist, else a transcript
      'translated': page.asrSession.value == null ? 'captions' : 'transcript',
      'asrLanguage': page.asrSession.value?.state.value.language,
      'asrStage': page.asrSession.value?.state.value.stage.name,
      'translationStage': session?.state.value.stage.name,
      'gateOpenedMs': gateOpenedMs,
      'gateClosedMs': gateClosedMs,
      'gate': watch.toJson(),
      'menu': [for (final r in OnDeviceMenu.rowsFor(page)) r.toJson()],
      'msToTranslatedTrack': translatedTrackMs,
      'msToSelected': selectedMs,
      'tracks': [for (final s in page.subtitles) s.lanDoc],
      'selected': page.vttSubtitlesIndex.value,
      // the start of what the player was handed for it, as shown
      'shownVtt': switch (page.vttSubtitles[page.vttSubtitlesIndex.value - 1]) {
        (isData: true, :final id) =>
          id.length > 600 ? id.substring(0, 600) : id,
        _ => null,
      },
      'translatedUnits': translated?.length,
      'passedUnits': passed?.length,
      // whether the translation model was loaded at all: speech already in
      // the language asked for should never load it
      'modelLoaded': (session?.modelLoads ?? 0) > 0,
      'sample': translated?.take(4).toList(),
      'passedSample': passed?.take(4).toList(),
    };
    await page.stopAsr();
    Get.back();
    return result;
  }

  /// `--keepgoing-probe <file|BV…>`: automatic transcription (the
  /// "foreign videos" mode, which used to give up) on speech in the app's
  /// own language does not stop (design 2026-09-26, 3): the session never
  /// goes idle, and its transcript keeps growing after the language is
  /// known — where it used to end the run there and forget the language.
  /// Watched until the session is done, or for [seconds].
  static Future<Map<String, dynamic>> _keepGoingProbe(
    String video, {
    int seconds = 90,
  }) async {
    if (!AsrService.to.modelsReady) {
      return {'pass': false, 'reason': 'models missing'};
    }
    await GStorage.setting.putAll({
      // the speech as it is, remembered: what used to be automatic
      // transcription alone (design 2026-09-26, 1B)
      SettingBoxKey.subtitleChoice: SubtitleChoice.original,
      // a fresh profile does not play by itself, and a page that does not
      // play never resolves what it would transcribe
      SettingBoxKey.autoPlayEnable: true,
    });
    // a file: the page's local mode, with no platform subtitles in the way
    const localTag = 'selftest_keepgoing_local';
    final local = File(video).existsSync();
    if (local) {
      unawaited(LocalPlayer.open(video, heroTag: localTag));
    } else {
      await PiliScheme.routePushFromUrl(
        'https://www.bilibili.com/video/$video',
      );
    }
    VideoDetailController? page;
    for (var i = 0; i < 20 && page == null; i++) {
      await Future.delayed(const Duration(milliseconds: 500));
      try {
        page = Get.find<VideoDetailController>(
          tag: local
              ? localTag
              : Get.parameters['heroTag'] ?? Get.arguments?['heroTag'],
        );
      } catch (_) {}
    }
    if (page == null) return {'pass': false, 'reason': 'no page'};
    final clock = Stopwatch()..start();
    final stages = <String>[];
    String? language;
    int? cuesAtLanguage;
    int? msToLanguage;
    AsrSession? session;
    while (clock.elapsed < Duration(seconds: seconds)) {
      await Future.delayed(const Duration(milliseconds: 250));
      session = page.asrSession.value ?? session;
      final state = session?.state.value;
      final name = state?.stage.name ?? 'none';
      if (stages.isEmpty || stages.last != name) stages.add(name);
      if (language == null && state?.language != null) {
        language = state!.language;
        cuesAtLanguage = session!.cues.length;
        msToLanguage = clock.elapsedMilliseconds;
      }
      if (state?.stage == AsrStage.done ||
          state?.stage == AsrStage.failed ||
          (state?.stage == AsrStage.idle && (session?.runCount ?? 0) > 0)) {
        break;
      }
    }
    final state = session?.state.value;
    final cues = session?.cues.length ?? 0;
    final result = {
      // started by itself, never idle once running, the language found is
      // the app's own, and text kept coming after it was found
      'pass':
          session != null &&
          session.runCount > 0 &&
          !stages.contains(AsrStage.idle.name) &&
          !session.hasEnded &&
          language != null &&
          AsrService.isSameMajorLanguage(language, AsrService.appLanguage) &&
          cuesAtLanguage != null &&
          cues > cuesAtLanguage,
      'video': video,
      'asrStages': stages,
      'detectedLanguage': language,
      'msToLanguage': msToLanguage,
      'cuesAtLanguage': cuesAtLanguage,
      'cuesAtEnd': cues,
      'stageAtEnd': state?.stage.name,
      'languageAtEnd': state?.language,
      'runs': session?.runCount,
      'coveredSeconds': session?.coveredSeconds,
      'duration': session?.duration,
      'ms': clock.elapsedMilliseconds,
      'labelOriginal': page.menuStatus('asr')?.text,
      'tracks': [for (final t in page.subtitles) t.lanDoc],
    };
    await page.stopAsr();
    Get.back();
    return result;
  }

  /// The remembered subtitle switch, in the self-test profile's own
  /// settings (the profile has its own storage; the user's are not
  /// touched). Always set: the profile keeps it, and a menu run after an
  /// automatic one was found starting by itself.
  static Future<void> _setSwitch(String choice) =>
      GStorage.setting.put(SettingBoxKey.subtitleChoice, choice);

  /// Where `--shots` puts screenshots of the app, if anywhere.
  static String? _shots;

  /// The app's window as it is drawn now, as a PNG at [name] under
  /// [_shots]. From the root layer, so the window may be at the bottom of
  /// the z-order (see SelfTestWindow); what a platform texture shows (the
  /// video) may come out black. The path written, or null.
  /// `--models-page DIR`: the models page (with the optional English model)
  /// and the licence it comes under, as screenshots in DIR.
  static Future<Map<String, dynamic>> _modelsPage() async {
    unawaited(Get.to(() => const LocalModelsPage()));
    await Future.delayed(const Duration(seconds: 2));
    final page = await _shot('models_page');
    final english = _seesText('英语识别（可选）');
    final notice = _seesText(AsrModelCatalog.parakeet.licence!.notice);
    final context = Get.context;
    String? licence;
    if (context != null && context.mounted) {
      unawaited(AsrEntry.showLicence(context, AsrModelCatalog.parakeet));
      await Future.delayed(const Duration(seconds: 1));
      licence = await _shot('models_licence');
      Get.back();
      await Future.delayed(const Duration(milliseconds: 400));
    }
    Get.back();
    return {
      'pass': english && notice,
      'englishGroup': english,
      'notice': notice,
      'shots': [page, licence],
    };
  }

  /// The performance test as the models page runs it, with the profile's
  /// own models: started from its button, run to the end, its advice and
  /// 详细数据 shown and kept; then started again and left at once, which
  /// must stop it and keep the first result as the page's.
  static Future<Map<String, dynamic>> _benchModelsUi() async {
    // on a short window the card is below the fold: brought into view, as
    // a user scrolling to it would
    Future<void> reveal(String label) async {
      if (_findElement(_isText(label)) case final element?) {
        await Scrollable.ensureVisible(element, alignment: 0.5);
        await Future.delayed(const Duration(milliseconds: 300));
      }
    }

    Future<void> openPage() async {
      unawaited(Get.to(() => const LocalModelsPage()));
      await Future.delayed(const Duration(seconds: 2));
      await reveal('开始测试');
      await reveal('重新测试');
    }

    Future<bool> waitFor(String label, Duration limit) async {
      final end = DateTime.now().add(limit);
      while (DateTime.now().isBefore(end)) {
        if (_seesText(label)) return true;
        await Future.delayed(const Duration(milliseconds: 250));
      }
      return false;
    }

    await openPage();
    final before = Pref.modelBench;
    final started = await _tapText('开始测试') || await _tapText('重新测试');
    final running = _seesText('取消测试');
    final finished = await waitFor('重新测试', const Duration(minutes: 3));
    final kept = Pref.modelBench;
    final advice = _seesLabel('翻译：') || _seesLabel('语音转录模型未下载');
    await reveal('详细数据');
    await _tapText('详细数据');
    final details = _seesLabel('语音转录（SenseVoice）');
    await reveal('详细数据');
    final shot = await _shot('bench_result');
    Get.back();
    await Future.delayed(const Duration(milliseconds: 600));

    // again, and away before it ends
    await openPage();
    final again = await _tapText('重新测试');
    await Future.delayed(const Duration(seconds: 3));
    final stillRunning = _seesText('取消测试');
    Get.back();
    await Future.delayed(const Duration(seconds: 3));
    final afterLeave = Pref.modelBench;
    return {
      'pass':
          started &&
          finished &&
          kept != null &&
          kept != before &&
          advice &&
          details &&
          again &&
          afterLeave == kept,
      'started': started,
      'runningShown': running,
      'finished': finished,
      'stored': kept != null && kept != before,
      'adviceShown': advice,
      'detailsShown': details,
      'secondStarted': again,
      'secondStillRunningAt3s': stillRunning,
      'keptAfterLeaving': afterLeave == kept,
      'stored_json': kept,
      'shots': [shot],
      'benchLog': [
        for (final line in EventLog.recent)
          if (line.contains('[bench]')) line,
      ],
    };
  }

  static Future<String?> _shot(String name, {bool whole = false}) async {
    final dir = _shots;
    if (dir == null) return null;
    try {
      await WidgetsBinding.instance.endOfFrame;
      final view = WidgetsBinding.instance.renderViews.first;
      // `layer`, not `debugLayer`: that one is null in a release build
      // (a phone's, from CI); read here only, never set
      // ignore: invalid_use_of_protected_member
      final layer = view.layer! as OffsetLayer;
      // the root layer draws in physical pixels: bounds in logical ones cut
      // a window at 125 % scaling down to its left 80 % (measured: a
      // 1086-logical-wide page came out showing 869 of it)
      final image = await layer.toImage(
        Offset.zero & view.flutterView.physicalSize,
      );
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final file = File(path.join(dir, '$name.png'));
      await file.parent.create(recursive: true);
      await file.writeAsBytes(png!.buffer.asUint8List());
      return file.path;
    } catch (e) {
      return 'failed: $e';
    }
  }

  /// `--remembered-probe FILE [--hold-off N] [--hold M] [--shots DIR]`: the
  /// remembered switch across videos (design 2026-09-26, phases 4/5). FILE
  /// opens in the page's local mode, which has no platform subtitles:
  /// 1. the switch remembered at the app's language: the video starts
  ///    making its subtitles with no menu action, behind the loading gate;
  /// 2. 关闭字幕 from the menu's path: remembered off, the transcription
  ///    winds down;
  /// 3. the next video (FILE again, on a new page) starts nothing in N s;
  /// 4. the language picked again from the menu's path: the transcription
  ///    never goes idle, and speech in the language needs no model — every
  ///    translated unit passes through.
  static Future<Map<String, dynamic>> _rememberedProbe(
    String file, {
    required int offHold,
    required int hold,
  }) async {
    if (!AsrService.to.modelsReady || !TranslationService.to.modelReady) {
      return {'pass': false, 'reason': 'models missing'};
    }
    final language = AsrService.appLanguage;
    await GStorage.setting.putAll({
      SettingBoxKey.subtitleChoice: language,
      // a fresh profile does not play by itself, and a page that does not
      // play never resolves what it would transcribe
      SettingBoxKey.autoPlayEnable: true,
    });

    Future<VideoDetailController?> open(String tag) async {
      unawaited(LocalPlayer.open(file, heroTag: tag));
      for (var i = 0; i < 20; i++) {
        await Future.delayed(const Duration(milliseconds: 500));
        try {
          return Get.find<VideoDetailController>(tag: tag);
        } catch (_) {}
      }
      return null;
    }

    // 1. remembered: starts by itself
    final opened = DateTime.now();
    int ms() => DateTime.now().difference(opened).inMilliseconds;
    final first = await open('selftest_remembered_1');
    if (first == null) return {'pass': false, 'reason': 'no page'};
    final watch = _GateWatch(
      first.asrPending,
      first.asrGateSkippable,
      opened,
      shot: 'remembered_gate',
      pageOpenedAt: () => first.gateOpenedAt,
      pageSkippableAt: () => first.gateSkippableAt,
    );
    int? sessionMs, translationMs, selectedMs;
    for (var i = 0; i < 120 && selectedMs == null; i++) {
      await Future.delayed(const Duration(milliseconds: 250));
      if (first.asrSession.value != null) sessionMs ??= ms();
      if (first.translation.isActive) translationMs ??= ms();
      if (first.onDeviceShown == language) selectedMs ??= ms();
    }
    watch.dispose();
    final step1 = {
      'pass': sessionMs != null && selectedMs != null,
      'msToSession': sessionMs,
      'msToTranslation': translationMs,
      'msToShown': selectedMs,
      'gate': watch.toJson(),
      'menuPicked': first.menuPicked,
      'menu': [for (final r in OnDeviceMenu.rowsFor(first)) r.toJson()],
    };

    // 2. 关闭字幕: remembered, and what the device made winds down
    final firstSession = first.asrSession.value;
    await first.chooseOff();
    await Future.delayed(const Duration(seconds: 3));
    final step2 = {
      'pass':
          Pref.subtitleChoice == SubtitleChoice.off &&
          first.vttSubtitlesIndex.value == 0 &&
          !first.translation.isActive &&
          (firstSession == null ||
              firstSession.isSwitchedOff ||
              firstSession.state.value.stage == AsrStage.done),
      'remembered': Pref.subtitleChoice,
      'selected': first.vttSubtitlesIndex.value,
      'asrStage': firstSession?.state.value.stage.name,
      'switchedOff': firstSession?.isSwitchedOff,
      'translationActive': first.translation.isActive,
      'label': first.menuStatus('asr')?.text,
    };
    Get.back();
    await Future.delayed(const Duration(seconds: 2));

    // 3. the next video, with the switch off: nothing starts
    final second = await open('selftest_remembered_2');
    if (second == null) {
      return {'pass': false, 'reason': 'no second page', 'step1': step1};
    }
    var started = false;
    for (var i = 0; i < offHold * 4; i++) {
      await Future.delayed(const Duration(milliseconds: 250));
      if (second.asrSession.value != null || second.translation.isActive) {
        started = true;
      }
    }
    final step3 = {
      'pass': !started && second.vttSubtitlesIndex.value <= 0,
      'startedSomething': started,
      'pendingGate': second.asrPending.value,
      'selected': second.vttSubtitlesIndex.value,
      'menuPicked': second.menuPicked,
    };

    // 4. the language again, from the menu's path
    final stages = <String>[];
    final repicked = DateTime.now();
    await second.chooseLanguage(language, second.planFor(language));
    AsrSession? session;
    int? shownMs;
    final clock = Stopwatch()..start();
    while (clock.elapsed < Duration(seconds: hold)) {
      await Future.delayed(const Duration(milliseconds: 250));
      session = second.asrSession.value ?? session;
      final name = session?.state.value.stage.name ?? 'none';
      if (stages.isEmpty || stages.last != name) stages.add(name);
      if (second.onDeviceShown == language) {
        shownMs ??= DateTime.now().difference(repicked).inMilliseconds;
      }
      if (session?.state.value.stage == AsrStage.done && shownMs != null) {
        // what is left to translate settles on the next ticks
        await Future.delayed(const Duration(seconds: 2));
        break;
      }
    }
    final results = second.translation.session.value?.results.values ?? [];
    final passed = results.where((r) => r.passed).length;
    final step4 = {
      'pass':
          session != null &&
          !stages.contains(AsrStage.idle.name) &&
          shownMs != null &&
          results.isNotEmpty &&
          passed == results.length &&
          (second.translation.session.value?.modelLoads ?? 0) == 0,
      'asrStages': stages,
      'msToShown': shownMs,
      'units': results.length,
      'passedUnits': passed,
      'modelLoads': second.translation.session.value?.modelLoads,
      'runs': session?.runCount,
      'cues': session?.cues.length,
      'label': second.menuStatus(language)?.text,
      'remembered': Pref.subtitleChoice,
    };
    await second.stopAsr();
    Get.back();
    return {
      'pass':
          step1['pass'] == true &&
          step2['pass'] == true &&
          step3['pass'] == true &&
          step4['pass'] == true,
      'file': file,
      'language': language,
      'step1RememberedStartsByItself': step1,
      'step2OffFromMenu': step2,
      'step3NextVideoStartsNothing': step3,
      'step4RepickedFromMenu': step4,
    };
  }

  /// `--switch-probe FILE [--off-at N] [--hold M]`: the switch turned off
  /// and on mid-video on the page (design 2026-09-26, 4). With 原文
  /// remembered, FILE (long enough to outlast the wind-down window) starts
  /// transcribing by itself; at N s 关闭字幕 from the menu's path winds it
  /// down — it goes on to a mark past the playhead, stops there at standby
  /// with 已关闭 — and 原文 picked again resumes the same session.
  static Future<Map<String, dynamic>> _switchProbe(
    String file, {
    required int offAt,
    required int hold,
  }) async {
    if (!AsrService.to.modelsReady) {
      return {'pass': false, 'reason': 'models missing'};
    }
    await GStorage.setting.putAll({
      SettingBoxKey.subtitleChoice: SubtitleChoice.original,
      SettingBoxKey.autoPlayEnable: true,
    });
    const tag = 'selftest_switch';
    unawaited(LocalPlayer.open(file, heroTag: tag));
    VideoDetailController? page;
    for (var i = 0; i < 20 && page == null; i++) {
      await Future.delayed(const Duration(milliseconds: 500));
      try {
        page = Get.find<VideoDetailController>(tag: tag);
      } catch (_) {}
    }
    if (page == null) return {'pass': false, 'reason': 'no page'};
    final clock = Stopwatch()..start();
    String now() => (clock.elapsedMilliseconds / 1000).toStringAsFixed(1);
    final timeline = <String>[];
    String? last;
    void note() {
      final s = page!.asrSession.value;
      final line =
          '${s?.state.value.stage.name ?? 'none'}'
          '${s?.isSwitchedOff ?? false ? ' off' : ''}'
          '${s?.isWoundDown ?? false ? ' wound' : ''}'
          ' | ${page.menuStatus('asr')?.text}';
      if (line != last) timeline.add('${now()} s: $line');
      last = line;
    }

    while (clock.elapsed < Duration(seconds: offAt)) {
      await Future.delayed(const Duration(milliseconds: 250));
      note();
    }
    final session = page.asrSession.value;
    if (session == null) {
      return {'pass': false, 'reason': 'nothing started', 'timeline': timeline};
    }
    final playheadAtOff = page.plPlayerController.position.value;
    final coveredAtOff = session.coveredSeconds;
    await page.chooseOff();
    final mark = session.windDownUntil;
    timeline.add('${now()} s: 关闭字幕, mark ${mark?.toStringAsFixed(1)}');
    while (clock.elapsed < Duration(seconds: offAt + hold) &&
        !session.isWoundDown &&
        session.state.value.stage != AsrStage.done) {
      await Future.delayed(const Duration(milliseconds: 250));
      note();
    }
    final coveredEndAtWound = session.transcript.coveredEnd(
      playheadAtOff.toDouble(),
    );
    final woundStage = session.state.value.stage;
    final woundLabel = page.menuStatus('asr')?.text;
    final runsAtWound = session.runCount;
    // a while switched off: nothing new runs
    await Future.delayed(const Duration(seconds: 5));
    note();
    final runsAfterIdle = session.runCount;
    final coveredWhileOff = session.coveredSeconds;

    // 原文 again
    await page.chooseLanguage('asr', page.planFor('asr'));
    timeline.add('${now()} s: 原文 picked again');
    final resumedAt = clock.elapsed;
    var leftStandby = false;
    while (clock.elapsed - resumedAt < const Duration(seconds: 30)) {
      await Future.delayed(const Duration(milliseconds: 250));
      note();
      final stage = session.state.value.stage;
      if (stage == AsrStage.transcribing ||
          stage == AsrStage.extracting ||
          stage == AsrStage.done) {
        leftStandby = true;
        if (session.coveredSeconds > coveredWhileOff + 5 ||
            stage == AsrStage.done) {
          break;
        }
      }
    }
    final result = {
      'pass':
          !session.isWoundDown &&
          woundStage == AsrStage.standby &&
          (woundLabel?.startsWith(asrWoundDownMessage) ?? false) &&
          runsAfterIdle == runsAtWound &&
          identical(page.asrSession.value, session) &&
          !session.isSwitchedOff &&
          leftStandby &&
          session.coveredSeconds > coveredWhileOff,
      'file': file,
      'playheadAtOff': playheadAtOff,
      'coveredAtOff': coveredAtOff,
      'windDownMark': mark,
      'coveredEndAtWoundDown': coveredEndAtWound,
      'stageWoundDown': woundStage.name,
      'labelWoundDown': woundLabel,
      'runsWhileOff': runsAfterIdle - runsAtWound,
      'sameSessionAfterOn': identical(page.asrSession.value, session),
      'leftStandbyAfterOn': leftStandby,
      'coveredWhileOff': coveredWhileOff,
      'coveredAtEnd': session.coveredSeconds,
      'stageAtEnd': session.state.value.stage.name,
      'timeline': timeline,
    };
    await page.stopAsr();
    Get.back();
    return result;
  }

  /// The text of the VTT cue showing at [seconds], if any.
  static String? _vttLineAt(String vtt, double seconds) {
    final time = RegExp(
      r'(\d+):(\d+):(\d+)\.(\d+) --> (\d+):(\d+):(\d+)\.(\d+)\n([\s\S]*?)(?:\n\n|$)',
    );
    double at(Match m, int i) =>
        int.parse(m[i]!) * 3600 +
        int.parse(m[i + 1]!) * 60 +
        int.parse(m[i + 2]!) +
        int.parse(m[i + 3]!) / 1000;
    for (final m in time.allMatches(vtt)) {
      if (at(m, 1) <= seconds && seconds < at(m, 5)) return m[9];
    }
    return null;
  }

  /// LibrePili: how our transcription of a video compares with the
  /// captions YouTube ships for the same one.
  ///
  /// Compared on shape rather than on wording: how many cues, how long each
  /// is on screen, how many characters it carries, how much of the audio
  /// carries a subtitle at all. Those are the properties that were reported
  /// as wrong, and unlike the text they can be put side by side.
  static Future<Map<String, dynamic>> _captionCompare(String input) async {
    // Both platforms ship captions and both can be compared the same way;
    // only the fetching differs. A bilibili link goes down the bilibili path
    // so one flag covers either.
    if (IdUtils.bvRegex.firstMatch(input) case final bv?) {
      return _captionCompareBili(bv.group(0)!);
    }
    final videoId = tryParseYouTubeVideoId(input) ?? input;
    final source = YtDirectSource.create();
    final router = YtSourceRouter(source);

    final info = await router.run((s) => s.detail(videoId));
    final detail = info.value;
    if (detail == null) {
      return {
        'pass': false,
        'reason': 'no detail',
        'verdict': '${info.verdict}',
      };
    }
    final tracks = detail.captionTracks;
    if (tracks.isEmpty) {
      return {'pass': false, 'reason': 'this video ships no captions'};
    }
    // Transcribe FIRST, because which track is a fair baseline depends on
    // what language is being spoken and only the recogniser can say.
    final streams = await router.run((s) => s.streams(videoId));
    final audioUrl = streams.value?.audioUrl;
    if (audioUrl == null || audioUrl.isEmpty) {
      return {'pass': false, 'reason': 'no audio stream'};
    }
    final ours = await _asr(audioUrl);
    final durationSeconds = detail.duration.inSeconds.toDouble();

    // Both kinds, where the video has both. "视频自带" and "平台生成" are
    // different things and the question was about both: an author's track is
    // hand-written and usually the better-typeset one, the automatic track
    // is the one guaranteed to be a transcript of the speech.
    final spoken = ours['language'] as String?;
    final chosen = _baselinesFor(
      tracks,
      isAutomatic: (t) => t.isAutomatic,
      languageOf: (t) => t.languageCode,
      spoken: spoken,
    );
    final baselines = <Map<String, Object?>>[];
    for (final candidate in chosen) {
      final t = candidate.track;
      final content = await router.run((s) => s.captionContent(t));
      final cues = content.value == null
          ? const <AsrCue>[]
          : _parseVtt(content.value!);
      baselines.add({
        'kind': candidate.kind,
        'track':
            '${t.languageCode} ${t.name}'
            '${t.isAutomatic ? ' (auto)' : ''}',
        'cueCount': cues.length,
        'script': cues.isEmpty ? null : _scriptMix(cues),
        'stats': cues.isEmpty ? null : _cueStats(cues, durationSeconds),
      });
    }
    if (baselines.isEmpty) {
      return {'pass': false, 'reason': 'caption fetch failed'};
    }
    // the primary one stays the transcript where there is one
    final picked = chosen.first;
    final track = picked.track;
    final primary = await router.run((s) => s.captionContent(track));
    final theirs = primary.value == null
        ? const <AsrCue>[]
        : _parseVtt(primary.value!);

    return {
      'pass': ours['pass'] == true && theirs.isNotEmpty,
      'videoId': videoId,
      'durationSeconds': durationSeconds,
      'theirTrack':
          '${track.languageCode} ${track.name}'
          '${track.isAutomatic ? ' (auto)' : ''}',
      'baselineChosenBy': picked.kind,
      'baselineMayBeTranslation': picked.mayBeTranslation,
      // every track worth measuring against, not just the chosen one
      'baselines': baselines,
      // every track, because which one is a transcript and which a
      // translation decides what the comparison means
      'allTracks': [
        for (final t in tracks)
          '${t.languageCode}${t.isAutomatic ? ' (auto)' : ''}'
              '${t.name.isEmpty ? '' : ' ${t.name}'}',
      ],
      'theirCueCount': theirs.length,
      // Which script each side wrote in. The recogniser supports zh/en/ja/
      // ko/yue and picks one; if it picks the wrong one it still produces
      // fluent-looking text, just in the wrong language. Counting characters
      // says which, without putting either transcript side by side.
      'theirScript': _scriptMix(theirs),
      'theirStats': _cueStats(theirs, durationSeconds),
      'ourLanguage': ours['language'],
      'ourCueCount': ours['cueCount'],
      'ourScript': ours['script'],
      'ourStats': ours['cueStats'],
      'ourCoverageVsVad': ours['coverageVsVad'],
      // the text itself, to see WHERE the breaks land — a statistic about
      // line length says nothing about whether a line ends mid-word
      'ourSampleCues': ours['cues'],
      'ourRawTokens': ours['rawTokens'],
      'ourSegments': ours['segments'],
      'ourBuiltCues': ours['builtCues'],
    };
  }

  /// The same comparison for a bilibili video.
  ///
  /// bilibili marks a machine-made track with `type == 1` (`isAi`), which is
  /// the counterpart of YouTube's automatic track: the one guaranteed to be
  /// a transcript rather than a translation. Where a video has both, the AI
  /// track is the baseline for the same reason.
  static Future<Map<String, dynamic>> _captionCompareBili(String bvid) async {
    final intro = await VideoHttp.videoIntro(bvid: bvid);
    final detail = intro.dataOrNull;
    if (detail == null) {
      return {'pass': false, 'reason': 'no detail', 'bvid': bvid};
    }
    final cid = detail.cid;
    if (cid == null) {
      return {'pass': false, 'reason': 'no cid', 'bvid': bvid};
    }

    final info = await VideoHttp.playInfo(bvid: bvid, cid: cid);
    var tracks =
        info.dataOrNull?.subtitle?.subtitles ?? const <bili_sub.Subtitle>[];
    final loggedIn = Accounts.main.isLogin;
    var viaGrpc = false;
    // The same fallback the video page uses. `player/wbi/v2` returns an empty
    // list to an anonymous caller — measured across six request shapes,
    // including one carrying a valid bili_ticket — while the gRPC DmView
    // interface returns the tracks perfectly well without an account. The
    // probe called only the REST endpoint, which is why the list looked
    // unavailable and got written up as "you have to be logged in". It is the
    // other way round: this is the anonymous path, and it works.
    final aid = detail.aid;
    if (tracks.isEmpty && aid != null) {
      final view = await DmGrpc.dmView(aid, cid);
      if (view case Success(:final response) when response.hasSubtitle()) {
        tracks = response.subtitle.subtitles
            .map(
              (i) => bili_sub.Subtitle(
                lan: i.lan,
                lanDoc: i.lanDoc,
                // `getSubtitles` prepends the scheme, as the REST list omits it
                subtitleUrl: i.subtitleUrl.replaceFirst(
                  RegExp('^https?:'),
                  '',
                ),
                isAi: i.type == SubtitleType.AI,
                source: i.type == SubtitleType.AI
                    ? SubtitleSource.platform
                    : SubtitleSource.author,
              ),
            )
            .toList();
        viaGrpc = tracks.isNotEmpty;
      }
    }

    final play = await VideoHttp.videoUrl(
      bvid: bvid,
      cid: cid,
      qn: 64,
      tryLook: true,
      videoType: VideoType.ugc,
    );
    final audioUrl = play.dataOrNull?.dash?.audio?.firstOrNull?.baseUrl;
    if (audioUrl == null || audioUrl.isEmpty) {
      return {'pass': false, 'reason': 'no audio stream', 'bvid': bvid};
    }
    final ours = await _asr(audioUrl);
    final durationSeconds = (detail.duration ?? 0).toDouble();

    List<AsrCue> theirs = const [];
    bili_sub.Subtitle? track;
    String baselineReason = 'no track';
    var mayBeTranslation = false;
    if (tracks.isNotEmpty) {
      final picked = _baselinesFor(
        tracks,
        isAutomatic: (t) => t.isAi,
        languageOf: (t) => t.lan,
        spoken: ours['language'] as String?,
      ).first;
      track = picked.track;
      baselineReason = picked.kind;
      mayBeTranslation = picked.mayBeTranslation;
      final url = track.subtitleUrl;
      if (url != null && url.isNotEmpty) {
        final body = await VideoHttp.getSubtitles(url);
        if (body != null) theirs = _parseVtt(body);
      }
    }

    return {
      'pass': ours['pass'] == true && theirs.isNotEmpty,
      'bvid': bvid,
      'cid': cid,
      'loggedIn': loggedIn,
      // which interface the list came from, so an empty one is never again
      // read as a statement about accounts
      'trackSource': viaGrpc ? 'grpc DmView' : 'rest player/wbi/v2',
      'durationSeconds': durationSeconds,
      'theirTrack': track == null
          ? null
          : '${track.lan} ${track.lanDoc}${track.isAi ? ' (auto)' : ''}',
      'baselineChosenBy': baselineReason,
      'baselineMayBeTranslation': mayBeTranslation,
      'allTracks': [
        for (final t in tracks)
          '${t.lan}${t.isAi ? ' (auto)' : ''} ${t.lanDoc}',
      ],
      'theirCueCount': theirs.length,
      'theirScript': theirs.isEmpty ? null : _scriptMix(theirs),
      'theirStats': theirs.isEmpty ? null : _cueStats(theirs, durationSeconds),
      'ourLanguage': ours['language'],
      'ourCueCount': ours['cueCount'],
      'ourScript': ours['script'],
      'ourStats': ours['cueStats'],
      'ourCoverageVsVad': ours['coverageVsVad'],
    };
  }

  /// Which caption track to measure ours against.
  ///
  /// Only a machine-made track is guaranteed to be a *transcript*. An
  /// author's track is very often a translation, and a translation is in
  /// another language by design — measuring against one and concluding "the
  /// recogniser picked the wrong language" is a conclusion about the
  /// baseline, not about the recogniser. That mistake has now been made
  /// twice: once on a Japanese video whose author uploaded zh/ko/en, and
  /// again on a Chinese one with no automatic track at all, where falling
  /// back to `tracks.first` picked the English translation.
  ///
  /// So: the automatic track where there is one; otherwise the author track
  /// whose language matches what was actually recognised; otherwise the
  /// first, flagged so the numbers are not read as a language verdict.
  static List<({T track, String kind, bool mayBeTranslation})> _baselinesFor<T>(
    List<T> tracks, {
    required bool Function(T) isAutomatic,
    required String Function(T) languageOf,
    required String? spoken,
  }) {
    final out = <({T track, String kind, bool mayBeTranslation})>[];
    if (tracks.firstWhereOrNull(isAutomatic) case final auto?) {
      out.add((track: auto, kind: '平台生成', mayBeTranslation: false));
    }
    // the author's own track in the spoken language: hand-written, and the
    // fair reference for how a subtitle should be broken and timed
    if (spoken != null && spoken.isNotEmpty) {
      final match = tracks.firstWhereOrNull(
        (t) => !isAutomatic(t) && _sameMajorLanguage(languageOf(t), spoken),
      );
      if (match != null) {
        out.add((track: match, kind: '视频自带', mayBeTranslation: false));
      }
    }
    if (out.isEmpty && tracks.isNotEmpty) {
      out.add((
        track: tracks.first,
        kind: '回退（可能是译文）',
        mayBeTranslation: true,
      ));
    }
    return out;
  }

  /// `zh-CN` and `zh` are the same language here; `ai-zh` is bilibili's.
  static bool _sameMajorLanguage(String a, String b) {
    String major(String code) {
      final cleaned = code.toLowerCase().replaceFirst(RegExp(r'^ai-'), '');
      final cut = cleaned.indexOf(RegExp(r'[-_]'));
      return cut == -1 ? cleaned : cleaned.substring(0, cut);
    }

    return AsrService.isSameMajorLanguage(major(a), major(b));
  }

  /// A WebVTT body into cues. Only the timing lines matter here; cue
  /// settings (`align:`, `position:`) and any styling blocks are skipped.
  static List<AsrCue> _parseVtt(String body) {
    final cues = <AsrCue>[];
    final lines = body.replaceAll('\r\n', '\n').split('\n');
    final arrow = RegExp(
      r'(\d{1,2}:\d{2}:\d{2}[.,]\d{1,3}|\d{1,2}:\d{2}[.,]\d{1,3})\s*-->\s*(\d{1,2}:\d{2}:\d{2}[.,]\d{1,3}|\d{1,2}:\d{2}[.,]\d{1,3})',
    );
    double parse(String stamp) {
      final clean = stamp.replaceAll(',', '.');
      final parts = clean.split(':');
      var seconds = 0.0;
      for (final part in parts) {
        seconds = seconds * 60 + (double.tryParse(part) ?? 0);
      }
      return seconds;
    }

    for (var i = 0; i < lines.length; i++) {
      final match = arrow.firstMatch(lines[i]);
      if (match == null) continue;
      final from = parse(match.group(1)!);
      final to = parse(match.group(2)!);
      final text = StringBuffer();
      for (var j = i + 1; j < lines.length; j++) {
        final line = lines[j].trim();
        if (line.isEmpty || arrow.hasMatch(line)) break;
        if (text.isNotEmpty) text.write(' ');
        // strip the inline timing tags an auto-caption carries
        text.write(
          line
              .replaceAll(RegExp(r'<[^>]*>'), '')
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim(),
        );
      }
      final content = text.toString().trim();
      if (content.isNotEmpty) {
        cues.add(AsrCue(from: from, to: to, content: content));
      }
    }
    return cues;
  }

  /// LibrePili: open a bilibili video the way a link does, and report what
  /// the player is actually doing.
  ///
  /// Written for "this video will not play": the useful answer is not
  /// whether it failed but *where* — the API refusing, no stream of a usable
  /// quality coming back, the URL resolving but the transport stalling, or
  /// the page throwing while it draws. Each of those looks the same from the
  /// outside and needs a different fix, so each is reported separately.

  /// Comment translation with the real model
  /// (research/comment-translation-design-2026-09-25.md, C2): whether the
  /// marks standing for emotes, @names, timestamps and links come back, what
  /// the translations read like, and how long each takes.
  static Future<Map<String, dynamic>> _commentTranslateProbe() async {
    Content c(
      String message, {
      List<String> emotes = const [],
      List<String> at = const [],
    }) {
      final content = Content(message: message);
      for (final e in emotes) {
        content.emotes[e] = Emote(text: e);
      }
      for (final name in at) {
        content.atNameToMid[name] = Int64(1);
      }
      return content;
    }

    final comments = [
      c('This part at 3:20 is my favourite [doge]', emotes: ['[doge]']),
      c('@小明 you have to watch this, it is amazing', at: ['小明']),
      c('この動画めっちゃ好きです[笑哭]', emotes: ['[笑哭]']),
      c('한국에서 보고 있어요 너무 좋아요'),
      c('Who else is here after the update? 1:02:15 is the best bit'),
      c('The song is https://example.com/song check it out'),
      c("C'est vraiment une très belle vidéo, merci [OK]", emotes: ['[OK]']),
      c('I love how you explained it, thanks!'),
      c(
        '@Alice @Bob look at 12:30 [doge][doge]',
        emotes: ['[doge]'],
        at: ['Alice', 'Bob'],
      ),
      c('Das ist wirklich sehr schön gemacht'),
    ];
    final results = <Map<String, Object?>>[];
    final clock = Stopwatch()..start();
    for (final content in comments) {
      final protected = CommentTranslator.protect(content);
      final started = clock.elapsedMilliseconds;
      final reply = await TranslationService.to.translateText(
        protected.text,
        into: 'zh',
      );
      final restored = reply == null ? null : protected.restore(reply);
      results.add({
        'source': content.message,
        'sent': protected.text,
        'reply': reply,
        'restored': restored,
        'marksKept': restored != null,
        'ms': clock.elapsedMilliseconds - started,
      });
    }
    final kept = results.where((r) => r['marksKept'] == true).length;
    return {
      'pass': kept == results.length,
      'kept': '$kept/${results.length}',
      'results': results,
    };
  }

  /// `--comment-bilingual`: a bilibili video's comments with the list's
  /// switch on (bilingual), one comment turned back to its original by its
  /// own button, then the switch off and that comment turned on alone.
  static Future<Map<String, dynamic>> _commentBilingualBili(String url) async {
    await PiliScheme.routePushFromUrl(url);
    await Future.delayed(const Duration(seconds: 5));
    final VideoDetailController controller;
    try {
      controller = Get.find<VideoDetailController>(
        tag: Get.parameters['heroTag'] ?? Get.arguments?['heroTag'],
      );
    } catch (e) {
      return {'pass': false, 'reason': 'the page never opened: $e'};
    }
    WpRead.tabsOf(controller).animateTo(1);
    final reply = Get.find<VideoReplyController>(tag: controller.heroTag);
    if (reply.loadingState.value is Loading) unawaited(reply.queryData());
    for (var i = 0; i < 80 && reply.loadingState.value is! Success; i++) {
      await Future.delayed(const Duration(milliseconds: 250));
    }
    final state = reply.loadingState.value;
    if (state is! Success<List<ReplyInfo>?>) {
      return {'pass': false, 'reason': '$state'};
    }
    final list = state.response ?? const [];
    final result = await _commentBilingual(
      prefix: 'bili',
      translator: reply.translator,
      master: () => reply.translator.toggle(list),
      ids: [for (final r in list) CommentTranslator.idOf(r)],
    );
    Get.back();
    await Future.delayed(const Duration(seconds: 1));
    return result;
  }

  /// [_commentBilingualBili] for a YouTube video.
  static Future<Map<String, dynamic>> _commentBilingualYt(String input) async {
    final videoId = tryParseYouTubeVideoId(input) ?? input;
    unawaited(Get.toNamed('/ytVideo', parameters: {'id': videoId}));
    await Future.delayed(const Duration(seconds: 4));
    final controller = Get.find<YtVideoController>(tag: videoId);
    for (var i = 0; i < 20 && controller.stage.value != .ready; i++) {
      await Future.delayed(const Duration(seconds: 1));
    }
    await _tapText('评论');
    controller.ensureCommentsStarted();
    for (var i = 0; i < 80 && controller.comments.isEmpty; i++) {
      await Future.delayed(const Duration(milliseconds: 250));
    }
    final translator = controller.commentTranslator;
    final result = await _commentBilingual(
      prefix: 'yt',
      translator: translator,
      master: () => translator.toggleTexts(controller.loadedCommentTexts),
      ids: [for (final c in controller.comments) c.commentId],
    );
    Get.back();
    await Future.delayed(const Duration(seconds: 1));
    return result;
  }

  /// Whether the window covers its display. The player's fullscreen is the
  /// native one (media_kit's), which window_manager's isFullScreen does not
  /// see: it said false in fullscreen.
  static bool _windowCoversDisplay() {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    return view.physicalSize == view.display.size;
  }

  /// Fullscreen on, then Esc pressed as a keyboard does: where the app is
  /// after (the route, the player's flag, the window).
  static Future<Map<String, Object?>> _fullScreenEsc(
    PlPlayerController player,
  ) async {
    await player.triggerFullScreen(status: true);
    await Future.delayed(const Duration(seconds: 2));
    final routeBefore = Get.currentRoute;
    final windowBefore = _windowCoversDisplay();
    await _press(LogicalKeyboardKey.escape, PhysicalKeyboardKey.escape);
    await Future.delayed(const Duration(seconds: 2));
    return {
      'routeBefore': routeBefore,
      'windowBefore': windowBefore,
      'routeAfter': Get.currentRoute,
      'playerFullScreenAfter': player.isFullScreen.value,
      'windowFullScreenAfter': _windowCoversDisplay(),
    };
  }

  /// `--yt-shell-probe`: see where it is parsed.
  static Future<Map<String, dynamic>> _ytShellProbe(String input) async {
    final videoId = tryParseYouTubeVideoId(input) ?? input;
    Future<YtVideoController> open() async {
      unawaited(Get.toNamed('/ytVideo', parameters: {'id': videoId}));
      await Future.delayed(const Duration(seconds: 4));
      final controller = Get.find<YtVideoController>(tag: videoId);
      for (var i = 0; i < 20 && controller.stage.value != .ready; i++) {
        await Future.delayed(const Duration(seconds: 1));
      }
      await Future.delayed(const Duration(seconds: 2));
      return controller;
    }

    // what the window is left in, undone for the next step
    Future<void> leaveFullScreen() async {
      await exitDesktopFullScreen();
      await Future.delayed(const Duration(seconds: 1));
    }

    // while it loads: the stand-in's way back
    unawaited(Get.toNamed('/ytVideo', parameters: {'id': videoId}));
    bool? standInBack;
    for (var i = 0; i < 40 && standInBack == null; i++) {
      await Future.delayed(const Duration(milliseconds: 100));
      if (Get.isRegistered<YtVideoController>(tag: videoId) &&
          Get.find<YtVideoController>(tag: videoId).stage.value == .loading) {
        await WidgetsBinding.instance.endOfFrame;
        standInBack =
            _findElement(
              (e) =>
                  e.widget is IconButton &&
                  (e.widget as IconButton).tooltip == '返回',
            ) !=
            null;
      }
    }
    Get.back();
    await Future.delayed(const Duration(seconds: 2));

    var controller = await open();
    var player = controller.plPlayerController;
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final result = <String, Object?>{
      'standInBackWhileLoading': standInBack,
      'screenRatio': player.screenRatio,
      'windowRatio': view.physicalSize.height / view.physicalSize.width,
    };

    // D: the bilibili page's danmaku switch, saved as a setting
    final key = SettingBoxKey.enableShowDanmaku;
    final had = GStorage.setting.containsKey(key);
    final before = GStorage.setting.get(key);
    await _press(LogicalKeyboardKey.keyD, PhysicalKeyboardKey.keyD);
    await Future.delayed(const Duration(milliseconds: 500));
    result['danmakuSetting'] = {
      'before': before,
      'after': GStorage.setting.get(key),
    };
    had
        ? await GStorage.setting.put(key, before)
        : await GStorage.setting.delete(key);

    // 返回主页 in fullscreen, pressed as its button is; first, as Esc can
    // leave the player's fullscreen flag set
    await player.triggerFullScreen(status: true);
    await Future.delayed(const Duration(seconds: 2));
    final windowBefore = _windowCoversDisplay();
    final home = _findElement(
      (e) =>
          e.widget is IconButton && (e.widget as IconButton).tooltip == '返回主页',
    );
    (home?.widget as IconButton?)?.onPressed?.call();
    await Future.delayed(const Duration(seconds: 2));
    result['home'] = {
      'found': home != null,
      'windowBefore': windowBefore,
      'routeAfter': Get.currentRoute,
      'playerFullScreenAfter': player.isFullScreen.value,
      'windowFullScreenAfter': _windowCoversDisplay(),
    };
    await leaveFullScreen();

    if (!Get.currentRoute.startsWith('/ytVideo')) {
      controller = await open();
      player = controller.plPlayerController;
    }
    result['esc'] = await _fullScreenEsc(player);
    await leaveFullScreen();
    if (Get.currentRoute.startsWith('/ytVideo')) Get.back();
    await Future.delayed(const Duration(seconds: 1));
    return result;
  }

  /// `--yt-fullscreen-reply`: the comment list scrolled down, the video into
  /// fullscreen and out as the player's button does. Whether the list and
  /// the player are the ones from before (their State) and where the list is.
  static Future<Map<String, dynamic>> _ytFullscreenReply(
    String input,
    Size? window,
  ) async {
    final videoId = tryParseYouTubeVideoId(input) ?? input;
    if (window != null) {
      await SelfTestWindow.setSize(window);
      await Future.delayed(const Duration(seconds: 1));
    }
    unawaited(Get.toNamed('/ytVideo', parameters: {'id': videoId}));
    await Future.delayed(const Duration(seconds: 4));
    final controller = Get.find<YtVideoController>(tag: videoId);
    for (var i = 0; i < 20 && controller.stage.value != .ready; i++) {
      await Future.delayed(const Duration(seconds: 1));
    }
    await _tapText('评论');
    controller.ensureCommentsStarted();
    for (var i = 0; i < 80 && controller.comments.isEmpty; i++) {
      await Future.delayed(const Duration(milliseconds: 250));
    }
    await Future.delayed(const Duration(seconds: 1));
    // the pane's vertical list (not a row of chips in it)
    ScrollableState? list() {
      final pane = _findElement((e) => e.widget is YtCommentPane);
      ScrollableState? found;
      void visit(Element e) {
        if (found != null) return;
        if (e case StatefulElement(:final ScrollableState state)
            when axisDirectionToAxis(state.axisDirection) == Axis.vertical) {
          found = state;
          return;
        }
        e.visitChildren(visit);
      }

      pane?.visitChildren(visit);
      return found;
    }

    State? playerState() => (_findElement(
      (e) => e.widget is PLVideoPlayer,
    ) as StatefulElement?)?.state;

    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final logical = view.physicalSize / view.devicePixelRatio;
    final player = controller.plPlayerController;
    final before = list();
    final playerBefore = playerState();
    if (before == null || playerBefore == null) {
      Get.back();
      return {
        'pass': false,
        'error': 'no comment list or no player',
        'comments': controller.comments.length,
      };
    }
    final to = math.min(800.0, before.position.maxScrollExtent);
    before.position.jumpTo(to);
    await Future.delayed(const Duration(seconds: 1));
    final at = before.position.pixels;
    await player.triggerFullScreen(status: true);
    await Future.delayed(const Duration(seconds: 3));
    final fullscreen = player.isFullScreen.value;
    await player.triggerFullScreen(status: false);
    await Future.delayed(const Duration(seconds: 3));
    final after = list();
    final afterPixels = after?.position.pixels;
    final samePlayer = identical(playerState(), playerBefore);
    bool shows(String text) =>
        _findElement(
          (e) => e.widget is Text && (e.widget as Text).data == text,
        ) !=
        null;
    final tabsAfter = [
      for (final t in ['相关视频', '简介', '评论'])
        if (shows(t)) t,
    ];
    final afterShot = await _shot('yt_fullscreen_after');
    // and to the other tab and back (相关视频 on a wide window, 简介 on a
    // narrow one): the list kept there too (user 2026-10-28)
    await _tapText(shows('相关视频') ? '相关视频' : '简介');
    await Future.delayed(const Duration(seconds: 1));
    await _tapText('评论');
    await Future.delayed(const Duration(seconds: 1));
    final tabPixels = list()?.position.pixels;
    final result = {
      'window': '${logical.width.round()}x${logical.height.round()}',
      'comments': controller.comments.length,
      'scrolledTo': at,
      'wentFullscreen': fullscreen,
      'after': afterPixels,
      'sameList': identical(after, before),
      'samePlayer': samePlayer,
      'afterTabSwitch': ?tabPixels,
      'tabsAfter': tabsAfter,
      'afterShot': ?afterShot,
    };
    result['pass'] =
        at > 0 &&
        fullscreen &&
        afterPixels != null &&
        (afterPixels - at).abs() < 1 &&
        tabPixels != null &&
        (tabPixels - at).abs() < 1;
    Get.back();
    await Future.delayed(const Duration(seconds: 1));
    return result;
  }

  /// The three screens, the same way on both platforms: [master] is what
  /// the list's 翻译 button does; each comment's own button is tapped.
  static Future<Map<String, dynamic>> _commentBilingual({
    required String prefix,
    required CommentTranslator translator,
    required VoidCallback master,
    required List<String> ids,
  }) async {
    CommentTranslator.debugDisplay = CommentTranslationDisplay.bilingual;
    try {
      bool button(Element e, String id) => switch (e.widget) {
        CommentTranslateButton(id: final i) => i == id,
        _ => false,
      };
      String? target;
      // the comment's button low in the view, so its text above it shows
      Future<void> reveal() async {
        final id = target;
        final element = id == null ? null : _findElement((e) => button(e, id));
        if (element != null) {
          await Scrollable.ensureVisible(element, alignment: 0.75);
        }
        await Future.delayed(const Duration(milliseconds: 600));
      }

      master();
      final clock = Stopwatch()..start();
      while (translator.busy && clock.elapsed < const Duration(minutes: 4)) {
        await Future.delayed(const Duration(milliseconds: 500));
      }
      final translated = ids.where(translator.showsTranslation).toList();
      // the first translated comment that is built
      for (final id in translated) {
        final element = _findElement((e) => button(e, id));
        if (element == null) continue;
        await Scrollable.ensureVisible(element, alignment: 0.75);
        target = id;
        break;
      }
      await Future.delayed(const Duration(milliseconds: 800));
      await reveal();
      final masterOn = await _shot(
        '${prefix}_1_master_on_bilingual',
        whole: true,
      );
      final first = {
        'master': translator.enabled.value,
        'translated': translated.length,
        'loaded': ids.length,
        'ms': clock.elapsedMilliseconds,
      };
      if (target == null) {
        return {
          'pass': false,
          'reason': 'no translated comment with a button on screen',
          'masterOn': first,
          'shots': [masterOn],
        };
      }
      final id = target;
      // one comment back to its original, by its own button
      final tappedOff = await _tap((e) => button(e, id));
      await Future.delayed(const Duration(milliseconds: 500));
      await reveal();
      final oneOff = await _shot('${prefix}_2_one_item_off', whole: true);
      final second = {
        'master': translator.enabled.value,
        'shows': translator.shows(id),
        'overrides': translator.overrides,
      };
      // the switch off, then that comment on alone
      master();
      await Future.delayed(const Duration(milliseconds: 800));
      final tappedOn = await _tap((e) => button(e, id));
      for (var i = 0; i < 120 && translator.pending(id); i++) {
        await Future.delayed(const Duration(milliseconds: 500));
      }
      await Future.delayed(const Duration(milliseconds: 500));
      await reveal();
      final oneOn = await _shot('${prefix}_3_master_off_one_on', whole: true);
      final third = {
        'master': translator.enabled.value,
        'shows': translator.shows(id),
        'showsTranslation': translator.showsTranslation(id),
        'othersShown': translated
            .where((e) => e != id && translator.shows(e))
            .length,
        'overrides': translator.overrides,
      };
      return {
        'pass':
            tappedOff &&
            tappedOn &&
            first['master'] == true &&
            second['master'] == true &&
            second['shows'] == false &&
            third['master'] == false &&
            third['showsTranslation'] == true &&
            third['othersShown'] == 0,
        'comment': id,
        'masterOn': first,
        'oneOff': second,
        'masterOffOneOn': third,
        'shots': [masterOn, oneOff, oneOn],
      };
    } finally {
      CommentTranslator.debugDisplay = null;
    }
  }

  /// `--focus-probe`: see [_focusProbe]; also presses keys (see
  /// [_keyProbe]).
  static bool debugFocusProbe = false;

  /// `--comments-probe`: see [_commentsProbe].
  static bool debugCommentsProbe = false;

  /// `--comments-first`: see [_translatePageBili].
  static bool debugCommentsFirst = false;

  /// The page's comments, translated as the 翻译 button does it
  /// (research/comment-translation-design-2026-09-25.md, E3): how many were
  /// to be translated, how many were, a few of them side by side, and how
  /// long it took. The comments tab is shown, so they are rendered.
  static Future<Map<String, Object?>> _commentsProbe(
    VideoDetailController controller,
  ) async {
    WpRead.tabsOf(controller).animateTo(1);
    final reply = Get.find<VideoReplyController>(tag: controller.heroTag);
    if (reply.loadingState.value is Loading) unawaited(reply.queryData());
    for (var i = 0; i < 80 && reply.loadingState.value is! Success; i++) {
      await Future.delayed(const Duration(milliseconds: 250));
    }
    final state = reply.loadingState.value;
    if (state is! Success<List<ReplyInfo>?>) return {'error': '$state'};
    final list = state.response ?? const [];
    final translator = reply.translator;
    final clock = Stopwatch()..start();
    translator.toggle(list);
    final total = translator.total.value;
    while (translator.done.value < translator.total.value &&
        clock.elapsed < const Duration(minutes: 3)) {
      await Future.delayed(const Duration(milliseconds: 250));
    }
    final pairs = [
      for (final r in list)
        if (translator.contentFor(r) case final t?)
          {'from': r.content.message, 'to': t.message},
    ];
    final failedList = [
      for (final r in list)
        if (translator.failedFor(r)) r,
      for (final r in list)
        for (final c in r.replies)
          if (translator.failedFor(c)) c,
    ];
    final failed = failedList.length;
    // what failed, and what the model makes of it now, to see why
    final failedDetail = <Map<String, Object?>>[];
    for (final r in failedList.take(5)) {
      final protected = CommentTranslator.protect(r.content);
      final reply = await TranslationService.to.translateText(
        protected.text,
        into: TextLanguage.native.first,
      );
      failedDetail.add({
        'source': r.content.message,
        'sent': protected.text,
        'reply': reply,
        'restored': reply == null ? null : protected.restore(reply),
      });
    }
    // leave it off, as a viewer would find it
    translator.toggle(const []);
    return {
      'native': TextLanguage.native,
      'loaded': list.length,
      'toTranslate': total,
      'translated': pairs.length,
      'failed': failed,
      'failedDetail': failedDetail,
      'ms': clock.elapsedMilliseconds,
      'samples': pairs.take(6).toList(),
    };
  }

  /// [_commentsProbe] for a YouTube page: what language the comments are
  /// in, by [TextLanguage], and how they translate.
  static Future<Map<String, Object?>> _ytCommentsProbe(
    YtVideoController controller,
  ) async {
    controller.ensureCommentsStarted();
    for (var i = 0; i < 80 && controller.comments.isEmpty; i++) {
      await Future.delayed(const Duration(milliseconds: 250));
    }
    final items = controller.comments.toList();
    final languages = <String, int>{};
    for (final c in items) {
      final lang =
          TextLanguage.detect(
            CommentTranslator.protectPlain(c.content).plain,
          ) ??
          'none';
      languages[lang] = (languages[lang] ?? 0) + 1;
    }
    final translator = controller.commentTranslator;
    final clock = Stopwatch()..start();
    translator.toggleTexts(controller.loadedCommentTexts);
    final total = translator.total.value;
    while (translator.done.value < translator.total.value &&
        clock.elapsed < const Duration(minutes: 3)) {
      await Future.delayed(const Duration(milliseconds: 250));
    }
    final pairs = [
      for (final c in items)
        if (translator.textFor(c.commentId) case final t?)
          {'from': c.content, 'to': t},
    ];
    final failed = items
        .where((c) => translator.textFailed(c.commentId))
        .length;
    translator.toggleTexts(const []);
    return {
      'native': TextLanguage.native,
      'loaded': items.length,
      'languages': languages,
      'toTranslate': total,
      'translated': pairs.length,
      'failed': failed,
      'ms': clock.elapsedMilliseconds,
      'samples': pairs.take(6).toList(),
    };
  }

  /// `--dump-urls`: pages report the stream URLs they played.
  static bool debugDumpUrls = false;

  /// Presses [logical] the way a keyboard does: the key message goes to the
  /// focus system (the handler the engine calls), from the focused node up.
  /// A key pressed for [hold] (a tap by default). Held, it repeats as a
  /// keyboard does: after 500 ms, every 33 ms.
  static Future<void> _press(
    LogicalKeyboardKey logical,
    PhysicalKeyboardKey physical, {
    Duration hold = const Duration(milliseconds: 80),
  }) async {
    final handler = ServicesBinding.instance.keyEventManager.keyMessageHandler;
    if (handler == null) return;
    Duration now() =>
        Duration(milliseconds: DateTime.now().millisecondsSinceEpoch);
    final down = DateTime.now();
    handler(
      KeyMessage([
        KeyDownEvent(
          physicalKey: physical,
          logicalKey: logical,
          timeStamp: now(),
        ),
      ], null),
    );
    const repeatAfter = Duration(milliseconds: 500);
    if (hold <= repeatAfter) {
      await Future.delayed(hold);
    } else {
      await Future.delayed(repeatAfter);
      while (DateTime.now().difference(down) < hold) {
        handler(
          KeyMessage([
            KeyRepeatEvent(
              physicalKey: physical,
              logicalKey: logical,
              timeStamp: now(),
            ),
          ], null),
        );
        await Future.delayed(const Duration(milliseconds: 33));
      }
    }
    handler(
      KeyMessage([
        KeyUpEvent(
          physicalKey: physical,
          logicalKey: logical,
          timeStamp: now(),
        ),
      ], null),
    );
  }

  /// Whether the keyboard controls [player]: -> moves playback on, space
  /// pauses it.
  static Future<Map<String, Object?>> _keyProbe(
    PlPlayerController player,
  ) async {
    int? pos() => player.videoPlayerController?.state.position.inMilliseconds;
    final before = pos();
    await _press(LogicalKeyboardKey.arrowRight, PhysicalKeyboardKey.arrowRight);
    await Future.delayed(const Duration(milliseconds: 1500));
    final after = pos();
    final playingBefore = player.videoPlayerController?.state.playing;
    await _press(LogicalKeyboardKey.space, PhysicalKeyboardKey.space);
    await Future.delayed(const Duration(milliseconds: 800));
    final playingAfter = player.videoPlayerController?.state.playing;
    // as it was
    if (playingBefore == true && playingAfter == false) {
      await player.play();
    }
    // -> held while playing: faster while held, the speed back on release,
    // and no seek step on top (user 2026-09-29: does letting go jump?)
    await Future.delayed(const Duration(milliseconds: 800));
    final rateBefore = player.videoPlayerController?.state.rate;
    final holdStart = pos();
    double? rateHeld;
    // what mpv says of the picture meanwhile: a picture that falls behind
    // at the fast speed catches up on release, and looks like a jump
    final native = player.videoPlayerController;
    final samples = <Map<String, Object?>>[];
    final clock = Stopwatch()..start();
    var phase = 'held';
    // every 20 ms by default: a stall on release shorter than a quarter
    // second would not show at a coarser step. `--probe-sample-ms` coarser
    // where reading mpv's properties this often slows playback itself (a
    // Pixel 6 Pro kept up with only 40-94 % of the samples)
    final sampler = Timer.periodic(Duration(milliseconds: probeSampleMs), (_) {
      String? prop(String name) {
        try {
          return native?.getProperty(name);
        } catch (_) {
          return null;
        }
      }

      samples.add({
        'ms': clock.elapsedMilliseconds,
        'phase': phase,
        'pos': pos(),
        'rate': player.videoPlayerController?.state.rate,
        'timePos': prop('time-pos'),
        'framedrop': prop('framedrop'),
        'avsync': prop('avsync'),
        'frameDrops': prop('frame-drop-count'),
        'decoderDrops': prop('decoder-frame-drop-count'),
        'delayedFrames': prop('vo-delayed-frame-count'),
      });
    });
    // the release as the player sees it: when, and mpv's position before
    // the speed changes
    Map<String, Object?>? release;
    PlPlayerController.debugOnRelease = (timePos) =>
        release = {'ms': clock.elapsedMilliseconds, 'timePos': timePos};
    final holding = _press(
      LogicalKeyboardKey.arrowRight,
      PhysicalKeyboardKey.arrowRight,
      hold: const Duration(seconds: 2),
    );
    await Future.delayed(const Duration(milliseconds: 1500));
    rateHeld = player.videoPlayerController?.state.rate;
    await holding;
    phase = 'released';
    final released = pos();
    await Future.delayed(const Duration(milliseconds: 4000));
    sampler.cancel();
    PlPlayerController.debugOnRelease = null;
    final afterRelease = pos();
    final rateAfter = player.videoPlayerController?.state.rate;
    final held = holdStart == null || released == null
        ? null
        : released - holdStart;
    final sinceRelease = released == null || afterRelease == null
        ? null
        : afterRelease - released;
    return {
      'longPress': {
        'playing': player.videoPlayerController?.state.playing,
        'rateBefore': rateBefore,
        'rateHeld': rateHeld,
        'rateAfter': rateAfter,
        // 2 s held: about 0.2 s at the old speed and 1.8 s at the fast one
        'movedWhileHeldMs': held,
        // 1 s of playback, and a seek step if letting go jumped
        'movedInSecondAfterReleaseMs': sinceRelease,
        'jumpedOnRelease': sinceRelease != null && sinceRelease > 3000,
        'seekStepMs': player.fastForBackwardDuration.inMilliseconds,
        'release': release,
        'samples': samples,
      },
      'focus': _focusChainNow().take(3).join(' > '),
      'positionBefore': before,
      'positionAfterArrowRight': after,
      // playback alone moves it 1.5 s; the key, by the seek step on top
      'arrowRightSeeked':
          before != null && after != null && after - before > 3000,
      'playingBefore': playingBefore,
      'playingAfterSpace': playingAfter,
      'spacePaused': playingBefore == true && playingAfter == false,
    };
  }

  static List<String> _focusChainNow() => [
    for (
      FocusNode? node = FocusManager.instance.primaryFocus;
      node != null;
      node = node.parent
    )
      node.debugLabel ?? '${node.runtimeType}',
  ];

  /// Where focus is after a SmartDialog and after a route dialog open and
  /// close: whether the player still gets the keys.
  static Future<Map<String, Object>> _focusProbe() async {
    final out = <String, Object>{'before': _focusChainNow()};
    SmartDialog.show(
      tag: 'focus-probe',
      builder: (_) => const AlertDialog(content: Text('probe')),
    );
    await Future.delayed(const Duration(milliseconds: 600));
    out['smartDialogOpen'] = _focusChainNow();
    await SmartDialog.dismiss(tag: 'focus-probe');
    await Future.delayed(const Duration(milliseconds: 600));
    out['afterSmartDialog'] = _focusChainNow();
    final context = Get.context;
    if (context != null && context.mounted) {
      unawaited(
        showDialog<void>(
          context: context,
          builder: (_) => const AlertDialog(content: Text('probe')),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 600));
      out['routeDialogOpen'] = _focusChainNow();
      Get.back<void>();
      await Future.delayed(const Duration(milliseconds: 600));
      out['afterRouteDialog'] = _focusChainNow();
    }
    return out;
  }

  /// `--danmaku-probe <BV>`: whether a video page's danmaku follow the
  /// picture (research: TODO 「快进/后退后弹幕清空」 and 「弹幕跟随
  /// isBuffering」).
  ///
  /// - After a seek forward and one back, how many danmaku are on screen
  ///   once playback has landed, and how many of them are already part way
  ///   across. The screen used to be emptied by the seek and filled only as
  ///   new ones came: a few at most, all at the right edge.
  /// - All along (sampled every 20 ms from before the page opens), whether
  ///   the danmaku were moving while mpv said "playing" but was buffering —
  ///   the first frame not yet in, or a seek into what was not downloaded.
  ///
  /// `--no-refill` and `--no-buffer-follow` turn each fix off, for the
  /// reverse checks: the matching assertion has to fail.
  static Future<Map<String, dynamic>> _danmakuProbe(
    String bv, {
    required int seekTo,
  }) async {
    PlPlayerController? player;
    // how wide the danmaku's view is: what "on screen" is measured against
    double viewWidth() {
      final screen = _findElement((e) => e.widget is DanmakuScreen)?.widget;
      return screen is DanmakuScreen ? screen.size.width : 0;
    }

    // on screen now: scrolling ones painted and inside the view, static ones
    ({int scroll, int fixed, int partWay}) onScreen() {
      final ctr = player?.danmakuController;
      if (ctr == null) return (scroll: 0, fixed: 0, partWay: 0);
      final width = viewWidth();
      var scroll = 0;
      var partWay = 0;
      for (final track in ctr.scrollDanmaku) {
        for (final item in track) {
          if (item.expired || item.drawTick == null) continue;
          if (item.xPosition + item.width <= 0 || item.xPosition >= width) {
            continue;
          }
          scroll++;
          // left of the middle: on screen for a good while already
          if (item.xPosition < width / 2) partWay++;
        }
      }
      final fixed = ctr.staticDanmaku.nonNulls.length;
      return (scroll: scroll, fixed: fixed, partWay: partWay);
    }

    // the sampler: mpv "playing" but buffering, and the danmaku then
    var samples = 0;
    var playingBuffering = 0;
    var runningWhileBuffering = 0;
    var runningWhilePaused = 0;
    final bufferingLog = <String>[];
    final clock = Stopwatch()..start();
    final sampler = Timer.periodic(const Duration(milliseconds: 20), (_) {
      final p = player;
      final ctr = p?.danmakuController;
      if (p == null || ctr == null) return;
      samples++;
      final playing = p.playerStatus.isPlaying;
      final buffering = p.isBuffering.value;
      if (playing && buffering) {
        playingBuffering++;
        if (ctr.running) runningWhileBuffering++;
        if (bufferingLog.length < 40) {
          bufferingLog.add(
            '${clock.elapsedMilliseconds} ms: running=${ctr.running} '
            'pos=${p.videoPlayerController?.state.position.inMilliseconds}',
          );
        }
      }
      if (!playing &&
          ctr.running &&
          !ctr.scrollDanmaku.every((t) => t.isEmpty)) {
        runningWhilePaused++;
      }
    });

    VideoDetailController? controller;
    final seeks = <Map<String, Object?>>[];
    try {
      final routed = await PiliScheme.routePushFromUrl(
        'https://www.bilibili.com/video/$bv',
      );
      for (var i = 0; i < 100 && controller == null; i++) {
        await Future.delayed(const Duration(milliseconds: 100));
        try {
          controller = Get.find<VideoDetailController>(
            tag: Get.parameters['heroTag'] ?? Get.arguments?['heroTag'],
          );
        } catch (_) {}
      }
      if (controller == null) {
        return {'pass': false, 'routed': routed, 'reason': 'no page'};
      }
      for (var i = 0; i < 30 && !controller.videoState.value; i++) {
        await Future.delayed(const Duration(seconds: 1));
      }
      final p = player = controller.plPlayerController;
      await p.play();

      int position() =>
          p.videoPlayerController?.state.position.inMilliseconds ?? -1;
      // playing, and some danmaku shown
      for (var i = 0; i < 300; i++) {
        final now = onScreen();
        if (position() > 5000 && now.scroll + now.fixed > 0) break;
        await Future.delayed(const Duration(milliseconds: 100));
      }
      final before = onScreen();

      Future<Map<String, Object?>> seekAndCount(int seconds) async {
        final target = seconds * 1000;
        final from = position();
        final sw = Stopwatch()..start();
        await p.seekTo(Duration(seconds: seconds));
        // landed: playing from there (mpv reports the target at once, before
        // it has anything to show), not buffering
        var landedMs = -1;
        while (sw.elapsed < const Duration(seconds: 30)) {
          final at = position();
          if (at >= target + 300 &&
              at <= target + 4000 &&
              p.playerStatus.isPlaying &&
              !p.isBuffering.value) {
            landedMs = sw.elapsedMilliseconds;
            break;
          }
          await Future.delayed(const Duration(milliseconds: 10));
        }
        // a few frames: the refilled ones are placed after their first
        await Future.delayed(const Duration(milliseconds: 250));
        final after = onScreen();
        final record = {
          'from': from,
          'to': target,
          'landedAfterMs': landedMs,
          'positionAtCount': position(),
          'onScreenScroll': after.scroll,
          'onScreenFixed': after.fixed,
          'partWay': after.partWay,
          'refill': PlDanmaku.debugLastRefill == null
              ? null
              : {
                  'alive': PlDanmaku.debugLastRefill!.alive,
                  'placed': PlDanmaku.debugLastRefill!.placed,
                  'ms': PlDanmaku.debugLastRefill!.micros / 1000,
                },
        };
        PlDanmaku.debugLastRefill = null;
        // settle before the next one: danmaku seen again
        await Future.delayed(const Duration(seconds: 3));
        record['onScreenAfter3s'] = onScreen().scroll + onScreen().fixed;
        return record;
      }

      seeks
        ..add(await seekAndCount(seekTo))
        ..add(await seekAndCount(seekTo - 60))
        // far ahead: nothing of it downloaded, so mpv buffers there
        ..add(
          await seekAndCount(
            math.max(seekTo + 60, p.duration.value * 3 ~/ 4),
          ),
        );
      // what plain playback keeps on screen, for comparison: longer than a
      // danmaku lives, so nothing refilled is left
      await Future.delayed(
        Duration(
          milliseconds:
              (p.danmakuController?.option.durationInMilliseconds ?? 10000)
                  .round() +
              1000,
        ),
      );
      final steady = onScreen();

      final landedAll = seeks.every((s) => (s['landedAfterMs'] as int) >= 0);
      final minOnScreen = seeks
          .map(
            (s) => (s['onScreenScroll'] as int) + (s['onScreenFixed'] as int),
          )
          .reduce(math.min);
      final minPartWay = seeks.map((s) => s['partWay'] as int).reduce(math.min);
      final refilled = minOnScreen >= 8 && minPartWay >= 3;
      final followed = playingBuffering > 0 && runningWhileBuffering == 0;
      return {
        'pass': landedAll && refilled && followed,
        'refill': PlDanmaku.debugRefill,
        'followBuffering': PlDanmaku.debugFollowBuffering,
        'routed': routed,
        'duration': p.duration.value,
        'danmakuLoaded': PlDanmakuController.lastLoadedCount,
        // the first segment asked for directly: whether danmaku come at all
        'segment1': switch (await DmGrpc.dmSegMobile(
          cid: controller.cid.value,
          segmentIndex: 1,
        )) {
          Success(:final response) => '${response.elems.length} danmaku',
          final other => '$other',
        },
        'trackCount': p.danmakuController?.trackCount,
        'viewWidth': viewWidth(),
        'option': {
          'duration': p.danmakuController?.option.duration,
          'staticDuration': p.danmakuController?.option.staticDuration,
          'fixedVelocity': p.danmakuController?.option.scrollFixedVelocity,
          'massive': p.danmakuController?.option.massiveMode,
        },
        'beforeSeek': {
          'scroll': before.scroll,
          'fixed': before.fixed,
          'partWay': before.partWay,
        },
        'seeks': seeks,
        'steadyOnScreen': steady.scroll + steady.fixed,
        'landedAll': landedAll,
        'minOnScreenAfterSeek': minOnScreen,
        'minPartWayAfterSeek': minPartWay,
        'refilled': refilled,
        'samples': samples,
        'playingBufferingSamples': playingBuffering,
        'runningWhileBuffering': runningWhileBuffering,
        'runningWhilePaused': runningWhilePaused,
        'followedBuffering': followed,
        'bufferingLog': bufferingLog,
      };
    } finally {
      sampler.cancel();
      if (controller != null) {
        Get.back<void>();
        await Future.delayed(const Duration(seconds: 2));
      }
    }
  }

  static double? _rate;
  static int _rateAt = 5;
  static int? _playAt;
  static int? _pauseAt;
  static var _jumps = <(int, int)>[];

  /// `--frame-probe S`: from S s on, 10 s of the frames the page drew (the
  /// danmaku moving over the video): their intervals, build and raster
  /// times, and the refresh rate Flutter reads for the display.
  static int? _frameProbeAt;

  /// `--fullscreen-at S`: the fullscreen button pressed S s in.
  static int? _fullScreenAt;
  static Map<String, Object?>? _frames;

  static Future<void> _probeFrames() async {
    final timings = <ui.FrameTiming>[];
    void collect(List<ui.FrameTiming> t) => timings.addAll(t);
    SchedulerBinding.instance.addTimingsCallback(collect);
    ScrollDanmakuPainter.traceAnew();
    // frames are drawn only when something asks: the danmaku ticker does
    await Future.delayed(const Duration(seconds: 10));
    SchedulerBinding.instance.removeTimingsCallback(collect);
    // one danmaku's steps, in physical pixels: as computed, and as drawn —
    // the old paint (nearest) drew each at the whole pixel nearest to it
    final pairs = ScrollDanmakuPainter.debugTrace ?? const <double>[];
    ScrollDanmakuPainter.debugTrace = null;
    final xs = [for (var i = 0; i + 1 < pairs.length; i += 2) pairs[i]];
    final ticks = [for (var i = 1; i < pairs.length; i += 2) pairs[i]];
    final tickGaps = [
      for (var i = 1; i < ticks.length; i++)
        (ticks[i] - ticks[i - 1]).toStringAsFixed(2),
    ];
    final dpr = ui.PlatformDispatcher.instance.views.first.devicePixelRatio;
    final computed = [
      for (var i = 1; i < xs.length; i++) (xs[i - 1] - xs[i]) * dpr,
    ];
    final drawn = BaseDanmakuPainter.debugLegacyMotion
        ? [
            for (var i = 1; i < xs.length; i++)
              ((xs[i - 1] * dpr).round() - (xs[i] * dpr).round()).toDouble(),
          ]
        : computed;
    Map<String, Object> stepStats(List<double> v) {
      if (v.isEmpty) return {'n': 0};
      final mean = v.reduce((a, b) => a + b) / v.length;
      final sd = math.sqrt(
        v.map((x) => (x - mean) * (x - mean)).reduce((a, b) => a + b) /
            v.length,
      );
      final counts = <String, int>{};
      for (final x in v) {
        final k = ((x * 2).round() / 2).toString();
        counts[k] = (counts[k] ?? 0) + 1;
      }
      return {
        'n': v.length,
        'mean': mean.toStringAsFixed(3),
        'sd': sd.toStringAsFixed(3),
        'sdOfMean': (sd / mean).toStringAsFixed(3),
        'byHalfPixel': counts,
        'first': v.take(24).map((x) => x.toStringAsFixed(2)).toList(),
      };
    }

    final vsync = [
      for (final t in timings)
        t.timestampInMicroseconds(ui.FramePhase.vsyncStart),
    ]..sort();
    final gaps = [
      for (var i = 1; i < vsync.length; i++) (vsync[i] - vsync[i - 1]) / 1000,
    ];
    List<double> sorted(Iterable<double> v) => v.toList()..sort();
    double pct(List<double> v, double q) =>
        v.isEmpty ? 0 : v[((v.length - 1) * q).round()];
    final build = sorted(
      timings.map((t) => t.buildDuration.inMicroseconds / 1000),
    );
    final raster = sorted(
      timings.map((t) => t.rasterDuration.inMicroseconds / 1000),
    );
    final g = sorted(gaps);
    final histogram = <String, int>{};
    for (final d in gaps) {
      final key = d < 7
          ? '<7'
          : d < 10
          ? '7-10'
          : d < 14
          ? '10-14'
          : d < 19
          ? '14-19'
          : d < 26
          ? '19-26'
          : d < 40
          ? '26-40'
          : '40+';
      histogram[key] = (histogram[key] ?? 0) + 1;
    }
    _frames = {
      'legacyMotion': BaseDanmakuPainter.debugLegacyMotion,
      'stepComputed': stepStats(computed),
      'stepDrawn': stepStats(drawn),
      'tickGapsMs': tickGaps.take(60).toList(),
      'frames': timings.length,
      'fps': (timings.length / 10).toStringAsFixed(1),
      'refreshRates': [
        for (final d in ui.PlatformDispatcher.instance.displays) d.refreshRate,
      ],
      'viewRefresh':
          ui.PlatformDispatcher.instance.views.first.display.refreshRate,
      'intervalMs': {
        'p10': pct(g, 0.1),
        'p50': pct(g, 0.5),
        'p90': pct(g, 0.9),
        'p99': pct(g, 0.99),
      },
      'intervalHistogram': histogram,
      'buildMs': {
        'p50': pct(build, 0.5),
        'p90': pct(build, 0.9),
        'max': build.isEmpty ? 0 : build.last,
      },
      'rasterMs': {
        'p50': pct(raster, 0.5),
        'p90': pct(raster, 0.9),
        'max': raster.isEmpty ? 0 : raster.last,
      },
    };
  }

  /// `--switch-at 8:reopen,16:cdn,24:quality,32:pause+cdn`: at each second,
  /// the same video opened again — a retry, the next host, another quality,
  /// paused first with `pause+` — with the video's area looked at every few
  /// frames for the 9 s after it: the share of it that is black (user
  /// 2026-10-17: 「只要之前有画面就要显示不出现任何黑屏」).
  static List<(int, String)> _switches = const [];

  /// `--switch-watch-ms N`: how long after a switch the area is looked at
  /// (9 s by default) — longer, to see past a picture let go late.
  static int _switchWatchMs = 9000;
  static final _blackProbe = <String, Object?>{};

  /// Where the video's texture was last seen, physical pixels: while a
  /// source opens there is none to find.
  static Rect? _videoRect;

  static Rect? _findVideo() {
    final root = WidgetsBinding.instance.renderViews.first;
    TextureBox? found;
    void visit(RenderObject o) {
      if (found != null) return;
      if (o is TextureBox) {
        found = o;
        return;
      }
      o.visitChildren(visit);
    }

    visit(root);
    final box = found;
    if (box == null || !box.hasSize || !box.attached) return null;
    final dpr = root.flutterView.devicePixelRatio;
    // through the FittedBox's scale: the box's own size is the video's
    final shown = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    final rect = Rect.fromLTRB(
      shown.left * dpr,
      shown.top * dpr,
      shown.right * dpr,
      shown.bottom * dpr,
    );
    return rect.intersect(Offset.zero & root.flutterView.physicalSize);
  }

  /// The share of the video's area drawn black now (a grid of 32×18).
  static Future<double?> _blackShare({PlPlayerController? player}) async {
    // a release build (a phone's, from CI) has no root layer to read: what
    // the player's own view captures for a held picture instead
    if (WidgetsBinding.instance.renderViews.first.debugLayer == null) {
      return _capturedBlackShare(player);
    }
    final rect = _findVideo() ?? _videoRect;
    if (rect == null || rect.isEmpty) return null;
    _videoRect = rect;
    final view = WidgetsBinding.instance.renderViews.first;
    final layer = view.debugLayer! as OffsetLayer;
    final image = await layer.toImage(
      Offset.zero & view.flutterView.physicalSize,
    );
    try {
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      final inner = rect.deflate(rect.shortestSide * 0.05);
      var dark = 0, all = 0;
      for (var i = 0; i < 32; i++) {
        for (var j = 0; j < 18; j++) {
          final x = (inner.left + inner.width * (i + 0.5) / 32).floor();
          final y = (inner.top + inner.height * (j + 0.5) / 18).floor();
          if (x < 0 || y < 0 || x >= image.width || y >= image.height) {
            continue;
          }
          final o = (y * image.width + x) * 4;
          final sum =
              data.getUint8(o) + data.getUint8(o + 1) + data.getUint8(o + 2);
          all++;
          if (sum < 12) dark++;
        }
      }
      return all == 0 ? null : dark / all;
    } finally {
      image.dispose();
    }
  }

  /// The share of pure black in the middle of the video's area as
  /// [player]'s view captures it (PlPlayerController.captureVideo, the
  /// same capture a held picture is made from): whether the platform's
  /// video texture can be read back at all. With `--shots`, the capture is
  /// written as `capture_<n>.png`.
  static Future<double?> _capturedBlackShare(PlPlayerController? player) async {
    final image = await player?.captureVideo?.call();
    if (image == null) return null;
    try {
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      if (_shots case final dir? when _captures < 6) {
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File(path.join(dir, 'capture_${_captures++}.png'));
        await file.parent.create(recursive: true);
        await file.writeAsBytes(png!.buffer.asUint8List());
      }
      // the middle: bars above and below a wide video are black anyway
      final inner = Rect.fromLTWH(
        image.width * 0.2,
        image.height * 0.2,
        image.width * 0.6,
        image.height * 0.6,
      );
      var dark = 0, all = 0;
      for (var i = 0; i < 32; i++) {
        for (var j = 0; j < 18; j++) {
          final x = (inner.left + inner.width * (i + 0.5) / 32).floor();
          final y = (inner.top + inner.height * (j + 0.5) / 18).floor();
          final o = (y * image.width + x) * 4;
          final sum =
              data.getUint8(o) + data.getUint8(o + 1) + data.getUint8(o + 2);
          all++;
          if (sum < 12) dark++;
        }
      }
      return dark / all;
    } finally {
      image.dispose();
    }
  }

  static int _captures = 0;

  /// One `--switch-at` switch on [page], watched. `shot` and `tabN` (the
  /// page's tab N) only take a picture of the page, with `--shots`.
  static Future<void> _switchWatched(
    VideoDetailController page,
    int at,
    String kind,
  ) async {
    if (kind == 'shot') {
      await _shot('page_$at');
      return;
    }
    if (kind.startsWith('tab')) {
      WpRead.tabsOf(page).animateTo(int.tryParse(kind.substring(3)) ?? 0);
      await Future.delayed(const Duration(seconds: 3));
      await _shot('page_${at}_$kind');
      return;
    }
    final player = page.plPlayerController;
    final clock = Stopwatch()..start();
    await _shot('switch_${at}_before');
    final before = await _blackShare(player: player);
    if (kind.startsWith('pause+')) {
      await player.pause();
      await Future.delayed(const Duration(seconds: 2));
    }
    final what = kind.replaceFirst('pause+', '');
    EventLog.add('selftest', 'switch $kind (black before: $before)');
    final started = clock.elapsedMilliseconds;
    switch (what) {
      case 'reopen':
        unawaited(player.refreshPlayer());
      case 'cdn':
        page.switchToNextCdn();
      case 'handover':
        unawaited(player.debugReplaceSlow());
      case 'quality':
        final all = page.data.dash!.video!.availableVideoQualities.toList()
          ..sort();
        final now = page.currentVideoQa.value?.code;
        final lower = all.where((q) => now != null && q < now).toList();
        final to = lower.isNotEmpty
            ? lower.last
            : all.firstWhere((q) => q != now, orElse: () => all.first);
        page
          ..currentVideoQa.value = VideoQuality.fromCode(to)
          ..updatePlayer();
    }
    final samples = <String>[];
    var worst = 0.0;
    var heldShot = false;
    while (clock.elapsedMilliseconds - started < _switchWatchMs) {
      // with `--shots`: the held picture, to lay over the one before
      if (!heldShot && player.heldPicture.value != null) {
        heldShot = true;
        await _shot('switch_${at}_held');
      }
      final share = await _blackShare(player: player);
      final t = clock.elapsedMilliseconds - started;
      final held = player.heldPicture.value != null;
      samples.add('$t:${share?.toStringAsFixed(2)}${held ? 'H' : ''}');
      if (share != null && share > worst) worst = share;
      await Future.delayed(const Duration(milliseconds: 30));
    }
    _blackProbe['$at:$kind'] = {
      'blackBefore': before,
      'worstBlack': worst,
      'samples': samples,
    };
  }

  static Future<Map<String, dynamic>> _openBili(
    String url,
    int holdSeconds, {
    bool keepPage = false,
    bool recovery = true,
    int sampleMs = 2000,
    int sampleSeconds = 50,
    int? seekTo,
    int seekAfterMs = 0,
    bool dumpUrls = false,
    bool noHostSwitch = false,
  }) async {
    // the control for a recovery: what the viewer got before it existed.
    // Set before the page opens: the cut shows within its first seconds
    PlPlayerController.debugDisableRecovery = !recovery;
    VideoDetailController.debugNoHostSwitch = noHostSwitch;
    // a seek made the way the progress bar makes it, [seekAfterMs] after
    // the link is opened: early enough and it lands while the page is
    // still loading its source
    final seekLog = <String>[];
    if (seekTo != null) {
      final opened = DateTime.now();
      unawaited(() async {
        await Future.delayed(Duration(milliseconds: seekAfterMs));
        VideoDetailController? page;
        while (page == null &&
            DateTime.now().difference(opened).inSeconds < 20) {
          try {
            page = Get.find<VideoDetailController>(
              tag: Get.parameters['heroTag'] ?? Get.arguments?['heroTag'],
            );
          } catch (_) {
            await Future.delayed(const Duration(milliseconds: 20));
          }
        }
        final player = page?.plPlayerController;
        seekLog.add(
          'at ${DateTime.now().difference(opened).inMilliseconds} ms: '
          'status=${player?.dataStatus.value.name} '
          'processing=${player?.processing} '
          'position=${player?.videoPlayerController?.state.position}',
        );
        await player?.seekTo(Duration(seconds: seekTo), isSeek: false);
      }());
    }
    final routed = await PiliScheme.routePushFromUrl(url);
    await Future.delayed(const Duration(seconds: 5));

    VideoDetailController? controller;
    try {
      controller = Get.find<VideoDetailController>(
        tag: Get.parameters['heroTag'] ?? Get.arguments?['heroTag'],
      );
    } catch (_) {
      // fall back to whatever instance is registered
      try {
        controller = Get.find<VideoDetailController>();
      } catch (_) {}
    }
    if (controller == null) {
      return {
        'pass': false,
        'routed': routed,
        'reason': 'no VideoDetailController — the page never opened',
        'route': Get.currentRoute,
      };
    }

    // wait for the play URL to resolve
    for (var i = 0; i < holdSeconds && !controller.videoState.value; i++) {
      await Future.delayed(const Duration(seconds: 1));
    }

    final urlData = controller.data;
    final player = controller.plPlayerController;
    // mpv's own account of what it is doing. Everything measured so far says
    // the stream is complete and decodable, so the reason it stops has to be
    // asked of the thing that stops.
    final log = <String>[];
    final logSub = player.videoPlayerController?.stream.log.listen((e) {
      if (log.length < 60) log.add('${e.level}/${e.prefix}: ${e.text}');
    });
    final completedSub = player.videoPlayerController?.stream.completed.listen(
      (done) => log.add('== completed=$done'),
    );
    // the page starts playback itself: autoplay is on (_autoplayRefusal).
    // Pressing play here, as the test once did with it off, came before
    // the player had a source (DEV_LOG 2026-10-27)
    // `--rate 3 --rate-at 10`: the speed changed while playing, as a viewer
    // changes it
    if (_rate case final rate?) {
      unawaited(() async {
        await Future.delayed(Duration(seconds: _rateAt));
        EventLog.add('selftest', 'speed to ${rate}x');
        await player.setPlaybackSpeed(rate);
      }());
    }
    // `--pause-at 5`: pause pressed, as a viewer presses it (with
    // `--play-at`: what a stream cut short meanwhile does to a paused video)
    if (_fullScreenAt case final at?) {
      unawaited(() async {
        await Future.delayed(Duration(seconds: at));
        EventLog.add('selftest', 'fullscreen pressed');
        await player.triggerFullScreen(status: true);
      }());
    }
    if (_frameProbeAt case final at?) {
      unawaited(() async {
        await Future.delayed(Duration(seconds: at));
        await _probeFrames();
      }());
    }
    for (final (at, by) in _jumps) {
      unawaited(() async {
        await Future.delayed(Duration(seconds: at));
        final from = player.position.value;
        final total = player.duration.value;
        final to = total > 20 ? math.min(from + by, total - 15) : from + by;
        EventLog.add('selftest', 'jump +$by s: $from s -> $to s');
        await player.seekTo(Duration(seconds: to), isSeek: false);
      }());
    }
    if (_pauseAt case final at?) {
      unawaited(() async {
        await Future.delayed(Duration(seconds: at));
        EventLog.add('selftest', 'pause pressed');
        await player.pause();
      }());
    }
    for (final (at, kind) in _switches) {
      final page = controller;
      unawaited(() async {
        await Future.delayed(Duration(seconds: at));
        await _switchWatched(page, at, kind);
      }());
    }
    // `--play-at 32`: play pressed, as a viewer presses it (after a sleep
    // posted to the window from outside: PlPlayerController.beforeSleep)
    if (_playAt case final at?) {
      unawaited(() async {
        await Future.delayed(Duration(seconds: at));
        EventLog.add('selftest', 'play pressed');
        await player.play();
      }());
    }
    // Watched for a fixed stretch and sampled, rather than stopped at the
    // first sign of movement. The reported symptom is a stall a few seconds
    // in, and 1.5s of progress is indistinguishable from that — the earlier
    // version of this loop returned exactly when the fault was starting.
    final timeline = <int>[];
    final hosts = <String>[];
    // the end of what arrived: a track cut off leaves the playhead running
    // past it (see PlPlayerController._watchForDryTrack)
    final cacheEnds = <String>[];
    final states = <String>[];
    // 50 s whatever the interval: a finer one shows how the playhead moves
    // in the first seconds (a jump back to the start before a resume)
    // when each sample was really taken: the interval asked for is not what
    // passes between two samples, and a playhead compared against it showed
    // a jump that was only a late sample
    final sampledAt = <int>[];
    final clock = Stopwatch()..start();
    for (var i = 0; i < sampleSeconds * 1000 ~/ sampleMs; i++) {
      await Future.delayed(Duration(milliseconds: sampleMs));
      sampledAt.add(clock.elapsedMilliseconds);
      timeline.add(
        player.videoPlayerController?.state.position.inMilliseconds ?? -1,
      );
      if (player.videoPlayerController case final NativePlayer mpv) {
        cacheEnds.add(mpv.getProperty('demuxer-cache-time'));
        states.add(
          'pause=${mpv.getProperty('pause')} '
          'cache=${mpv.getProperty('paused-for-cache')} '
          'status=${player.playerStatus.value.name} '
          // what the viewer sees, not what mpv reads while a source opens
          'shown=${player.position.value} '
          'buffering=${player.isBuffering.value} vid=${mpv.getProperty('vid')} '
          'apts=${mpv.getProperty('audio-pts')} tpos=${mpv.getProperty('time-pos')} '
          // the picture: whether frames still come
          'vpts=${mpv.getProperty('video-pts')} '
          'vfps=${mpv.getProperty('estimated-vf-fps')} '
          'vw=${mpv.getProperty('video-params/w')} '
          'drops=${mpv.getProperty('frame-drop-count')} '
          'epoch=${player.videoControllerEpoch.value} '
          'gate=${controller.asrPending.value} '
          // a second player during a handover: what it costs
          'rss=${ProcessInfo.currentRss >> 20} '
          'speed=${mpv.getProperty('cache-speed')} '
          'ahead=${mpv.getProperty('demuxer-cache-duration')} '
          'qa=${controller.currentVideoQa.value?.code}',
        );
      }
      final host = Uri.tryParse(controller.videoUrl ?? '')?.host;
      if (host != null && (hosts.isEmpty || hosts.last != host)) {
        hosts.add(host);
      }
    }
    final buffer = player.videoPlayerController?.state.buffer.inMilliseconds;
    final last = player.videoPlayerController?.state.position;
    // real playback moves roughly with the clock; a stall does not
    final played = timeline.length >= 2 && timeline.last >= 15000;

    // what mpv is actually doing with it: a stream that "plays" while
    // software-decoding AV1 with no cache is a stream that stutters, and
    // position alone cannot tell that apart from healthy playback
    Map<String, Object?> health = const {};
    if (player.videoPlayerController case final NativePlayer mpv) {
      health = {
        for (final name in const [
          'hwdec-current',
          'video-codec',
          'video-format',
          'demuxer-cache-duration',
          'cache-speed',
          'paused-for-cache',
          'frame-drop-count',
          'decoder-frame-drop-count',
          'estimated-vf-fps',
          'container-fps',
          'video-bitrate',
        ])
          name: mpv.getProperty(name),
      };
    }

    // Which host is being read from, and how the alternatives compare.
    // A stream that arrives at 2 KB/s is not a decode problem and not a
    // quality problem; it is a route problem, and the app has other routes.
    final videoItem = controller.firstVideo;
    final urls = <String>[
      ?videoItem.baseUrl,
      ...?videoItem.backupUrl,
    ];
    final cdnSpeeds = <Map<String, Object?>>[];
    for (final candidate in VideoUtils.cdnCandidates(urls).take(4)) {
      cdnSpeeds.add(await _timeRange(candidate));
    }
    // The audio stream is the one mpv says dies at 11668 bytes. Fetched here
    // with a Referer and again without one, because a CDN that cuts a
    // connection short is usually answering the headers, not the bytes.
    // Every audio stream on offer, and every CDN host each one has: the
    // question is no longer whether one is broken but whether another works,
    // because that decides whether the fix is picking a different quality or
    // a different route.
    final audioMatrix = <Map<String, Object?>>[];
    for (final item in controller.data.dash?.audio ?? const []) {
      final hosts = VideoUtils.cdnCandidates([
        ?item.baseUrl,
        ...?item.backupUrl,
      ]);
      for (final host in hosts.take(3)) {
        final probe = await _timeRange(host, wanted: 256 << 10);
        audioMatrix.add({'id': item.id, 'codecs': item.codecs, ...probe});
      }
    }

    final audioProbe = <String, Object?>{
      'withReferer': await _timeRange(controller.audioUrl ?? '', referer: true),
      'withoutReferer': await _timeRange(
        controller.audioUrl ?? '',
        referer: false,
      ),
      'fullGetNoRange': await _timeRange(
        controller.audioUrl ?? '',
        referer: true,
        useRange: false,
      ),
    };

    // Reported: plays to ~5s, pauses, and resuming starts from the
    // beginning — which is what mpv does at end of file. So the question is
    // how long each track actually is, measured by opening each one on its
    // own rather than trusting the API's timeLength.
    final trackDurations = <String, Object?>{
      'apiTimeLengthMs': controller.data.timeLength,
      'video': await _urlDuration(controller.videoUrl),
      'audio': await _urlDuration(controller.audioUrl),
    };
    // and the same quality in every codec it is offered in, because a
    // duration mpv cannot read may be a property of one encode rather than
    // of the video
    final byCodec = <Map<String, Object?>>[];
    final currentId = controller.currentVideoQa.value?.code;
    for (final item in controller.data.dash?.video ?? const []) {
      if (item.id != currentId) continue;
      final measured = await _urlDuration(item.baseUrl);
      byCodec.add({
        'codecs': item.codecs,
        'id': item.id,
        ...measured,
      });
    }
    trackDurations['byCodec'] = byCodec;
    // How many bytes the CDN will actually serve, against how many a full
    // 20 minutes at this bitrate would need. A short file is a preview, not
    // a decoding problem — and a preview is what an account-less request
    // gets for some videos.
    final chosen = controller.firstVideo;
    trackDurations['videoBytes'] = await _totalBytes(controller.videoUrl);
    trackDurations['audioBytes'] = await _totalBytes(controller.audioUrl);
    trackDurations['videoBandwidth'] = chosen.bandWidth;
    if (chosen.bandWidth case final bw? when bw > 0) {
      trackDurations['expectedBytesForFullLength'] =
          (bw / 8 * (controller.data.timeLength ?? 0) / 1000).round();
    }

    final qa = controller.currentVideoQa.value;
    final dash = controller.data.dash;
    // every reading of the page, at the end (lib/utils/self_test_watch.dart)
    final end = WpRead.read(controller.heroTag);
    final result = {
      'pass': played,
      // the hold was sampled and the page read at the end: measured as
      // the endpoint is (a page that no longer validates is not)
      'measured': end['measured'] == true,
      'end': end,
      'routed': routed,
      'route': Get.currentRoute,
      'bvid': controller.bvid,
      'cid': controller.cid.value,
      // did the API answer at all, and with what
      'urlDash': urlData.dash != null,
      'videoState': controller.videoState.value,
      'isUgc': controller.isUgc,
      'currentQa': qa?.desc,
      'currentQaCode': qa?.code,
      'decodeFormat': controller.currentDecodeFormats.description,
      'availableQa': dash?.video
          ?.map((e) => '${e.id} ${e.codecs ?? ''}')
          .toList(),
      'videoStreams': dash?.video?.length ?? 0,
      'audioStreams': dash?.audio?.length ?? 0,
      'hasDurl': controller.data.durl?.isNotEmpty == true,
      'videoUrlSet': controller.videoUrl?.isNotEmpty == true,
      'audioUrlSet': controller.audioUrl?.isNotEmpty == true,
      // and what the player made of it
      'played': played,
      'positionTimeline': timeline,
      'hostTimeline': hosts,
      // where focus is left after a dialog of each kind opens and closes
      if (debugFocusProbe) 'focusAfterDialogs': await _focusProbe(),
      if (debugFocusProbe) 'keys': await _keyProbe(player),
      if (debugCommentsProbe) 'comments': await _commentsProbe(controller),
      // where the keyboard goes: a key the player is to act on has to reach
      // PlayerFocus, from the focused node up
      'focusChain': [
        for (
          FocusNode? node = FocusManager.instance.primaryFocus;
          node != null;
          node = node.parent
        )
          '${node.debugLabel ?? node.runtimeType}'
              '${node.context?.widget.runtimeType == null ? '' : ' <${node.context!.widget.runtimeType}>'}',
      ],
      'cacheEndTimeline': cacheEnds,
      'sampledAtMs': sampledAt,
      // the URLs themselves, for probing the same streams outside the app
      // (they carry a signature, and expire)
      if (dumpUrls) ...{
        'videoUrlFull': controller.videoUrl,
        // every host's address of the playing file: whether the path names
        // the file whatever the host (what a store of its pieces keys by)
        'candidateUrls': VideoUtils.cdnCandidates(
          controller.firstVideo.playUrls,
        ),
        'audioUrlFull': controller.audioUrl,
      },
      'seekLog': seekLog,
      'switchProbe': _blackProbe,
      'frameProbe': _frames,
      'stateTimeline': states,
      'videoFile': Uri.tryParse(controller.videoUrl ?? '')?.pathSegments.last,
      'buffer': buffer,
      'position': last?.inMilliseconds,
      'playerDuration':
          player.videoPlayerController?.state.duration.inMilliseconds,
      'playerLog': player.videoPlayerController?.state.buffering,
      'timeLength': controller.data.timeLength,
      'health': health,
      'playingHost': Uri.tryParse(controller.videoUrl ?? '')?.host,
      'cdnSpeeds': cdnSpeeds,
      'fetchStats': PlPlayerController.fetchStats.toString(),
      'audioProbe': audioProbe,
      'audioMatrix': audioMatrix,
      'trackDurations': trackDurations,
      'playRepeat': player.playRepeat.toString(),
    };
    await logSub?.cancel();
    await completedSub?.cancel();
    result['mpvLog'] = log;
    // left open for `--wp-read` after it, closed otherwise as before
    if (!keepPage) {
      Get.back();
      await Future.delayed(const Duration(seconds: 1));
    }
    return result;
  }

  /// The size the CDN reports for [url], read from a one-byte ranged GET.
  static Future<Object?> _totalBytes(String? url) async {
    if (url == null || url.isEmpty) return null;
    final client = HttpClient()..idleTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(Uri.parse(url))
        ..headers.set(HttpHeaders.rangeHeader, 'bytes=0-0')
        ..headers.set(HttpHeaders.refererHeader, 'https://www.bilibili.com')
        ..headers.set(HttpHeaders.userAgentHeader, 'Mozilla/5.0');
      final response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      final range = response.headers.value(HttpHeaders.contentRangeHeader);
      await response.drain<void>();
      // 'bytes 0-0/12345678'
      final total = range?.split('/').lastOrNull;
      return int.tryParse(total ?? '') ??
          range ??
          'HTTP ${response.statusCode}';
    } catch (e) {
      return '$e';
    } finally {
      client.close(force: true);
    }
  }

  /// Opens one URL on its own and reports the duration it claims.
  ///
  /// The player is fed two tracks; if either is shorter than the video,
  /// playback ends there. That is invisible while they are combined.
  static Future<Map<String, Object?>> _urlDuration(String? url) async {
    if (url == null || url.isEmpty) return {'url': null};
    final player = await Player.create();
    try {
      // the 设置代理 setting, as the player has it (AppProxy.mpvFor)
      await player.open(
        Media(url, extras: {'http-proxy': AppProxy.mpvFor(url)}),
        play: false,
      );
      for (var i = 0; i < 24; i++) {
        await Future.delayed(const Duration(milliseconds: 500));
        if (player.state.duration > Duration.zero) break;
      }
      return {
        'host': Uri.tryParse(url)?.host,
        'durationMs': player.state.duration.inMilliseconds,
        'videoTracks': player.state.tracks.video.length,
        'audioTracks': player.state.tracks.audio.length,
      };
    } catch (e) {
      return {'host': Uri.tryParse(url)?.host, 'error': '$e'};
    } finally {
      await player.dispose();
    }
  }

  /// Fetches the first 2 MB of [url] and reports how fast it came.
  ///
  /// The same shape mpv uses — a ranged GET — so the number is comparable
  /// to what playback gets, and no bilibili cookies are attached: the CDN
  /// URLs are signed and need none.
  static Future<Map<String, Object?>> _timeRange(
    String url, {
    bool referer = true,
    bool useRange = true,
    int wanted = 2 << 20,
  }) async {
    if (url.isEmpty) return {'error': 'no url'};
    final uri = Uri.parse(url);
    final client = HttpClient()..idleTimeout = const Duration(seconds: 10);
    final started = DateTime.now();
    var received = 0;
    String? error;
    try {
      final request = await client.getUrl(uri);
      if (useRange) {
        request.headers.set(HttpHeaders.rangeHeader, 'bytes=0-${wanted - 1}');
      }
      if (referer) {
        request.headers
          ..set(HttpHeaders.refererHeader, 'https://www.bilibili.com')
          ..set(HttpHeaders.userAgentHeader, 'Mozilla/5.0');
      }
      final response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      if (response.statusCode >= 400) {
        error = 'HTTP ${response.statusCode}';
        await response.drain<void>();
      } else {
        await for (final chunk in response.timeout(
          const Duration(seconds: 10),
        )) {
          received += chunk.length;
          if (received >= wanted) break;
        }
      }
    } catch (e) {
      error = '$e';
    } finally {
      client.close(force: true);
    }
    final ms = DateTime.now().difference(started).inMilliseconds;
    return {
      'host': uri.host,
      'bytes': received,
      'ms': ms,
      'kbPerSec': ms == 0 ? null : (received / 1024 / (ms / 1000)).round(),
      'error': error,
    };
  }

  /// The writing systems a set of cues is made of, as fractions.
  ///
  /// Hangul says Korean, kana says Japanese, Han alone says Chinese. A
  /// recogniser that picked the wrong language still writes fluently — in
  /// the wrong script — so this is what tells the two apart.
  static Map<String, String> _scriptMix(List<AsrCue> cues) {
    var hangul = 0;
    var kana = 0;
    var han = 0;
    var latin = 0;
    var total = 0;
    for (final cue in cues) {
      for (final rune in cue.content.runes) {
        if (rune <= 0x20) continue;
        total++;
        if (rune >= 0xAC00 && rune <= 0xD7A3) {
          hangul++;
        } else if ((rune >= 0x3040 && rune <= 0x309F) ||
            (rune >= 0x30A0 && rune <= 0x30FF)) {
          kana++;
        } else if (rune >= 0x4E00 && rune <= 0x9FFF) {
          han++;
        } else if ((rune >= 0x41 && rune <= 0x5A) ||
            (rune >= 0x61 && rune <= 0x7A)) {
          latin++;
        }
      }
    }
    String pct(int n) => total == 0 ? '0' : (n / total).toStringAsFixed(3);
    return {
      'hangul': pct(hangul),
      'kana': pct(kana),
      'han': pct(han),
      'latin': pct(latin),
      'chars': '$total',
    };
  }

  /// Splits the audio that carries no subtitle into "the VAD heard nothing
  /// there" and "the VAD heard speech and it produced no cue".
  ///
  /// Coverage alone cannot separate those, and they need opposite fixes: the
  /// first is a video with pauses in it, the second is speech being lost.
  static Map<String, Object?> _coverageVsVad(
    List<AsrCue> cues,
    List<({double start, double duration})> segments,
    double audioSeconds,
  ) {
    if (audioSeconds <= 0) return const {};
    // millisecond buckets are precise enough and make the overlap trivial
    const step = 0.1;
    final slots = (audioSeconds / step).ceil();
    final speech = List<bool>.filled(slots, false);
    final covered = List<bool>.filled(slots, false);
    void mark(List<bool> into, double from, double to) {
      final a = (from / step).floor().clamp(0, slots - 1);
      final b = (to / step).ceil().clamp(0, slots);
      for (var i = a; i < b; i++) {
        into[i] = true;
      }
    }

    for (final segment in segments) {
      mark(speech, segment.start, segment.start + segment.duration);
    }
    for (final cue in cues) {
      mark(covered, cue.from, cue.to);
    }

    var speechSlots = 0;
    var uncovered = 0;
    var uncoveredSpeech = 0;
    final lost = <String>[];
    var runStart = -1;
    for (var i = 0; i < slots; i++) {
      if (speech[i]) speechSlots++;
      if (!covered[i]) {
        uncovered++;
        if (speech[i]) {
          uncoveredSpeech++;
          if (runStart < 0) runStart = i;
          continue;
        }
      }
      if (runStart >= 0) {
        final length = (i - runStart) * step;
        if (length >= 1.0) {
          lost.add(
            '${(runStart * step).toStringAsFixed(0)}s '
            '+${length.toStringAsFixed(1)}s',
          );
        }
        runStart = -1;
      }
    }
    lost.sort((a, b) => b.split('+').last.compareTo(a.split('+').last));
    return {
      'segments': segments.length,
      'vadSpeechSeconds': (speechSlots * step).toStringAsFixed(1),
      'uncoveredSeconds': (uncovered * step).toStringAsFixed(1),
      // the answer to "how much of the uncovered time is真静音"
      'uncoveredButSilentSeconds': ((uncovered - uncoveredSpeech) * step)
          .toStringAsFixed(1),
      'uncoveredSpeechSeconds': (uncoveredSpeech * step).toStringAsFixed(1),
      'speechLostRuns': lost.take(8).toList(),
    };
  }

  /// How the cues actually land on screen: how long each is up, how long
  /// the screen is empty between them, and how much text each carries.
  ///
  /// Reported as "many subtitles flash and then nothing until the next
  /// sentence, and some run to three lines" — both are distributions, and
  /// neither can be judged from a handful of examples.
  static Map<String, Object?> _cueStats(
    List<AsrCue> cues,
    double audioSeconds,
  ) {
    if (cues.isEmpty) return const {};
    final shown = <double>[];
    final gaps = <double>[];
    final chars = <int>[];
    for (var i = 0; i < cues.length; i++) {
      shown.add(cues[i].to - cues[i].from);
      chars.add(cues[i].content.length);
      if (i + 1 < cues.length) gaps.add(cues[i + 1].from - cues[i].to);
    }
    List<double> sorted(List<double> v) => [...v]..sort();
    double at(List<double> v, double q) =>
        v.isEmpty ? 0 : v[(v.length * q).clamp(0, v.length - 1).floor()];
    final s = sorted(shown);
    final g = sorted(gaps);
    final c = sorted(chars.map((e) => e.toDouble()).toList());
    return {
      'shownP10': at(s, 0.1).toStringAsFixed(2),
      'shownMedian': at(s, 0.5).toStringAsFixed(2),
      'shownP90': at(s, 0.9).toStringAsFixed(2),
      // a cue nobody can read
      'underOneSecond': shown.where((e) => e < 1.0).length,
      'underHalfSecond': shown.where((e) => e < 0.5).length,
      'gapMedian': at(g, 0.5).toStringAsFixed(2),
      'gapP90': at(g, 0.9).toStringAsFixed(2),
      // screen empty for longer than the cue before it was up
      'gapOverTwoSeconds': gaps.where((e) => e > 2).length,
      'charsMedian': at(c, 0.5).round(),
      'charsP90': at(c, 0.9).round(),
      'charsMax': chars.reduce((a, b) => a > b ? a : b),
      // roughly a line at this font size; three lines is the complaint
      'overTwoLines': chars.where((e) => e > 40).length,
      // Against the whole audio, not the span between the first and last
      // cue: "large stretches with no subtitle at all" is a statement about
      // the video, and a fraction measured inside the transcript cannot see
      // a piece of it that produced nothing.
      'coverage': audioSeconds <= 0
          ? null
          : (shown.fold<double>(0, (a, b) => a + b) / audioSeconds)
                .toStringAsFixed(3),
      'beforeFirstCue': cues.first.from.toStringAsFixed(1),
      'afterLastCue': (audioSeconds - cues.last.to).toStringAsFixed(1),
      'biggestGaps': () {
        final holes = <(double, double)>[];
        if (cues.first.from > 0) holes.add((0, cues.first.from));
        for (var i = 0; i + 1 < cues.length; i++) {
          final hole = cues[i + 1].from - cues[i].to;
          if (hole > 0) holes.add((cues[i].to, hole));
        }
        if (audioSeconds > cues.last.to) {
          holes.add((cues.last.to, audioSeconds - cues.last.to));
        }
        holes.sort((a, b) => b.$2.compareTo(a.$2));
        return [
          for (final hole in holes.take(6))
            '${hole.$1.toStringAsFixed(0)}s +${hole.$2.toStringAsFixed(1)}s',
        ];
      }(),
      'gapsOverFiveSeconds': () {
        var n = 0;
        for (var i = 0; i + 1 < cues.length; i++) {
          if (cues[i + 1].from - cues[i].to > 5) n++;
        }
        return n;
      }(),
      'emptyFraction':
          (gaps.fold<double>(0, (a, b) => a + (b > 0 ? b : 0)) /
                  (cues.last.to - cues.first.from))
              .toStringAsFixed(3),
    };
  }

  /// LibrePili: what this build actually renders at.
  ///
  /// Reported as "everything is one size smaller than PiliPlus, and both
  /// say the scale is 1.00". Comparing screenshots cannot answer that; the
  /// numbers the framework is working from can.
  static Future<Map<String, dynamic>> _uiMetrics() async {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final context = Get.context;
    final scaler = context == null ? null : MediaQuery.textScalerOf(context);
    return {
      'pass': true,
      'uiScalePref': Pref.uiScale,
      'devicePixelRatioScaled':
          ScaledWidgetsFlutterBinding.instance.devicePixelRatioScaled,
      // what the OS reports, before anything the app does to it
      'viewDevicePixelRatio': view.devicePixelRatio,
      'physicalWidth': view.physicalSize.width,
      // and what the widget tree is laid out in
      'mediaDevicePixelRatio': context == null
          ? null
          : MediaQuery.devicePixelRatioOf(context),
      'logicalWidth': context == null ? null : MediaQuery.widthOf(context),
      'textScalerOn14': scaler?.scale(14),
      // What Windows itself asks for (Accessibility → Text size). The app
      // overrides MediaQuery's scaler with TextScaler.linear(defaultTextScale)
      // unconditionally, so anything the system asked for is discarded — and
      // the value above was read from Get.context, which may sit ABOVE that
      // override and therefore report the wrong number.
      'platformTextScaleFactor':
          WidgetsBinding.instance.platformDispatcher.textScaleFactor,
      'defaultTextScalePref': Pref.defaultTextScale,
      'fontFamily': FontUtils.fontFamily,
      'appFontWeight': Pref.appFontWeight.value,
    };
  }

  /// LibrePili: does the search button search the platform that is showing?
  ///
  /// It did not. Three buttons open search — the home bar, the wide
  /// window's side rail and 我的 — and only the first one was ever wired to
  /// the platform, so switching to YouTube and pressing the search next to
  /// the switcher silently opened bilibili's. This asserts on the route the
  /// press actually lands on, which is the thing that was wrong.
  static Future<Map<String, dynamic>> _platformSearch() async {
    final platform = PlatformService.to;
    final before = platform.mode.value;

    Future<String?> pressSearch() async {
      // the rail's button carries the tooltip; the home bar is an InkWell
      // whose icon carries the label
      final pressed =
          await _tapTooltip('搜索') ||
          await _tap(
            (e) => e.widget is Icon && (e.widget as Icon).semanticLabel == '搜索',
          );
      if (!pressed) return null;
      await Future.delayed(const Duration(milliseconds: 600));
      return Get.currentRoute;
    }

    await platform.set(PlatformMode.youtube);
    await Future.delayed(const Duration(seconds: 1));
    final youtubeRoute = await pressSearch();
    if (youtubeRoute != null) {
      Get.back();
      await Future.delayed(const Duration(milliseconds: 600));
    }

    await platform.set(PlatformMode.bilibili);
    await Future.delayed(const Duration(seconds: 1));
    final bilibiliRoute = await pressSearch();
    if (bilibiliRoute != null) {
      Get.back();
      await Future.delayed(const Duration(milliseconds: 600));
    }

    // 全部 has no single search, so the press must ask rather than pick
    await platform.set(PlatformMode.all);
    await Future.delayed(const Duration(seconds: 1));
    await pressSearch();
    final allAsks = _seesText('B 站') && _seesText('YouTube');
    if (allAsks) {
      Get.back();
      await Future.delayed(const Duration(milliseconds: 600));
    }

    await platform.set(before);
    return {
      'pass':
          youtubeRoute == '/ytSearch' && bilibiliRoute == '/search' && allAsks,
      'youtubeRoute': youtubeRoute,
      'bilibiliRoute': bilibiliRoute,
      'allAsks': allAsks,
    };
  }

  /// LibrePili: can we list a channel's uploads? Subscriptions depend on it,
  /// and stage 1 never parsed a channel page — so this asks before any UI is
  /// built on the assumption.
  /// `--yt-channel ID`: every tab the channel has, each paged to its end
  /// (yt-channel-tabs plan §6). Pass: the tabs come from the response, the
  /// 视频 tab's every item has a date and views, the avatar is not the
  /// banner, every tab ends cleanly (a page with no token, not an error),
  /// and — on Kurzgesagt — 视频 = 251 and Shorts = 140, which with the
  /// uploads playlist's 391 (`--yt-playlist`) is the whole channel.
  static Future<Map<String, dynamic>> _youtubeChannel(String channelId) async {
    final source = YtDirectSource.create();
    final router = YtSourceRouter(source);
    final first = await router.run(
      (s) => (s as YtDirectSource).channelTab(channelId, YtChannelTab.videos),
    );
    if (!first.ok || first.value == null) {
      return {'pass': false, 'verdict': first.verdict.toString()};
    }
    final page = first.value!;
    final info = page.info;
    final tabs = <String, Object?>{};
    var allEnded = true;
    var videosDated = true;
    for (final tab in YtChannelTab.values) {
      if (!page.tabs.containsKey(tab)) continue;
      final pages = <int>[];
      final sample = <String>[];
      var withPublished = 0;
      var withViews = 0;
      var live = 0;
      String? error;
      var next = tab == YtChannelTab.videos ? page : null;
      if (next == null) {
        final r = await router.run(
          (s) => (s as YtDirectSource).channelTab(
            channelId,
            tab,
            channelName: info?.name,
          ),
        );
        if (r.ok && r.value != null) {
          next = r.value!;
        } else {
          error = r.verdict.toString();
        }
      }
      while (next != null) {
        pages.add(next.items.length);
        for (final item in next.items) {
          if (sample.length < 3) sample.add('$item');
          if (item case final YtSearchItem v) {
            if (v.publishedText != null) withPublished++;
            if (v.viewCountText != null) withViews++;
            if (v.isLive) live++;
          }
        }
        final token = next.continuation;
        if (token == null || pages.length > 60) break;
        final r = await router.run(
          (s) => (s as YtDirectSource).channelTab(
            channelId,
            tab,
            continuation: token,
            channelName: info?.name,
          ),
        );
        if (!r.ok || r.value == null) {
          error = r.verdict.toString();
          break;
        }
        next = r.value!;
      }
      final total = pages.fold(0, (a, b) => a + b);
      allEnded &= error == null;
      if (tab == YtChannelTab.videos) {
        videosDated = withPublished == total && withViews == total;
      }
      tabs[tab.name] = {
        'pages': pages,
        'total': total,
        if (tab == YtChannelTab.videos || tab == YtChannelTab.streams) ...{
          'withPublished': withPublished,
          'withViews': withViews,
          'live': live,
        },
        'error': ?error,
        'sample': sample,
      };
    }
    // the sort chips, and that choosing one reloads the list
    Map<String, Object?>? sort;
    if (page.chips.length > 1) {
      final chip = page.chips[1];
      final r = await router.run(
        (s) => (s as YtDirectSource).channelTab(
          channelId,
          YtChannelTab.videos,
          continuation: chip.token,
          channelName: info?.name,
        ),
      );
      sort = {
        'chips': [for (final c in page.chips) c.text],
        'chosen': chip.text,
        'items': r.value?.items.length,
        'first': r.value?.items.firstOrNull?.toString(),
        'error': r.ok ? null : r.verdict.toString(),
      };
    }
    final avatarNotBanner =
        info?.avatar != null && info?.avatar?.url != info?.banner?.url;
    final kurzgesagt = channelId == 'UCsXVk37bltHxD1rDPwtNM8Q';
    final videos = tabs['videos'] as Map?;
    final shorts = tabs['shorts'] as Map?;
    final counts =
        !kurzgesagt || (videos?['total'] == 251 && shorts?['total'] == 140);
    return {
      'pass':
          info != null &&
          tabs.isNotEmpty &&
          allEnded &&
          videosDated &&
          avatarNotBanner &&
          counts,
      'channelId': channelId,
      // 'name' is the framework's key for the scenario; do not collide
      'channelName': info?.name,
      'handle': info?.handle,
      'subscribers': info?.subscriberText,
      'videoCount': info?.videoCountText,
      'avatar': info?.avatar?.toString(),
      'banner': info?.banner?.toString(),
      'avatarNotBanner': avatarNotBanner,
      'link': info?.link,
      'tabsListed': [for (final t in page.tabs.keys) t.name],
      'tabs': tabs,
      'sort': sort,
      'expectedCounts': kurzgesagt ? '视频 251 + Shorts 140' : null,
    };
  }

  /// `--yt-playlist ID`: a playlist paged to its end. Pass: the total is the
  /// header's 'N 个视频' (the uploads list `UUsX…` → 391).
  static Future<Map<String, dynamic>> _youtubePlaylist(
    String playlistId,
  ) async {
    final router = YtSourceRouter(YtDirectSource.create());
    final pages = <int>[];
    YtPlaylistInfo? info;
    String? token;
    String? error;
    do {
      final current = token;
      final r = await router.run(
        (s) => (s as YtDirectSource).playlist(
          playlistId,
          continuation: current,
        ),
      );
      if (!r.ok || r.value == null) {
        error = r.verdict.toString();
        break;
      }
      info ??= r.value!.info;
      pages.add(r.value!.videos.items.length);
      token = r.value!.videos.continuation;
    } while (token != null && pages.length < 60);
    final total = pages.fold(0, (a, b) => a + b);
    return {
      'pass': error == null && info?.count != null && total == info!.count,
      'playlistId': playlistId,
      'title': info?.title,
      'owner': info?.ownerName,
      'countText': info?.countText,
      'pages': pages,
      'total': total,
      'error': ?error,
    };
  }

  /// `--yt-post-probe ID`: the channel's first post opened as its detail
  /// page, and its comments paged twice and a thread's replies — through
  /// `browse`, where a video's go through `next`.
  static Future<Map<String, dynamic>> _youtubePostProbe(
    String channelId,
  ) async {
    final router = YtSourceRouter(YtDirectSource.create());
    final tab = await router.run(
      (s) => (s as YtDirectSource).channelTab(channelId, YtChannelTab.posts),
    );
    final post = tab.value?.items.whereType<YtPost>().firstOrNull;
    final params = post?.detailParams;
    if (params == null) {
      return {'pass': false, 'error': 'no post', 'verdict': '${tab.verdict}'};
    }
    final detail = await router.run(
      (s) => (s as YtDirectSource).postDetail(params),
    );
    final token = detail.value?.commentsToken;
    if (token == null) {
      return {'pass': false, 'error': 'no comments token', 'post': '$post'};
    }
    final page1 = await router.run(
      (s) => (s as YtDirectSource).postComments(token),
    );
    final next = page1.value?.continuation;
    final page2 = next == null
        ? null
        : await router.run((s) => (s as YtDirectSource).postComments(next));
    final threaded = page1.value?.items.where((c) => c.hasReplies).firstOrNull;
    final replies = threaded == null
        ? null
        : await router.run(
            (s) => (s as YtDirectSource).postComments(threaded.replyToken!),
          );
    return {
      'pass':
          detail.value?.post.postId == post!.postId &&
          (page1.value?.items.length ?? 0) > 0 &&
          (page2 == null || (page2.value?.items.length ?? 0) > 0) &&
          (replies == null || (replies.value?.items.length ?? 0) > 0),
      'post': '$post',
      'commentCount': post.commentCountText,
      'page1': page1.value?.items.length,
      'page2': page2?.value?.items.length,
      'replies': replies?.value?.items.length,
      'firstComment': page1.value?.items.firstOrNull?.toString(),
    };
  }

  /// The bounds of the cards on screen and of the parts inside each, for
  /// `--ui-shots`: numbers to compare two builds by, where a screenshot
  /// would be compared by eye. Found by type *name*, so the same probe runs
  /// on a build without the newer widgets. A part's rect is relative to its
  /// card, so two cards at different scroll positions still compare.
  static Map<String, Object?> _uiGeometry() {
    const cards = {
      'VideoCardH',
      'VideoCardHMemberVideo',
      'SeasonSeriesCard',
      'YtVideoTile',
      'YtPlaylistCard',
      'DynamicPanel',
      'YtPostCard',
      'UserInfoCard',
      'YtChannelHeader',
      'PgcCardVMemberPgc',
      'PortraitCardFrame',
      'TabBar',
      'SliverFloatingHeaderWidget',
    };
    const parts = {
      'NetworkImgLayer',
      'PBadge',
      'StatWidget',
      'VideoPopupMenu',
      'Text',
      'PendantAvatar',
      'FilledButton',
      'TextButton',
      'Tab',
      'VerticalDivider',
      'CachedNetworkImage',
    };
    String fmt(Rect x) =>
        '${x.left.toStringAsFixed(1)},${x.top.toStringAsFixed(1)} '
        '${x.width.toStringAsFixed(1)}x${x.height.toStringAsFixed(1)}';
    Rect? rectOf(Element e) {
      final box = e.renderObject;
      if (box is RenderBox && box.hasSize && box.attached) {
        return box.localToGlobal(Offset.zero) & box.size;
      }
      return null;
    }

    final out = <String, List<Object?>>{};
    void visit(Element e) {
      final name = e.widget.runtimeType.toString();
      if (cards.contains(name) && (out[name]?.length ?? 0) < 2) {
        final rect = rectOf(e);
        if (rect != null && rect.width > 0) {
          final inner = <String>[];
          void visitInner(Element c) {
            final n = c.widget.runtimeType.toString();
            if (parts.contains(n) && inner.length < 24) {
              final r = rectOf(c);
              if (r != null) {
                final w = c.widget;
                final label = w is Text
                    ? '"${(w.data ?? w.textSpan?.toPlainText() ?? '').characters.take(8)}"'
                    : '';
                inner.add('$n$label ${fmt(r.shift(-rect.topLeft))}');
              }
            }
            c.visitChildren(visitInner);
          }

          e.visitChildren(visitInner);
          (out[name] ??= []).add({'rect': fmt(rect), 'parts': inner});
        }
      }
      e.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
    return out;
  }

  /// `--ui-shots DIR`: the bilibili lists that share a card frame with
  /// YouTube (search, related, the space's 投稿 / 动态 / 合集), and the
  /// YouTube channel with each of its tabs, a playlist and a post, at one
  /// wide and one narrow width. Run on a build before and after a change to
  /// the shared components to see that both sides moved together.
  ///
  /// Widgets are found by type *name*, so the same probe also runs on a
  /// build where a YouTube widget does not exist yet.
  static Future<Map<String, dynamic>> _uiShots({
    required String mid,
    required String bvid,
    required String channel,
    required String query,
    String streamsChannel = 'UCknLrEdhRCp1aegoMqRaCZg',
  }) async {
    final shots = <String?>[];
    final missing = <String>[];
    final geometry = <String, Object?>{};
    // how many UI errors had been raised when each shot was taken, so an
    // error can be placed between two steps
    final errorsAt = <String, int>{};
    Future<void> settle([int seconds = 5]) =>
        Future.delayed(Duration(seconds: seconds));
    Future<void> shot(String name) async {
      shots.add(await _shot(name));
      geometry[name] = _uiGeometry();
      errorsAt[name] = uiErrors.length;
    }

    Future<bool> tapType(String type) =>
        _tap((e) => e.widget.runtimeType.toString() == type);
    Future<void> tab(String label, String name) async {
      if (await _tapText(label)) {
        await settle(4);
        await shot(name);
      } else {
        missing.add(name);
      }
    }

    Future<void> back() async {
      Get.back();
      await settle(1);
    }

    for (final (width, tag) in const [(1100.0, 'wide'), (420.0, 'narrow')]) {
      await SelfTestWindow.setSize(Size(width, 900));
      await settle(2);
      await shot('${tag}_bili_home');

      unawaited(
        Get.toNamed(
          '/searchResult',
          parameters: {'keyword': query, 'tag': 'shots$tag'},
        ),
      );
      await settle(6);
      await shot('${tag}_bili_search');
      await back();

      unawaited(
        PiliScheme.routePushFromUrl('https://www.bilibili.com/video/$bvid'),
      );
      await settle(8);
      await shot('${tag}_bili_video');
      await back();

      unawaited(Get.toNamed('/member?mid=$mid'));
      await settle(6);
      await shot('${tag}_bili_space');
      await tab('投稿', '${tag}_bili_space_contribute');
      // a 合集 opened as SeasonSeriesPage opens one (the page a YouTube
      // playlist is aligned with): by the first season among the 投稿
      // sub-tabs, which every UP with a 合集 has, unlike the 全部合集/列表 tab
      final contribute =
          _findElement((e) => e.widget is MemberContribute)?.widget
              as MemberContribute?;
      final heroTag = contribute?.heroTag;
      final season =
          heroTag != null && Get.isRegistered<MemberContributeCtr>(tag: heroTag)
          ? Get.find<MemberContributeCtr>(
              tag: heroTag,
            ).items?.where((i) => i.seasonId != null).firstOrNull
          : null;
      if (season != null) {
        unawaited(
          Get.to(
            SimpleScaffold(
              appBar: AppBar(title: Text(season.title ?? '')),
              body: ViewSafeArea(
                child: MemberVideo(
                  type: ContributeType.season,
                  heroTag: heroTag,
                  mid: int.parse(mid),
                  seasonId: season.seasonId,
                  title: season.title,
                ),
              ),
            ),
          ),
        );
        await settle(6);
        await shot('${tag}_bili_season_page');
        await back();
      } else {
        missing.add('${tag}_bili_season_page');
      }
      await tab('动态', '${tag}_bili_space_dynamic');
      await back();

      unawaited(
        Get.toNamed('/ytSearchResult', parameters: {'keyword': query}),
      );
      await settle(6);
      await shot('${tag}_yt_search');
      await back();

      // tabs are chosen through the page's own tab controller: a tap on a
      // label found by its text can land on a covered route's label of the
      // same text (the home page has a 直播 tab)
      Future<void> ytTab(String id, YtChannelTab t, String name) async {
        final page = Get.isRegistered<YtChannelController>(tag: id)
            ? Get.find<YtChannelController>(tag: id)
            : null;
        final index = page?.tabs.indexOf(t) ?? -1;
        if (page == null || index < 0) {
          missing.add(name);
          return;
        }
        page.tabController?.animateTo(index);
        await settle(5);
        await shot(name);
      }

      unawaited(Get.toNamed('/ytChannel', parameters: {'id': channel}));
      await settle(6);
      await shot('${tag}_yt_channel');
      await ytTab(channel, YtChannelTab.videos, '${tag}_yt_videos');
      await ytTab(channel, YtChannelTab.shorts, '${tag}_yt_shorts');
      await ytTab(channel, YtChannelTab.posts, '${tag}_yt_posts');
      // opened as its own tap does, not by tapping its centre: that lands
      // on the image as often as not, and opens the image viewer
      if (_findElement((e) => e.widget is YtPostCard)?.widget
          case final YtPostCard card) {
        YtPostCard.open(card.post);
        await settle(8);
        await shot('${tag}_yt_post_detail');
        await back();
      } else {
        missing.add('${tag}_yt_post_detail');
      }
      await ytTab(channel, YtChannelTab.playlists, '${tag}_yt_playlists');
      if (await tapType('YtPlaylistCard')) {
        await settle(6);
        await shot('${tag}_yt_playlist');
        await back();
      } else {
        missing.add('${tag}_yt_playlist');
      }
      await back();

      // 直播 needs a channel that streams
      unawaited(Get.toNamed('/ytChannel', parameters: {'id': streamsChannel}));
      await settle(6);
      await ytTab(streamsChannel, YtChannelTab.streams, '${tag}_yt_streams');
      await back();
    }
    return {
      'pass': !shots.any((s) => s == null || s.startsWith('failed')),
      'shots': shots,
      'missing': missing,
      'errorsAt': errorsAt,
      'geometry': geometry,
    };
  }

  /// LibrePili: switch to the YouTube platform, search, open a result.
  ///
  /// The loop a user actually walks: without this, "search works" and "a
  /// video plays" were two separate claims with nothing joining them.
  static Future<Map<String, dynamic>> _youtubeSearch(String query) async {
    final platform = PlatformService.to;
    final before = platform.mode.value;
    await platform.set(PlatformMode.youtube);
    await Future.delayed(const Duration(seconds: 2));

    final source = YtDirectSource.create();
    final router = YtSourceRouter(source);
    final result = await router.run(
      (s) => (s as YtDirectSource).search(query),
    );
    final items = result.value?.items ?? const <YtSearchItem>[];

    String? openedTitle;
    var played = false;
    var relatedCount = 0;
    var commentCount = 0;
    var channelUploads = 0;
    var subscribeToggled = false;
    var threadsWithReplies = 0;
    String? publishedDate;
    String? exactViews;
    String? subscribers;
    var replyCount = 0;
    var repliesShown = false;
    var visibleComments = 0;
    var anyReplyButton = false;
    var commentsTabOpened = false;
    var commentsAutoLoaded = false;
    var commentsShownFromEarlyTab = false;
    var previewEntries = 0;
    var narrowErrors = const <String>[];
    var threadSheetOpened = false;
    String? routeWithThreadOpen;
    var commentsBefore = 0;
    var commentsAfter = 0;
    var repliesBefore = 0;
    var repliesAfter = 0;
    var threadHasMore = false;
    var threadFooterSeen = false;
    var previewNonEmpty = 0;
    String? firstReply;
    // did the panels the user complained about actually open?
    var settingsSheet = false;
    var subtitlePanel = false;
    var captionMenu = false;
    var speedMenu = false;
    var afterSubtitleTap = const <String>[];
    String? firstComment;
    String? openedStage;
    int? openedBuffer;
    bool? openedLive;
    if (items.isNotEmpty) {
      final first = items.first;
      unawaited(
        Get.toNamed('/ytVideo', parameters: {'id': first.videoId}),
      );
      // Open the comments tab immediately, while the video is still
      // loading. Doing that used to close the "already started" latch on an
      // attempt made before the token existed, and the tab then stayed empty
      // for good.
      await Future.delayed(const Duration(milliseconds: 1200));
      await _tapText('评论');
      await Future.delayed(const Duration(seconds: 5));
      final controller = Get.find<YtVideoController>(tag: first.videoId);
      for (var i = 0; i < 15 && controller.stage.value != .ready; i++) {
        await Future.delayed(const Duration(seconds: 1));
      }
      openedTitle = controller.detail.value?.title;
      openedStage = controller.stage.value.name;
      openedLive = controller.detail.value?.isLive;

      // the rest of the page: related shelf, comments, and a subscription
      await Future.delayed(const Duration(seconds: 3));
      relatedCount = controller.related.length;
      // comments now start with the video, so they must already be here
      // without anything having opened the tab
      commentsAutoLoaded = controller.comments.isNotEmpty;
      // and they are on screen, not merely fetched: the tab was opened
      // before any of this and never touched again
      commentsShownFromEarlyTab = controller.comments.any(
        (c) => _seesText(c.author),
      );
      // the publish date and the exact view count arrive with the related
      // shelf now, in place of the channel request that used to fetch the
      // avatar on its own
      publishedDate = controller.extra.value?.dateText;
      exactViews = controller.extra.value?.viewCountText;
      subscribers = controller.extra.value?.subscriberText;
      for (var i = 0; i < 10 && controller.comments.isEmpty; i++) {
        await Future.delayed(const Duration(seconds: 1));
      }
      commentCount = controller.comments.length;
      firstComment = controller.comments.isEmpty
          ? null
          : controller.comments.first.author;

      // replies: a thread the page says has some, opened the way the button
      // opens it. The count in the UI can be 0 (YouTube abbreviates it), so
      // the thread is picked by having a token, not by the number.
      // open the tab first: loading comments and showing them are different
      // things, and the first version of this asserted on a list that was
      // never on screen (visibleComments read 0 while replyCount read 9)
      // Phone width, which is where a row that grew a new button overflows.
      // Every probe so far ran in a wide desktop window, so the narrow
      // layout — the one most people use — was never rendered at all.
      narrowErrors = await _atWidth(400, const Duration(seconds: 3));

      commentsTabOpened = await _tapText('评论');
      await Future.delayed(const Duration(milliseconds: 800));

      final thread = controller.comments.firstWhereOrNull((c) => c.hasReplies);
      threadsWithReplies = controller.comments
          .where((c) => c.hasReplies)
          .length;
      if (thread != null) {
        // nothing is toggled: the preview is fetched by the row being built,
        // so this only waits for it to arrive and render
        for (var i = 0; i < 12; i++) {
          await Future.delayed(const Duration(seconds: 1));
          replyCount = controller.replies[thread.commentId]?.length ?? 0;
          if (replyCount > 0) break;
        }
        await Future.delayed(const Duration(milliseconds: 800));
        // If nothing of the comment list is on screen the tab was never
        // shown, which is a different failure from "the thread is below the
        // fold" and from "the preview rendered empty".
        visibleComments = controller.comments
            .where((c) => _seesText(c.author))
            .length;
        anyReplyButton =
            _findElement(
              (e) =>
                  e.widget is Text && _textOf(e.widget as Text).contains('条回复'),
            ) !=
            null;
        // entries vs non-empty entries: "no request was made" and "the
        // request came back with nothing" look the same in replyCount alone
        previewEntries = controller.replies.length;
        previewNonEmpty = controller.replies.values
            .where((v) => v.isNotEmpty)
            .length;
        final first = controller.replies[thread.commentId]?.firstOrNull;
        firstReply = first == null
            ? null
            : '${first.author}: ${first.content.length > 30 ? '${first.content.substring(0, 30)}…' : first.content}';
        // the preview block itself: a reply's author on screen, not just the
        // count row, which would render even if the block came up empty
        // the author of a reply appears inside the preview's rich text, so
        // this only finds it if the block itself rendered with content
        // tapping a comment must open the thread: the row used to be inert
        // unless it happened to carry a reply preview
        // the thread opened is the one that has replies, so the panel's own
        // pagination can be exercised
        final head = thread;
        if (await _tapText(head.content)) {
          // the panel's own chrome, not just that something opened: the
          // title bar and the 「相关回复共N条」 line bilibili puts above the
          // replies
          threadSheetOpened =
              (_seesText('评论详情') || _seesLabel('评论详情')) && _seesLabel('相关回复');
          // in-pane or window-wide? Both show the title, so the title
          // cannot tell them apart. A sheet inside the comment area is a
          // local history entry and leaves the route alone; a panel pushed
          // over the window does not.
          routeWithThreadOpen = Get.currentRoute;
          if (threadSheetOpened) {
            // and its own second page: the panel asks for more replies the
            // same way the list asks for more comments, from the row at the
            // end, so it too has to be scrolled to
            final threadId = head.commentId;
            {
              for (var i = 0; i < 12; i++) {
                await Future.delayed(const Duration(seconds: 1));
                repliesBefore = controller.replies[threadId]?.length ?? 0;
                if (repliesBefore > 0) break;
              }
              final panel = _boxOf(
                (e) =>
                    e.widget is Text &&
                    _textOf(e.widget as Text).startsWith('评论详情'),
              );
              if (panel != null && repliesBefore > 0) {
                final at = panel.localToGlobal(
                  panel.size.center(const Offset(0, 200)),
                );
                for (var round = 0; round < 6; round++) {
                  await _scroll(at, 600);
                  final now = controller.replies[threadId]?.length ?? 0;
                  if (now > repliesBefore) break;
                }
                repliesAfter = controller.replies[threadId]?.length ?? 0;
              }
              // "no next page" and "never scrolled to the row that asks"
              // look the same in the counts alone
              threadHasMore = controller.hasMoreReplies(threadId);
              threadFooterSeen = _seesText('加载中...') || _seesText('没有更多了');
            }
            Get.back();
            await Future.delayed(const Duration(milliseconds: 700));
          }
        }

        repliesShown =
            first != null &&
            _findElement(
                  (e) =>
                      e.widget is Text &&
                      _textOf(e.widget as Text).startsWith(first.author),
                ) !=
                null;
        // page two: scroll to the end of the list and see whether more
        // comments arrive. The trigger lives in the footer's build, so a
        // list that is never scrolled never asks.
        final box = _boxOf(
          (e) => e.widget is Text && _textOf(e.widget as Text) == head.content,
        );
        if (box != null) {
          commentsBefore = controller.comments.length;
          final at = box.localToGlobal(box.size.center(Offset.zero));
          for (var round = 0; round < 6; round++) {
            await _scroll(at, 600);
            if (controller.comments.length > commentsBefore) break;
          }
          commentsAfter = controller.comments.length;
        }
      }

      final wasSubscribed = controller.subscribed.value;
      await controller.toggleSubscribe();
      subscribeToggled = controller.subscribed.value != wasSubscribed;
      final channelId = controller.detail.value?.channelId;
      if (subscribeToggled && channelId != null) {
        // and the feed that the subscription feeds into
        final uploads = await router.run(
          (s) => (s as YtDirectSource).channelVideos(channelId),
        );
        channelUploads = uploads.value?.items.length ?? 0;
        await controller.toggleSubscribe();
      }
      final player = controller.plPlayerController;
      await player.play();
      // a first result that is long or slow to start is not a failure of the
      // page: give it a few rounds before calling it one
      for (var round = 0; round < 4 && !played; round++) {
        final before = player.videoPlayerController?.state.position;
        await Future.delayed(const Duration(seconds: 4));
        final after = player.videoPlayerController?.state.position;
        played = before != null && after != null && after > before;
        openedBuffer =
            player.videoPlayerController?.state.buffer.inMilliseconds;
      }
      // the panels, opened the way a user opens them. Rendering the page is
      // not the same as rendering what the buttons on it lead to.
      player.showControls.value = true;
      await Future.delayed(const Duration(milliseconds: 700));
      if (await _tapTooltip('更多设置')) {
        settingsSheet = _seesText('字幕设置');
        if (settingsSheet && await _tapText('字幕设置')) {
          // that entry closes the sheet and opens the subtitle panel, so a
          // label only that panel carries is what proves it is the one up —
          // and one near its top: the list is lazy, so a row further down
          // ('底部边距') is simply never built and reads as a failure.
          subtitlePanel = _seesLabel('字体大小') && !_seesText('超分辨率');
          if (!subtitlePanel)
            afterSubtitleTap = _visibleTexts().take(24).toList();
        }
        // closes whichever of the two is open
        Get.back();
        await Future.delayed(const Duration(milliseconds: 700));
      }
      player.showControls.value = true;
      await Future.delayed(const Duration(milliseconds: 700));
      if (await _tapTooltip('字幕')) {
        // the caption menu is where someone stands when they find a video
        // has no subtitles, so the transcription row has to be reachable
        // from here and not only from 更多设置
        captionMenu = _seesText('关闭字幕') && _seesLabel('语音识别字幕');
        if (captionMenu) {
          Get.back();
          await Future.delayed(const Duration(milliseconds: 500));
        }
      }
      player.showControls.value = true;
      await Future.delayed(const Duration(milliseconds: 700));
      if (await _tapTooltip('倍速')) {
        speedMenu = _seesText('2.0X');
        if (speedMenu) {
          Get.back();
          await Future.delayed(const Duration(milliseconds: 500));
        }
      }

      Get.back();
      await Future.delayed(const Duration(seconds: 2));
    }

    await platform.set(before);
    return {
      'pass':
          items.isNotEmpty &&
          played &&
          relatedCount > 0 &&
          publishedDate != null &&
          subscribers != null &&
          commentCount > 0 &&
          subscribeToggled &&
          channelUploads > 0 &&
          replyCount > 0 &&
          repliesShown &&
          anyReplyButton &&
          commentsAutoLoaded &&
          commentsShownFromEarlyTab &&
          narrowErrors.isEmpty &&
          threadSheetOpened &&
          routeWithThreadOpen?.startsWith('/ytVideo') == true &&
          commentsAfter > commentsBefore &&
          repliesAfter > repliesBefore &&
          // the resize has to have happened for its result to mean anything
          (narrowLogicalWidth ?? 9999) < 500 &&
          settingsSheet &&
          subtitlePanel &&
          captionMenu &&
          speedMenu,
      'mode': platform.mode.value.name,
      'query': query,
      'results': items.length,
      'firstTitle': items.isEmpty ? null : items.first.title,
      'hasContinuation': result.value?.continuation != null,
      'openedTitle': openedTitle,
      'played': played,
      'stage': openedStage,
      'buffer': openedBuffer,
      'isLive': openedLive,
      'related': relatedCount,
      'publishedDate': publishedDate,
      'exactViews': exactViews,
      'subscribers': subscribers,
      'comments': commentCount,
      'firstComment': firstComment,
      'threadsWithReplies': threadsWithReplies,
      'replyCount': replyCount,
      'repliesShown': repliesShown,
      'visibleComments': visibleComments,
      'anyReplyButton': anyReplyButton,
      'commentsTabOpened': commentsTabOpened,
      'commentsAutoLoaded': commentsAutoLoaded,
      'commentsShownFromEarlyTab': commentsShownFromEarlyTab,
      'previewEntries': previewEntries,
      'narrowErrors': narrowErrors,
      'threadSheetOpened': threadSheetOpened,
      'routeWithThreadOpen': routeWithThreadOpen,
      'commentsBefore': commentsBefore,
      'commentsAfter': commentsAfter,
      'repliesBefore': repliesBefore,
      'repliesAfter': repliesAfter,
      'threadHasMore': threadHasMore,
      'threadFooterSeen': threadFooterSeen,
      'narrowWidth': narrowLogicalWidth,
      'previewNonEmpty': previewNonEmpty,
      'firstReply': firstReply,
      'subscribeToggled': subscribeToggled,
      'settingsSheet': settingsSheet,
      'subtitlePanel': subtitlePanel,
      'captionMenu': captionMenu,
      'speedMenu': speedMenu,
      'afterSubtitleTap': afterSubtitleTap,
      'channelUploads': channelUploads,
      'verdict': result.verdict.toString(),
    };
  }

  /// LibrePili: opens the YouTube watch page for real and reports whether the
  /// player actually advanced — resolving a URL is not the same as playing it.
  /// LibrePili: the watch history kept on this device, end to end.
  ///
  /// A bilibili video [bili] (a link or BV id) and a YouTube video [yt] are
  /// each played a few seconds, sought to [seekTo] s, played on, paused and
  /// left; both must be in [LocalHistory] with their platform, the part and
  /// a progress within 3 s of where the player was. With 暂停记录 on, a third
  /// video [paused] leaves no entry. Each is then opened again from its
  /// entry, the way the 本机 tab opens it, and must start where it was left
  /// (a fresh profile has no account: this device's point is the only one).
  /// Last, the 观看记录 page must list both with their platform marks.
  ///
  /// Clears the profile's local history first.
  /// LibrePili: a video opened on top of another that is playing, the way
  /// a related video is opened (user 2026-10-12: it opened at its end). The
  /// shared player still reports the first video's position when the second
  /// page attaches; that must not be saved as the second's, nor be where the
  /// second starts.
  ///
  /// It must play, too: the user's copy opened a related video over one
  /// sought past its cache a minute before, and the new one stayed paused at
  /// 0:00 with its cache full, autoplay on, no first frame (2026-10-23).
  static Future<Map<String, dynamic>> _stackedHistory(
    String first,
    String second, {
    int seekTo = 50,
    int after = 6,
  }) async {
    await LocalHistory.setPaused(false);
    await LocalHistory.clear();
    String url(String s) =>
        s.startsWith('http') ? s : 'https://www.bilibili.com/video/$s';

    Future<VideoDetailController?> top() async {
      for (var i = 0; i < 120; i++) {
        await Future.delayed(const Duration(milliseconds: 500));
        try {
          final page = Get.find<VideoDetailController>(
            tag: Get.parameters['heroTag'] ?? Get.arguments?['heroTag'],
          );
          if (page.videoState.value) return page;
        } catch (_) {}
      }
      return null;
    }

    await PiliScheme.routePushFromUrl(url(first));
    final a = await top();
    if (a == null) return {'pass': false, 'reason': 'first page never opened'};
    final player = a.plPlayerController;
    await Future.delayed(const Duration(seconds: 3));
    await player.play();
    // as the progress bar seeks
    await player.seekTo(Duration(seconds: seekTo), isSeek: false);
    await player.play();
    await Future.delayed(Duration(seconds: after));
    final aAt = player.videoPlayerController?.state.position.inMilliseconds;

    final opensBefore = player.openCount;
    await PiliScheme.routePushFromUrl(url(second));
    await Future.delayed(const Duration(seconds: 2));
    final b = await top();
    if (b == null || identical(b, a)) {
      return {'pass': false, 'reason': 'second page never opened', 'aAt': aAt};
    }
    await Future.delayed(const Duration(seconds: 6));
    final bAt = player.videoPlayerController?.state.position.inMilliseconds;
    final bLength = b.data.timeLength ?? 0;
    final entry = LocalHistory.get(LocalHistory.ugcKey(b.aid));
    final saved = entry?.parts['${b.cid.value}']?.progress;
    final playing = player.playerStatus.value.isPlaying;
    return {
      'pass':
          bAt != null &&
          bAt < bLength - 2000 &&
          (saved == null || saved <= bLength) &&
          playing &&
          bAt > 2000 &&
          !player.firstFrameWait.value,
      'opens': player.openCount - opensBefore,
      'firstFrameWait': player.firstFrameWait.value,
      'mpvPlaying': player.videoPlayerController?.state.playing,
      'firstAt': aAt,
      'secondAt': bAt,
      'secondLength': bLength,
      'secondSaved': saved,
      'status': player.playerStatus.value.name,
    };
  }

  /// LibrePili: a video page whose play URL comes while another video page
  /// is over it (the request held [delay] s by the self-test hook) leaves
  /// the player to the page on top, and opens its stream at the return (it
  /// replaced the video on top: audit wps-pass-5 J5, 2026-10-30).
  static Future<Map<String, dynamic>> _coveredQuery(
    String first,
    String second, {
    int delay = 12,
    String? pausedBefore,
  }) async {
    final firstBvid = RegExp(r'BV[0-9A-Za-z]{10}').stringMatch(first);
    if (firstBvid == null) {
      return {'pass': false, 'measured': false, 'reason': 'A is no BV id'};
    }
    String url(String s) =>
        s.startsWith('http') ? s : 'https://www.bilibili.com/video/$s';
    VideoDetailController.debugQueryDelay = (bvid, _) =>
        bvid == firstBvid ? Duration(seconds: delay) : null;

    Future<VideoDetailController?> top(
      bool Function(VideoDetailController) ready,
    ) async {
      for (var i = 0; i < 150; i++) {
        await Future.delayed(const Duration(milliseconds: 200));
        try {
          final page = Get.find<VideoDetailController>(
            tag: Get.parameters['heroTag'] ?? Get.arguments?['heroTag'],
          );
          if (ready(page)) return page;
        } catch (_) {}
      }
      return null;
    }

    // design §6.4 R9 (R9d, wp9#4): C opened, played and paused, and A
    // opened from it: when B is pushed over A, the status A keeps is C's
    // pause, not the shared player's first `playing`
    Map<String, Object?>? before;
    if (pausedBefore != null) {
      final cBvid = RegExp(r'BV[0-9A-Za-z]{10}').stringMatch(pausedBefore);
      unawaited(PiliScheme.routePushFromUrl(url(pausedBefore)));
      final c = await top(
        (page) =>
            page.bvid == cBvid &&
            page.ownsPlayer &&
            page.plPlayerController.playerStatus.value.isPlaying &&
            !page.plPlayerController.firstFrameWait.value,
      );
      if (c == null) {
        return {'pass': false, 'measured': false, 'reason': 'C never played'};
      }
      await c.plPlayerController.pause();
      await Future.delayed(const Duration(seconds: 1));
      before = {
        'cTag': c.heroTag,
        'cPaused': c.plPlayerController.playerStatus.value == .paused,
      };
      if (before['cPaused'] != true) {
        return {
          'pass': false,
          'measured': false,
          'reason': 'C did not pause',
          'pausedBefore': before,
        };
      }
    }
    unawaited(PiliScheme.routePushFromUrl(url(first)));
    final a = await top((page) => page.bvid == firstBvid && page.isQuerying);
    if (a == null) {
      return {
        'pass': false,
        'measured': false,
        'reason': 'A never asked for its URL',
      };
    }
    final player = a.plPlayerController;
    final aQueryingAtPush = a.isQuerying;
    final aAnswer = a.queryDone;
    unawaited(PiliScheme.routePushFromUrl(url(second)));
    final b = await top(
      (page) =>
          !identical(page, a) &&
          page.ownsPlayer &&
          player.playerStatus.value.isPlaying &&
          !player.firstFrameWait.value,
    );
    if (b == null) {
      return {'pass': false, 'measured': false, 'reason': 'B never played'};
    }
    final aAnsweredBeforeB = aAnswer == null || a.queryDone == null;
    final opensBefore = player.openCount;
    await aAnswer?.timeout(Duration(seconds: delay + 20), onTimeout: () {});
    // long enough for a stream opened on A's answer to be up
    await Future.delayed(const Duration(seconds: 4));
    final covered = {
      'bOwns': b.ownsPlayer,
      'aOwns': a.ownsPlayer,
      'opens': player.openCount - opensBefore,
      'playing': player.playerStatus.value.isPlaying,
      'aVideoUrl': a.videoUrl != null,
    };
    // §6.2's readings of both pages, each by its own tag (design §5
    // 「每个访问器读一个指名的页面」): A covered, B on top
    final aTag = a.heroTag;
    final bTag = b.heroTag;
    final readCovered = {'A': WpRead.read(aTag), 'B': WpRead.read(bTag)};

    Get.back();
    var back = false;
    for (var i = 0; i < 100 && !back; i++) {
      await Future.delayed(const Duration(milliseconds: 200));
      back =
          a.ownsPlayer &&
          player.playerStatus.value.isPlaying &&
          !player.firstFrameWait.value;
    }
    await Future.delayed(const Duration(seconds: 2));
    final at = player.videoPlayerController?.state.position.inMilliseconds;
    final readReturn = await WpRead.settled(() => WpRead.read(aTag));
    return {
      // the steps that measure were reached: A asking when B came over it,
      // B playing, and the return waited out (whatever it came to)
      'measured': true,
      'readings': {
        'covered': readCovered,
        'afterReturn': readReturn ?? WpRead.unread('neverSettled'),
      },
      'pausedBefore': before ?? 'none',
      'pass':
          aQueryingAtPush &&
          !aAnsweredBeforeB &&
          covered['bOwns'] == true &&
          covered['aOwns'] == false &&
          covered['playing'] == true &&
          back &&
          a.ownsPlayer &&
          player.playerStatus.value.isPlaying &&
          (at ?? 0) > 1000,
      'aQueryingAtPush': aQueryingAtPush,
      'aAnsweredBeforeB': aAnsweredBeforeB,
      'whileCovered': covered,
      'afterReturn': {
        'aOwns': a.ownsPlayer,
        'playing': player.playerStatus.value.isPlaying,
        'firstFrameWait': player.firstFrameWait.value,
        'positionMs': at,
      },
    };
  }

  /// LibrePili: a video paused before its first frame is up shows a play
  /// button, not a spinner that turns for good, and plays from it (the
  /// user's copy, 2026-10-23: a related video at 0:00, its cache full, the
  /// spinner's 重试 opening it paused again). The pause is made the moment
  /// the open starts playing, before a frame can be up; the event log says
  /// who paused.
  static Future<Map<String, dynamic>> _pausedOpen(String bvid) async {
    final start = DateTime.now();
    unawaited(
      PiliScheme.routePushFromUrl(
        bvid.startsWith('http') ? bvid : 'https://www.bilibili.com/video/$bvid',
      ),
    );
    // the page makes the player; its source comes a network answer later
    PlPlayerController? found;
    for (var i = 0; i < 500 && found == null; i++) {
      await Future.delayed(const Duration(milliseconds: 20));
      found = PlPlayerController.instance;
    }
    final player = found;
    if (player == null) return {'pass': false, 'reason': 'no player'};
    var pausedAt = -1;
    final worker = ever<PlayerStatus>(player.playerStatus, (status) {
      if (pausedAt >= 0 || !status.isPlaying) return;
      if (!player.firstFrameWait.value) return;
      pausedAt = DateTime.now().difference(start).inMilliseconds;
      player.pause();
    });
    Element? button() => _findElement(
      (e) => e.widget.key == const ValueKey('pausedBeforeFrame'),
    );
    try {
      // the open, its autoplay, the pause, and long enough that a spinner
      // would still be turning
      for (var i = 0; i < 60 && pausedAt < 0; i++) {
        await Future.delayed(const Duration(milliseconds: 500));
      }
      await Future.delayed(const Duration(seconds: 4));
      final shown = button() != null;
      final waitingBefore = player.firstFrameWait.value;
      final pausedBefore = player.playerStatus.value.name;
      final logged = [
        for (final (_, line) in EventLog.entries(since: start))
          if (line.contains('paused before the first frame')) line,
      ];
      final tapped = await _tap(
        (e) => e.widget.key == const ValueKey('pausedBeforeFrame'),
      );
      await Future.delayed(const Duration(seconds: 4));
      final at = player.videoPlayerController?.state.position.inMilliseconds;
      final playing = player.playerStatus.value.isPlaying;
      return {
        'pass':
            pausedAt >= 0 &&
            shown &&
            waitingBefore &&
            logged.isNotEmpty &&
            tapped &&
            playing &&
            !player.firstFrameWait.value &&
            button() == null &&
            (at ?? 0) > 1000,
        'pausedAtMs': pausedAt,
        'buttonShown': shown,
        'firstFrameWaitWhilePaused': waitingBefore,
        'statusWhilePaused': pausedBefore,
        'logged': logged,
        'tapped': tapped,
        'playingAfter': playing,
        'firstFrameWaitAfter': player.firstFrameWait.value,
        'positionAfterMs': at,
      };
    } finally {
      worker.dispose();
    }
  }

  static Future<Map<String, dynamic>> _historyProbe(
    String bili, {
    required String yt,
    required String paused,
    required int seekTo,
  }) async {
    final result = <String, dynamic>{};
    final fails = <String>[];
    await LocalHistory.setPaused(false);
    await LocalHistory.clear();

    String biliUrl(String s) =>
        s.startsWith('http') ? s : 'https://www.bilibili.com/video/$s';

    VideoDetailController? findVideoPage() {
      try {
        return Get.find<VideoDetailController>(
          tag: Get.parameters['heroTag'] ?? Get.arguments?['heroTag'],
        );
      } catch (_) {
        return null;
      }
    }

    Future<VideoDetailController?> waitVideoPage() async {
      for (var i = 0; i < 180; i++) {
        await Future.delayed(const Duration(milliseconds: 500));
        final page = findVideoPage();
        if (page != null && page.videoState.value) {
          // the player may still be opening the source
          await Future.delayed(const Duration(seconds: 2));
          return page;
        }
      }
      return null;
    }

    int? position(PlPlayerController player) =>
        player.videoPlayerController?.state.position.inMilliseconds;

    /// plays [lead] s, seeks to [seekTo], plays [after] s, pauses; returns
    /// the position at the pause (ms)
    Future<int?> watch(
      PlPlayerController player, {
      int lead = 4,
      int after = 5,
      bool seek = true,
    }) async {
      await player.play();
      await Future.delayed(Duration(seconds: lead));
      if (seek) {
        await player.seekTo(Duration(seconds: seekTo), isSeek: false);
        await player.play();
      }
      await Future.delayed(Duration(seconds: after));
      final at = position(player);
      await player.pause();
      await Future.delayed(const Duration(seconds: 1));
      return at;
    }

    Map<String, dynamic> describe(LocalWatchEntry? e) => {
      if (e != null) ...{
        'key': e.key,
        'platform': e.platform.name,
        'title': e.title,
        'author': e.author,
        'hasCover': e.cover?.isNotEmpty == true,
        'last': e.last,
        'parts': e.parts.length,
        'progress': e.lastPart?.progress,
        'duration': e.lastPart?.duration,
        'page': e.lastPart?.page,
      },
    };

    // ---- bilibili
    await PiliScheme.routePushFromUrl(biliUrl(bili));
    final page = await waitVideoPage();
    if (page == null) {
      return {'pass': false, 'reason': 'bilibili page never became ready'};
    }
    final biliKey = LocalHistory.ugcKey(page.aid);
    final biliCid = page.cid.value;
    final biliAt = await watch(page.plPlayerController);
    Get.back();
    await Future.delayed(const Duration(seconds: 3));
    final biliEntry = LocalHistory.get(biliKey);
    result['bili'] = {
      'aid': page.aid,
      'cid': biliCid,
      'positionAtPause': biliAt,
      'timeLength': page.data.timeLength,
      'entry': describe(biliEntry),
    };
    if (biliEntry == null) {
      fails.add('no bilibili entry');
    } else {
      final progress = biliEntry.lastPart?.progress ?? -1;
      if (biliEntry.platform != LocalHistoryPlatform.bili) {
        fails.add('bilibili platform');
      }
      if (biliEntry.last != '$biliCid') fails.add('bilibili part');
      if (biliEntry.title.isEmpty) fails.add('bilibili title');
      if (biliAt == null || (progress - biliAt).abs() > 3000) {
        fails.add('bilibili progress $progress vs $biliAt');
      }
      if (progress < seekTo * 1000) fails.add('bilibili seek not recorded');
      if ((biliEntry.lastPart?.duration ?? 0) <= 0) {
        fails.add('bilibili duration');
      }
    }

    // ---- YouTube
    final ytId = tryParseYouTubeVideoId(yt) ?? yt;
    unawaited(Get.toNamed('/ytVideo', parameters: {'id': ytId}));
    YtVideoController? ytPage;
    for (var i = 0; i < 180; i++) {
      await Future.delayed(const Duration(milliseconds: 500));
      try {
        ytPage = Get.find<YtVideoController>(tag: ytId);
      } catch (_) {}
      if (ytPage?.stage.value == YtPageStage.ready) break;
    }
    if (ytPage?.stage.value != YtPageStage.ready) {
      Get.back();
      return {
        ...result,
        'pass': false,
        'reason': 'YouTube page never became ready: ${ytPage?.message.value}',
      };
    }
    await Future.delayed(const Duration(seconds: 2));
    final ytAt = await watch(ytPage!.plPlayerController);
    Get.back();
    await Future.delayed(const Duration(seconds: 3));
    final ytEntry = LocalHistory.get(LocalHistory.ytKey(ytId));
    result['yt'] = {
      'id': ytId,
      'positionAtPause': ytAt,
      'entry': describe(ytEntry),
    };
    if (ytEntry == null) {
      fails.add('no YouTube entry');
    } else {
      final progress = ytEntry.lastPart?.progress ?? -1;
      if (ytEntry.platform != LocalHistoryPlatform.yt) {
        fails.add('YouTube platform');
      }
      if (ytEntry.title.isEmpty) fails.add('YouTube title');
      if (ytAt == null || (progress - ytAt).abs() > 3000) {
        fails.add('YouTube progress $progress vs $ytAt');
      }
      if (progress < seekTo * 1000) fails.add('YouTube seek not recorded');
      if ((ytEntry.lastPart?.duration ?? 0) <= 0) {
        fails.add('YouTube duration');
      }
    }
    final order = [for (final e in LocalHistory.entries()) e.key];
    result['order'] = order;
    if (order.length != 2 ||
        order.first != LocalHistory.ytKey(ytId) ||
        order.last != biliKey) {
      fails.add('order $order');
    }

    // ---- 暂停记录
    await LocalHistory.setPaused(true);
    await PiliScheme.routePushFromUrl(biliUrl(paused));
    final pausedPage = await waitVideoPage();
    if (pausedPage == null) {
      fails.add('paused video never became ready');
    } else {
      await watch(pausedPage.plPlayerController, seek: false);
      Get.back();
      await Future.delayed(const Duration(seconds: 3));
    }
    final afterPause = [for (final e in LocalHistory.entries()) e.key];
    result['whilePaused'] = afterPause;
    if (afterPause.length != 2) fails.add('recorded while paused');
    await LocalHistory.setPaused(false);

    // ---- opened again from the entries: resumes where it was left
    Future<int?> firstPosition(PlPlayerController player) async {
      // the player opens at the start point: wait for it to report one
      for (var i = 0; i < 20; i++) {
        final at = position(player);
        if (at != null && at > 0) return at;
        await Future.delayed(const Duration(milliseconds: 500));
      }
      return position(player);
    }

    if (biliEntry != null) {
      LocalHistoryItem.open(biliEntry);
      final again = await waitVideoPage();
      final at = again == null
          ? null
          : await firstPosition(again.plPlayerController);
      if (again != null) Get.back();
      await Future.delayed(const Duration(seconds: 3));
      final saved = biliEntry.lastPart?.progress ?? 0;
      result['biliReopenedAt'] = at;
      if (at == null || (at - saved).abs() > 3000) {
        fails.add('bilibili reopened at $at, saved $saved');
      }
    }
    if (ytEntry != null) {
      LocalHistoryItem.open(ytEntry);
      YtVideoController? again;
      for (var i = 0; i < 180; i++) {
        await Future.delayed(const Duration(milliseconds: 500));
        try {
          again = Get.find<YtVideoController>(tag: ytId);
        } catch (_) {}
        if (again?.stage.value == YtPageStage.ready) break;
      }
      final at = again == null
          ? null
          : await firstPosition(again.plPlayerController);
      if (again != null) Get.back();
      await Future.delayed(const Duration(seconds: 3));
      final saved = ytEntry.lastPart?.progress ?? 0;
      result['ytReopenedAt'] = at;
      if (at == null || (at - saved).abs() > 3000) {
        fails.add('YouTube reopened at $at, saved $saved');
      }
    }

    // ---- the page
    unawaited(Get.toNamed('/history'));
    await Future.delayed(const Duration(seconds: 3));
    final shown = {
      'bili title': biliEntry != null && _seesText(biliEntry.title),
      'yt title': ytEntry != null && _seesText(ytEntry.title),
      'B 站': _seesText(LocalHistoryPlatform.bili.label),
      'YouTube': _seesText(LocalHistoryPlatform.yt.label),
      // no account in a fresh profile: no tabs
      'no account tab': !_seesText('B 站账号'),
    };
    result['page'] = shown;
    for (final MapEntry(:key, :value) in shown.entries) {
      if (!value) fails.add('page: $key');
    }
    Get.back();
    await Future.delayed(const Duration(seconds: 1));

    return {...result, 'pass': fails.isEmpty, 'fails': fails};
  }

  static Future<Map<String, dynamic>> _openYouTube(
    String input,
    int holdSeconds,
  ) async {
    final videoId = tryParseYouTubeVideoId(input) ?? input;
    // NOT awaited: Get.toNamed completes when the page is popped
    unawaited(Get.toNamed('/ytVideo', parameters: {'id': videoId}));
    await Future.delayed(const Duration(seconds: 4));

    final controller = Get.find<YtVideoController>(tag: videoId);
    for (var i = 0; i < holdSeconds && controller.stage.value != .ready; i++) {
      await Future.delayed(const Duration(seconds: 1));
    }
    // the video's language as the menu has it before any transcript: from
    // the platform's tracks alone (a dubbed video's first automatic track
    // was taken for it, 2026-09-29)
    final spokenAtReady = controller.spoken;
    final kinds = <String, int>{};
    for (final t in controller.platformTracks) {
      kinds[t.kind.name] = (kinds[t.kind.name] ?? 0) + 1;
    }
    final player = controller.plPlayerController;
    // autoplay is a user setting; the probe presses play itself so a paused
    // preference cannot be mistaken for a stream that will not run
    await player.play();
    await Future.delayed(const Duration(seconds: 2));
    final first = player.videoPlayerController?.state.position;
    await Future.delayed(Duration(seconds: holdSeconds));
    final second = player.videoPlayerController?.state.position;
    final keys = debugFocusProbe ? await _keyProbe(player) : null;
    final comments = debugCommentsProbe
        ? await _ytCommentsProbe(controller)
        : null;

    // captions are the half that the Invidious route could never deliver
    var captionOk = false;
    if (controller.captions.isNotEmpty) {
      await controller.setCaption(0);
      captionOk = controller.captionIndex.value == 0;
    }

    final advanced =
        first != null &&
        second != null &&
        second > first + const Duration(seconds: 1);

    // leaving the page must stop playback: audio that keeps running after the
    // user has navigated away is the worst kind of "it works"
    Get.back();
    await Future.delayed(const Duration(seconds: 3));
    final afterBack = player.videoPlayerController?.state.position;
    await Future.delayed(const Duration(seconds: 3));
    final afterBack2 = player.videoPlayerController?.state.position;
    final stopped =
        player.videoPlayerController == null ||
        (afterBack != null && afterBack2 != null && afterBack2 == afterBack);

    return {
      'pass':
          controller.stage.value == YtPageStage.ready && advanced && stopped,
      'stage': controller.stage.value.name,
      'message': controller.message.value,
      'title': controller.detail.value?.title,
      'positionBefore': first?.inMilliseconds,
      'positionAfter': second?.inMilliseconds,
      'advanced': advanced,
      'buffer': player.videoPlayerController?.state.buffer.inMilliseconds,
      'captionTracks': controller.captions.length,
      'spokenAtReady': spokenAtReady,
      'trackKinds': kinds,
      'captionShown': captionOk,
      'via': controller.streams?.sourceId,
      // the streams themselves, for probes run against them (--dump-urls)
      if (debugDumpUrls) 'audioUrlFull': controller.streams?.audioUrl,
      'stoppedOnLeave': stopped,
      'positionAfterBack': afterBack?.inMilliseconds,
      'positionAfterBack2': afterBack2?.inMilliseconds,
      'keys': ?keys,
      'comments': ?comments,
    };
  }

  /// LibrePili: drives the YouTube data layer against the live service.
  ///
  /// The client identities in `yt_identity.dart` are documented as rotting:
  /// the offline fixture tests cannot notice when YouTube changes its mind,
  /// so this asks the real thing before the layer is wired to the player.
  /// `--quality-codecs <BV… | YouTube id>`: for every quality the list
  /// offers, the codecs it comes in, the one the player would pick, and
  /// whether the list marks it 「软解码」 on this device. Anonymous, like
  /// the app's own requests unless login mode is on.
  static Future<Map<String, dynamic>> _qualityCodecs(String input) async {
    // the start's own check runs unawaited; the answer is wanted here
    await CodecSupport.check();
    final hardware = CodecSupport.hardware;
    final hardwareDecoding = CodecSupport.hardwareDecodingOn;
    final result = <String, dynamic>{
      'hardware': {for (final e in hardware.entries) e.key.name: e.value},
      'hardwareDecodingOn': hardwareDecoding,
      'av1Hardware': GStorage.setting.get(SettingBoxKey.av1Hardware),
      'preferCodecs': [for (final c in Pref.preferCodecs) c.name],
    };
    final bv = IdUtils.bvRegex.firstMatch(input)?.group(0);
    if (bv != null) {
      final intro = await VideoHttp.videoIntro(bvid: bv);
      final cid = intro.dataOrNull?.cid;
      if (cid == null) return {...result, 'pass': false, 'reason': 'no cid'};
      Future<PlayUrlModel?> play(int qn) async => (await VideoHttp.videoUrl(
        bvid: bv,
        cid: cid,
        qn: qn,
        tryLook: true,
        videoType: VideoType.ugc,
      )).dataOrNull;
      // the page's two requests: the best, then what it left out below it
      final data = await play(VideoQuality.hdrVivid.code);
      final videos = data?.dash?.video;
      if (data == null || videos == null) {
        return {...result, 'pass': false, 'reason': 'no dash'};
      }
      final missing = data.missingVideoQualityBelowHighest;
      if (missing != -1) videos.merge((await play(missing))?.dash?.video);
      final preference = [for (final c in Pref.preferCodecs) c.codes];
      final software = biliSoftwareQualities(
        videos: videos,
        preference: preference,
        hardware: hardware,
        hardwareDecoding: hardwareDecoding,
      );
      final byQuality = <int, List<String>>{};
      for (final v in videos) {
        (byQuality[v.id] ??= []).add(v.codecs ?? '?');
      }
      result
        ..['bvid'] = bv
        ..['title'] = intro.dataOrNull?.title
        ..['supportFormats'] = [
          for (final f in data.supportFormats ?? const <FormatItem>[])
            {'quality': f.quality, 'desc': f.newDesc, 'codecs': f.codecs},
        ]
        ..['qualities'] = [
          for (final MapEntry(key: qa, value: offered) in byQuality.entries)
            {
              'quality': qa,
              'desc': VideoQuality.fromCode(qa).desc,
              'offered': offered,
              'picked': pickCodec(offered, preference),
              'software': software.contains(qa),
              'hardwareAlternative': ?hardwareAlternative(
                offered: offered,
                preference: preference,
                hardware: hardware,
              ),
            },
        ];
      return {...result, 'pass': true};
    }
    final videoId = tryParseYouTubeVideoId(input) ?? input;
    final router = YtSourceRouter(YtDirectSource.create());
    final detail = await router.run((s) => s.detail(videoId));
    final formats = detail.value?.formats;
    if (formats == null) {
      return {...result, 'pass': false, 'reason': detail.verdict.toString()};
    }
    final heights = <int>{
      for (final f in formats)
        if (f.isVideo && f.isPlayable && f.height != null) f.height!,
    }.toList()..sort((a, b) => b.compareTo(a));
    final software = ytSoftwareHeights(
      formats: formats,
      heights: heights,
      hardware: hardware,
      hardwareDecoding: hardwareDecoding,
    );
    result
      ..['videoId'] = videoId
      ..['title'] = detail.value?.title
      ..['heights'] = [
        for (final h in heights)
          {
            'height': h,
            'offered': {
              for (final f in formats)
                if (f.isVideo && f.isPlayable && f.height == h) f.codecFamily,
            }.toList(),
            'picked': switch (selectYtVideoFormat(
              formats,
              YtFormatPreference(maxHeight: h),
            )) {
              final f? => '${f.codec} ${f.width}x${f.height}',
              null => null,
            },
            'software': software.contains(h),
          },
      ];
    return {...result, 'pass': true};
  }

  /// See `--yt-seek`: passes when the playhead is where it was sent (or on
  /// from there) [sampleFor] s later, not at the end.
  static Future<Map<String, dynamic>> _ytSeek(
    String input, {
    required int seekTo,
    required int sampleFor,
    bool paused = false,
  }) async {
    final id = tryParseYouTubeVideoId(input) ?? input;
    // from the tap to a page that can play: the bot wall found and the
    // fallback's instance resolved, when it comes to that
    final opening = Stopwatch()..start();
    unawaited(Get.toNamed('/ytVideo', parameters: {'id': id}));
    YtVideoController? page;
    for (var i = 0; i < 900; i++) {
      await Future.delayed(const Duration(milliseconds: 100));
      try {
        page = Get.find<YtVideoController>(tag: id);
      } catch (_) {}
      if (page?.stage.value == YtPageStage.ready) break;
    }
    final readyMs = opening.elapsedMilliseconds;
    if (page?.stage.value != YtPageStage.ready) {
      Get.back();
      return {
        'pass': false,
        'reason': 'YouTube page never became ready: ${page?.message.value}',
      };
    }
    final player = page!.plPlayerController;
    await player.play();
    await Future.delayed(const Duration(seconds: 6));
    final source = player.dataSource;
    String line() =>
        '${player.position.value}/${player.duration.value} s '
        '${player.playerStatus.value.name} buffered ${player.buffered.value}';
    if (paused) {
      await player.pause();
      await Future.delayed(const Duration(seconds: 1));
    }
    final before = line();
    await player.seekTo(Duration(seconds: seekTo), isSeek: false);
    final samples = <String>[];
    // paused, it is still paused there when played again
    var held = !paused;
    for (var i = 1; i <= sampleFor; i++) {
      await Future.delayed(const Duration(seconds: 1));
      samples.add('$i s: ${line()}');
      if (paused && i == sampleFor ~/ 2) {
        held =
            player.playerStatus.isPaused &&
            (player.position.value - seekTo).abs() <= 2;
        await player.play();
        samples.add('play');
      }
    }
    final at = player.position.value;
    final total = player.duration.value;
    final ended = player.playerStatus.isCompleted || at >= total - 2;
    Get.back();
    await Future.delayed(const Duration(seconds: 2));
    final pass =
        held && !ended && at >= seekTo - 2 && at <= seekTo + sampleFor + 2;
    return {
      'pass': pass,
      'id': id,
      // through the relay (loopback) or straight from the host
      'readyMs': readyMs,
      'videoHost': source is NetworkSource
          ? Uri.tryParse(source.videoSource)?.host
          : null,
      'before': before,
      'seekTo': seekTo,
      'samples': samples,
      if (!pass)
        'reason': ended
            ? 'sent to the end'
            : !held
            ? 'not paused at $seekTo s when played again'
            : 'at $at s, not where it was sent ($seekTo s)',
    };
  }

  /// See `--yt-step-down`.
  static Future<Map<String, dynamic>> _ytStepDown(
    String input, {
    required int stepAt,
    required int sampleFor,
  }) async {
    final start = DateTime.now();
    final id = tryParseYouTubeVideoId(input) ?? input;
    unawaited(Get.toNamed('/ytVideo', parameters: {'id': id}));
    YtVideoController? page;
    for (var i = 0; i < 900; i++) {
      await Future.delayed(const Duration(milliseconds: 100));
      try {
        page = Get.find<YtVideoController>(tag: id);
      } catch (_) {}
      if (page?.stage.value == YtPageStage.ready) break;
    }
    if (page?.stage.value != YtPageStage.ready) {
      Get.back();
      return {
        'pass': false,
        'reason': 'YouTube page never became ready: ${page?.message.value}',
      };
    }
    final player = page!.plPlayerController;
    if (!player.playerStatus.isPlaying) await player.play();
    await Future.delayed(Duration(seconds: stepAt));
    // as in the user's copy: well ahead when the step came (19 s there). A
    // step with next to nothing ahead is reopened, rightly
    var ahead = 0;
    for (var i = 0; i < 90; i++) {
      ahead = player.buffered.value - player.position.value;
      if (ahead >= 12) break;
      await Future.delayed(const Duration(seconds: 1));
    }
    if (ahead < 12) {
      Get.back();
      return {
        'pass': false,
        'reason': 'never 12 s buffered ahead (last $ahead s)',
      };
    }
    final source = player.dataSource;
    final host = source is NetworkSource
        ? Uri.tryParse(source.videoSource)?.host
        : null;
    final heightBefore = page.maxHeight.value;
    String line() =>
        '${player.position.value} s ${player.playerStatus.value.name}'
        '${player.isBuffering.value ? ' buffering' : ''} '
        'buffered ${player.buffered.value} · ${page!.maxHeight.value}p';
    final before = line();
    final positionBefore = player.position.value;
    // every request from the first byte on: the second player's, not the
    // first's one long read already under way
    YtStreamRelay.debugRefuseFrom = 1;
    YtStreamRelay.debugRefuseWith = 429;
    YtStreamRelay.debugRefuseTimes = 4;
    final stepped = DateTime.now();
    unawaited(player.debugStepDown());
    final samples = <String>[];
    var still = 0;
    var last = player.position.value;
    var askedAgain = false;
    for (var i = 1; i <= sampleFor; i++) {
      await Future.delayed(const Duration(seconds: 1));
      final now = player.position.value;
      if (now == last || player.isBuffering.value) still++;
      last = now;
      samples.add('$i s: ${line()}');
      // a page that keeps the quality once first (delivered enough): asked
      // again, as a second slow spell within 2 min is
      if (!askedAgain &&
          i == 2 &&
          EventLog.entries(
            since: stepped,
          ).any((e) => e.$2.contains('quality kept'))) {
        askedAgain = true;
        samples.add('quality kept once: asked again');
        unawaited(player.debugStepDown());
      }
    }
    final events = [
      for (final (_, line) in EventLog.entries(since: start)) line,
    ];
    final stepEvents = [
      for (final (_, line) in EventLog.entries(since: stepped)) line,
    ];
    final heightAfter = page.maxHeight.value;
    final advanced = player.position.value - positionBefore;
    Get.back();
    await Future.delayed(const Duration(seconds: 2));
    final relayed = host == '127.0.0.1';
    final steppedDown = stepEvents.any((e) => e.contains('quality down to'));
    final kept = stepEvents.any((e) => e.contains('step down dropped'));
    final reopened = stepEvents.any(
      (e) => e.contains('no second player took over, opening the new streams'),
    );
    // the relay's own refusal, or the companion's: a real one came first
    // on 2026-11-06, as in the user's copy
    final refused = stepEvents.any(
      (e) => e.contains('[relay]') && e.contains(': 429'),
    );
    final pass =
        relayed &&
        steppedDown &&
        refused &&
        kept &&
        !reopened &&
        heightAfter == heightBefore &&
        still <= 2;
    return {
      'pass': pass,
      'id': id,
      'videoHost': host,
      'relayed': relayed,
      'steppedDown': steppedDown,
      'askedAgain': askedAgain,
      'refused': refused,
      'kept': kept,
      'reopened': reopened,
      'aheadAtStep': ahead,
      'heightBefore': heightBefore,
      'heightAfter': heightAfter,
      'advancedSeconds': advanced,
      'stillSeconds': still,
      'before': before,
      'samples': samples,
      'stepEvents': stepEvents,
      if (!pass)
        'reason': !relayed
            ? 'not through the relay ($host): nothing to refuse'
            : !steppedDown
            ? 'the page made no step down'
            : !refused
            ? 'the second player was not refused'
            : reopened
            ? 'reopened on the new streams'
            : !kept
            ? 'the streams playing were not kept'
            : heightAfter != heightBefore
            ? 'height $heightAfter, not put back to $heightBefore'
            : 'stood still $still s',
      'events': events,
    };
  }

  /// See `--yt-dry-hold`.
  static Future<Map<String, dynamic>> _ytDryHold(String input) async {
    final start = DateTime.now();
    final id = tryParseYouTubeVideoId(input) ?? input;
    unawaited(Get.toNamed('/ytVideo', parameters: {'id': id}));
    YtVideoController? page;
    for (var i = 0; i < 900; i++) {
      await Future.delayed(const Duration(milliseconds: 100));
      try {
        page = Get.find<YtVideoController>(tag: id);
      } catch (_) {}
      if (page?.stage.value == YtPageStage.ready) break;
    }
    List<String> events() => [
      for (final (_, line) in EventLog.entries(since: start)) line,
    ];
    if (page?.stage.value != YtPageStage.ready) {
      Get.back();
      return {
        'pass': false,
        'reason': 'YouTube page never became ready: ${page?.message.value}',
        'events': events(),
      };
    }
    final player = page!.plPlayerController;
    if (!player.playerStatus.isPlaying) await player.play();
    double? mpvAt() =>
        (player.videoPlayerController?.state.position.inMilliseconds ?? 0) /
        1000;
    final dryLine = RegExp(
      r'a track ran dry: playhead ([\d.]+) s, cache to ([\d.]+) s',
    );
    DateTime? dryAt;
    double? playhead, cacheEnd;
    for (var i = 0; i < 1800 && dryAt == null; i++) {
      await Future.delayed(const Duration(milliseconds: 100));
      for (final (at, line) in EventLog.entries(since: start)) {
        if (dryLine.firstMatch(line) case final m?) {
          dryAt = at;
          playhead = double.parse(m.group(1)!);
          cacheEnd = double.parse(m.group(2)!);
          break;
        }
      }
    }
    if (dryAt == null) {
      Get.back();
      return {
        'pass': false,
        'reason': 'no track ran dry in 180 s',
        'events': events(),
      };
    }
    // where mpv's playhead goes once the watch has seen it: standing while
    // held, on with the sound as before
    await Future.delayed(const Duration(milliseconds: 300));
    final first = mpvAt();
    await Future.delayed(const Duration(seconds: 3));
    final then = mpvAt();
    final ran = first != null && then != null ? then - first : null;
    // where the next source would open: what the page's failover asks at
    final askedAt = player.resumePosition.inMilliseconds / 1000;
    final held = EventLog.entries(
      since: dryAt,
    ).any((e) => e.$2.contains('where the picture stopped'));
    final heldNow = player.heldAtPicture;
    SmartDialog.dismiss(tag: 'failure:视频无法播放');
    Get.back();
    await Future.delayed(const Duration(seconds: 2));
    final stood = ran != null && ran.abs() < 0.5;
    final fromPicture = askedAt <= cacheEnd! + 0.5;
    final pass = held && stood && fromPicture;
    return {
      'pass': pass,
      'id': id,
      'dryAfterSeconds': dryAt.difference(start).inMilliseconds / 1000,
      'playheadAtDry': playhead,
      'cacheEndAtDry': cacheEnd,
      'held': held,
      'heldAtTheEnd': heldNow,
      'mpvRanSecondsIn3': ran,
      'resumeAt': askedAt,
      if (!pass)
        'reason': !held
            ? 'not held'
            : !stood
            ? 'the playhead went on $ran s in 3 s'
            : 'the next source would open at $askedAt s, the picture stopped at '
                  '$cacheEnd s',
      'events': events(),
    };
  }

  /// See `--yt-first-open-fails`.
  static Future<Map<String, dynamic>> _ytFirstOpenFails(
    String input, {
    required int sampleFor,
  }) async {
    final start = DateTime.now();
    final id = tryParseYouTubeVideoId(input) ?? input;
    unawaited(Get.toNamed('/ytVideo', parameters: {'id': id}));
    YtVideoController? page;
    for (var i = 0; i < 900; i++) {
      await Future.delayed(const Duration(milliseconds: 100));
      try {
        page = Get.find<YtVideoController>(tag: id);
      } catch (_) {}
      if (page?.stage.value == YtPageStage.ready) break;
    }
    List<String> events() => [
      for (final (at, line) in EventLog.entries(since: start))
        '${at.difference(start).inMilliseconds / 1000} $line',
    ];
    if (page?.stage.value != YtPageStage.ready) {
      Get.back();
      return {
        'pass': false,
        'reason': 'YouTube page never became ready: ${page?.message.value}',
        'events': events(),
      };
    }
    final ready = DateTime.now();
    final player = page!.plPlayerController;
    if (!player.playerStatus.isPlaying) await player.play();
    double? fps() {
      final mpv = player.videoPlayerController;
      if (mpv is! NativePlayer) return null;
      try {
        return double.tryParse(mpv.getProperty('estimated-vf-fps'));
      } catch (_) {
        return null;
      }
    }

    final samples = <String>[];
    double? playingAfter;
    int? firstAt;
    for (var i = 1; i <= sampleFor * 4; i++) {
      await Future.delayed(const Duration(milliseconds: 250));
      final at = player.position.value;
      final f = fps();
      if (i % 4 == 0) {
        samples.add(
          '${i / 4} s: $at s ${player.playerStatus.value.name}'
          '${player.isBuffering.value ? ' buffering' : ''} '
          'buffered ${player.buffered.value} fps $f',
        );
      }
      if (!player.isBuffering.value && (f ?? 0) > 0) {
        firstAt ??= at;
        if (at >= firstAt + 1) {
          playingAfter = DateTime.now().difference(ready).inMilliseconds / 1000;
          break;
        }
      } else {
        firstAt = null;
      }
    }
    final failed = EventLog.entries(
      since: start,
    ).where((e) => e.$2.contains('502 (self-test')).length;
    SmartDialog.dismiss(tag: 'failure:视频无法播放');
    Get.back();
    await Future.delayed(const Duration(seconds: 2));
    final pass =
        failed >= 1 &&
        playingAfter != null &&
        (PlPlayerController.debugOldOpenFailure || playingAfter <= 15);
    return {
      'pass': pass,
      'id': id,
      'old': PlPlayerController.debugOldOpenFailure,
      'firstRequestsFailed': failed,
      'playingAfterSeconds': playingAfter,
      'samples': samples,
      if (!pass)
        'reason': failed == 0
            ? 'no first request was failed'
            : playingAfter == null
            ? 'not playing $sampleFor s after the page was ready'
            : 'playing only after $playingAfter s',
      'events': events(),
    };
  }

  /// See `--yt-host-refused`.
  static Future<Map<String, dynamic>> _ytHostRefused(
    String input, {
    required int refuseAt,
    required int sampleFor,
  }) async {
    final start = DateTime.now();
    final id = tryParseYouTubeVideoId(input) ?? input;
    unawaited(Get.toNamed('/ytVideo', parameters: {'id': id}));
    YtVideoController? page;
    for (var i = 0; i < 900; i++) {
      await Future.delayed(const Duration(milliseconds: 100));
      try {
        page = Get.find<YtVideoController>(tag: id);
      } catch (_) {}
      if (page?.stage.value == YtPageStage.ready) break;
    }
    List<String> events() => [
      for (final (at, line) in EventLog.entries(since: start))
        '${at.difference(start).inMilliseconds / 1000} $line',
    ];
    if (page?.stage.value != YtPageStage.ready) {
      Get.back();
      return {
        'pass': false,
        'reason': 'YouTube page never became ready: ${page?.message.value}',
        'events': events(),
      };
    }
    final player = page!.plPlayerController;
    if (!player.playerStatus.isPlaying) await player.play();
    // the video stream's upstream: the relay names it in the path
    String? hostNow() {
      final source = player.dataSource;
      if (source is! NetworkSource) return null;
      final uri = Uri.tryParse(source.videoSource);
      if (uri == null) return null;
      if (uri.host != '127.0.0.1') return uri.host;
      final segments = uri.pathSegments;
      return segments.length >= 2 ? segments[1] : null;
    }

    double? fps() {
      final mpv = player.videoPlayerController;
      if (mpv is! NativePlayer) return null;
      try {
        return double.tryParse(mpv.getProperty('estimated-vf-fps'));
      } catch (_) {
        return null;
      }
    }

    for (var i = 0; i < 600; i++) {
      if (player.position.value >= refuseAt && !player.isBuffering.value) {
        break;
      }
      await Future.delayed(const Duration(milliseconds: 100));
    }
    final host = hostNow();
    if (host == null || host == '127.0.0.1' || !host.contains('.')) {
      Get.back();
      return {
        'pass': false,
        'reason': 'no upstream host to refuse ($host)',
        'events': events(),
      };
    }
    if (host.endsWith('googlevideo.com')) {
      Get.back();
      return {
        'pass': false,
        'reason': 'served by googlevideo directly ($host): no companion',
        'events': events(),
      };
    }
    final from = player.position.value;
    YtStreamRelay.debugRefuseHost = host;
    final reopened = DateTime.now();
    player.onReopen?.call();
    final samples = <String>[];
    double? recoveredAfter;
    String? recoveredOn;
    int? firstAt;
    for (var i = 1; i <= sampleFor * 4; i++) {
      await Future.delayed(const Duration(milliseconds: 250));
      final now = hostNow();
      final f = fps();
      final at = player.position.value;
      if (i % 4 == 0) {
        samples.add(
          '${i / 4} s: $at s ${player.playerStatus.value.name}'
          '${player.isBuffering.value ? ' buffering' : ''} '
          'buffered ${player.buffered.value} on $now fps $f',
        );
      }
      final elsewhere = now != null && now != host;
      if (elsewhere &&
          !player.isBuffering.value &&
          player.playerStatus.isPlaying &&
          (f ?? 0) > 0) {
        // playing on from where it was, not only open
        firstAt ??= at;
        if (at >= firstAt + 1) {
          recoveredAfter =
              DateTime.now().difference(reopened).inMilliseconds / 1000;
          recoveredOn = now;
          break;
        }
      } else {
        firstAt = null;
      }
    }
    YtStreamRelay.debugRefuseHost = null;
    final resumedAt = player.position.value;
    final log = [
      for (final (at, line) in EventLog.entries(since: reopened))
        if (line.contains('403') ||
            line.contains('another host') ||
            line.contains('new stream URLs') ||
            line.contains('asking for new ones') ||
            line.contains('set aside'))
          '${at.difference(reopened).inMilliseconds / 1000} $line',
    ];
    final byHost = log.any((l) => l.contains('play URLs refused (403) by '));
    SmartDialog.dismiss(tag: 'failure:视频无法播放');
    Get.back();
    await Future.delayed(const Duration(seconds: 2));
    final pass =
        recoveredAfter != null &&
        recoveredAfter <= 8 &&
        (PlPlayerController.debugOldRefusal || byHost);
    return {
      'pass': pass,
      'id': id,
      'old': PlPlayerController.debugOldRefusal,
      'refusedHost': host,
      'reopenedAt': from,
      'recoveredAfterSeconds': recoveredAfter,
      'recoveredOn': recoveredOn,
      'resumedAt': resumedAt,
      'byHost': byHost,
      'log': log,
      'samples': samples,
      if (!pass)
        'reason': recoveredAfter == null
            ? 'not playing on another host in $sampleFor s'
            : recoveredAfter > 8
            ? 'another host played only after $recoveredAfter s'
            : 'switched without the refusal taken for the host\'s',
      'events': events(),
    };
  }

  /// See `--preview-sheet`.
  static Future<Map<String, dynamic>> _previewSheet(String file) async {
    final folder = path.dirname(file);
    final base = path.basenameWithoutExtension(file);
    var told = 0;
    final result = await PreviewSheet.write(
      video: file,
      folder: folder,
      base: base,
      progress: (done, total) => told++,
    );
    final index = File(path.join(folder, '$base${PreviewSheet.jsonSuffix}'));
    if (result == null || !index.existsSync()) {
      return {'pass': false, 'reason': 'nothing written', 'result': result};
    }
    final json = jsonDecode(index.readAsStringSync()) as Map<String, dynamic>;
    final sheets = json['sheets'] as List;
    final asked = PreviewSheet.times((json['duration'] as num).toDouble());
    final taken = [
      for (final s in sheets)
        for (final f in s['frames'] as List) (f['t'] as num).toDouble(),
    ];
    var worst = 0.0;
    for (final (i, t) in taken.indexed) {
      if (i < asked.length) worst = math.max(worst, (t - asked[i]).abs());
    }
    final there = sheets.every(
      (s) => File(path.join(folder, s['file'] as String)).existsSync(),
    );
    return {
      'pass':
          taken.length == asked.length &&
          worst < 0.25 &&
          there &&
          told == asked.length,
      'result': result,
      'asked': asked.length,
      'taken': taken.length,
      'worstOffset': worst,
      'progressTold': told,
      'index': json,
    };
  }

  /// See `--yt-gate-put`.
  static Future<Map<String, dynamic>> _ytGatePut(String input) async {
    final start = DateTime.now();
    final id = tryParseYouTubeVideoId(input) ?? input;
    const gated = 'https://yt.chocolatemoo53.com';
    final asked = <String>[];
    final before = YtInvidiousSource.passGate;
    YtInvidiousSource.passGate = (watch, {required interactive}) async {
      asked.add('${watch.host} interactive=$interactive');
      // the viewer closing it
      await Future.delayed(const Duration(milliseconds: 300));
      return null;
    };
    try {
      unawaited(Get.toNamed('/ytVideo', parameters: {'id': id}));
      YtVideoController? page;
      for (var i = 0; i < 900; i++) {
        await Future.delayed(const Duration(milliseconds: 100));
        try {
          page = Get.find<YtVideoController>(tag: id);
        } catch (_) {}
        if (page != null && page.stage.value != YtPageStage.loading) break;
      }
      if (page == null) {
        return {'pass': false, 'reason': 'no YouTube page'};
      }
      final askedBefore = asked.length;
      // only the gated one left: set aside for its gate, as the walk leaves it
      YtInvidiousSource.shared.restore({
        'benched': {
          gated: {
            'until': DateTime.now()
                .add(const Duration(hours: 1))
                .millisecondsSinceEpoch,
            'why': 'invidious:gate:Invidious',
          },
        },
      });
      const verdict = YtVerdict(
        YtCause.transient,
        'invidious:no-instance-served',
        'self-test: every other instance asked',
      );
      page.debugFail(verdict);
      await Future.delayed(const Duration(seconds: 2));
      final afterFirst = asked.length - askedBefore;
      final buttons = [...page.gatedHosts];
      page.debugFail(verdict);
      await Future.delayed(const Duration(seconds: 2));
      final afterSecond = asked.length - askedBefore;
      Get.back();
      await Future.delayed(const Duration(seconds: 2));
      final put = afterFirst == 1 && asked.last.contains('interactive=true');
      final pass = put && afterSecond == 1 && buttons.contains(gated);
      return {
        'pass': pass,
        'asked': asked,
        'askedOnTheFirstFailure': afterFirst,
        'askedInAll': afterSecond,
        'buttons': buttons,
        if (!pass)
          'reason': !buttons.contains(gated)
              ? 'the gated host was not offered'
              : !put
              ? 'not put to the viewer at once ($afterFirst asked)'
              : 'put again on the second failure ($afterSecond asked)',
        'events': [
          for (final (_, line) in EventLog.entries(since: start)) line,
        ],
      };
    } finally {
      YtInvidiousSource.passGate = before;
    }
  }

  /// See `--yt-gate-pass`.
  static Future<Map<String, dynamic>> _ytGatePass(
    String host,
    String videoId,
  ) async {
    final start = DateTime.now();
    final base = host.startsWith('https://') ? host : 'https://$host';
    final watch = Uri.parse(base).resolve('/watch?v=$videoId');
    final clock = Stopwatch()..start();
    final pass = await InvidiousGate.pass(watch, interactive: false);
    final passMs = clock.elapsedMilliseconds;
    final before = YtInvidiousSource.passGate;
    YtInvidiousSource.passGate = InvidiousGate.pass;
    final source = YtInvidiousSource(hosts: [base]);
    try {
      clock
        ..reset()
        ..start();
      final r = await source.detail(videoId);
      return {
        'pass': r.ok,
        'instance': base,
        'through': pass != null,
        'passMs': passMs,
        // names and lengths only: the values are the gate's tokens
        if (pass != null) ...{
          'userAgent': pass.userAgent,
          'headers': pass.headers.keys.toList(),
          'secChUa': pass.headers['sec-ch-ua'],
          'cookies': [
            for (final c in pass.cookies)
              '${c.name} (${c.value.length}) ${c.domain} until ${c.until}',
          ],
        },
        'detailOk': r.ok,
        'detailMs': clock.elapsedMilliseconds,
        'verdict': r.ok ? null : r.verdict.toString(),
        'gatedHosts': source.gatedHosts,
        'events': [
          for (final (_, line) in EventLog.entries(since: start)) line,
        ],
      };
    } finally {
      YtInvidiousSource.passGate = before;
    }
  }

  /// See `--give-up`.
  static Future<Map<String, dynamic>> _giveUp(
    String target, {
    required int watchFor,
  }) async {
    final start = DateTime.now();
    final cut = _CuttingProxy(2 << 20, oneHost: false, refuseWith: 429);
    await cut.start();
    PlPlayerController.debugWrapAll = cut.wrap;
    try {
      await PiliScheme.routePushFromUrl(target);
      await Future.delayed(const Duration(seconds: 3));
      final page = Get.find<VideoDetailController>(
        tag: Get.parameters['heroTag'] ?? Get.arguments?['heroTag'],
      );
      final player = page.plPlayerController;
      for (var i = 0; i < 40 && !page.videoState.value; i++) {
        await Future.delayed(const Duration(seconds: 1));
      }
      if (!player.playerStatus.isPlaying) await player.play();
      DateTime? failedAt;
      for (var i = 0; i < 180 && failedAt == null; i++) {
        await Future.delayed(const Duration(seconds: 1));
        for (final (at, line) in EventLog.entries(since: start)) {
          if (line.contains('[failure]') && line.contains('视频无法播放')) {
            failedAt = at;
            break;
          }
        }
      }
      if (failedAt == null) {
        Get.back();
        return {
          'pass': false,
          'reason': '视频无法播放 not reached in 180 s',
          'requests': cut.requests.length,
          'events': [
            for (final (_, line) in EventLog.entries(since: start)) line,
          ],
        };
      }
      final requestsAtFailure = cut.requests.length;
      await Future.delayed(Duration(seconds: watchFor));
      final after = [
        for (final (_, line) in EventLog.entries(since: failedAt)) line,
      ];
      bool step(String e) =>
          e.contains('stream failed:') ||
          e.contains('still not playing') ||
          e.contains('no other CDN') ||
          e.contains('new stream URLs') ||
          e.contains('reopen at');
      final steps = after.where(step).toList();
      final told = after.any(
        (e) => e.contains('told the viewer it cannot play'),
      );
      final requestsAfter = cut.requests.length - requestsAtFailure;
      SmartDialog.dismiss(tag: 'failure:视频无法播放');
      Get.back();
      await Future.delayed(const Duration(seconds: 2));
      final pass = steps.isEmpty && requestsAfter == 0;
      return {
        'pass': pass,
        'failedAfterSeconds': failedAt.difference(start).inSeconds,
        'watchedSeconds': watchFor,
        'stepsAfter': steps.length,
        'requestsAfter': requestsAfter,
        'told': told,
        'steps': steps.take(20).toList(),
        if (!pass)
          'reason':
              '${steps.length} steps and $requestsAfter stream requests '
              'in $watchFor s after 视频无法播放',
        'events': [
          for (final (_, line) in EventLog.entries(since: start)) line,
        ],
      };
    } finally {
      PlPlayerController.debugWrapAll = null;
      await cut.close();
    }
  }

  static Future<Map<String, dynamic>> _youtube(String input) async {
    final videoId = tryParseYouTubeVideoId(input) ?? input;
    final source = YtDirectSource.create();
    final router = YtSourceRouter(source);
    final result = <String, dynamic>{'videoId': videoId};
    try {
      final detail = await router.run((s) => s.detail(videoId));
      result['detailOk'] = detail.ok;
      result['detailVerdict'] = detail.verdict.toString();
      if (detail.value case final d?) {
        result
          ..['title'] = d.title
          ..['author'] = d.author
          ..['durationSec'] = d.duration.inSeconds
          ..['formats'] = d.formats.length
          ..['captionTracks'] = [
            for (final c in d.captionTracks) c.languageCode,
          ]
          ..['isLive'] = d.isLive;
      }

      final streams = await router.run((s) => s.streams(videoId));
      result['streamsOk'] = streams.ok;
      result['streamsVerdict'] = streams.verdict.toString();
      if (streams.value case final pair?) {
        result
          ..['via'] = pair.sourceId
          ..['expiresInMin'] = pair.expiresIn.inMinutes
          ..['videoHost'] = Uri.tryParse(pair.videoUrl)?.host
          ..['audioHost'] = Uri.tryParse(pair.audioUrl)?.host
          ..['videoItag'] = pair.video?.itag
          ..['audioItag'] = pair.audio?.itag
          ..['edlLength'] = pair.edl.length;
        // the streams are only useful if they actually serve bytes
        result['videoServes'] = await _headOk(pair.videoUrl);
        result['audioServes'] = await _headOk(pair.audioUrl);
        // the player carries bilibili's Referer/UA globally; googlevideo has
        // to tolerate them or the YouTube path needs per-source headers
        result['videoServesWithBiliHeaders'] = await _headOk(
          pair.videoUrl,
          referer: HttpString.baseUrl,
          userAgent: BrowserUa.pc,
        );
      }

      final captions = await router.run((s) => s.captionTracks(videoId));
      result['captionsOk'] = captions.ok;
      if (captions.value case final tracks? when tracks.isNotEmpty) {
        final content = await router.run(
          (s) => s.captionContent(tracks.first),
        );
        result
          ..['captionLang'] = tracks.first.languageCode
          ..['captionOk'] = content.ok
          ..['captionBytes'] = content.value?.length ?? 0;
      }
      result['pass'] =
          detail.ok &&
          streams.ok &&
          result['videoServes'] == true &&
          result['audioServes'] == true;
    } catch (e, stack) {
      result
        ..['pass'] = false
        ..['error'] = '$e'
        ..['stack'] = '$stack';
    }
    return result;
  }

  /// A range request for the first bytes: a signed URL that parses but does
  /// not serve is the failure worth catching here.
  static Future<bool> _headOk(
    String url, {
    String? referer,
    String? userAgent,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    if (userAgent != null) client.userAgent = userAgent;
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=0-1024');
      if (referer != null) {
        request.headers.set(HttpHeaders.refererHeader, referer);
      }
      final response = await request.close();
      await response.drain<void>();
      return response.statusCode == 206 || response.statusCode == 200;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  /// LibrePili: what the player can actually tell us about how the stream is
  /// arriving, sampled once a second against a real source.
  ///
  /// Automatic quality switching needs a health signal; this reports which
  /// mpv properties exist in media_kit's build and how they move, so the
  /// policy is written against measurements instead of assumptions.
  static Future<Map<String, dynamic>> _probePlayback(
    String url,
    int seconds,
  ) async {
    const names = [
      'cache-speed',
      'demuxer-cache-time',
      'demuxer-cache-duration',
      'paused-for-cache',
      'video-bitrate',
      'audio-bitrate',
    ];
    final player = await Player.create(
      configuration: PlayerConfiguration(
        logLevel: MPVLogLevel.error,
        // muted unless the run asked for sound (see selfTestSound)
        options: {
          if (!selfTestSound) 'mute': 'yes',
          // the 设置代理 setting, as the player has it (AppProxy.mpvFor)
          'http-proxy': AppProxy.mpvFor(url),
        },
      ),
    );
    final native = player;
    final samples = <Map<String, dynamic>>[];
    try {
      native
        ..setProperty('cache', 'yes')
        ..setProperty('cache-secs', '16');
      player.setMediaHeader(
        userAgent: BrowserUa.pc,
        referer: HttpString.baseUrl,
      );
      await player.open(Media(url));
      for (var i = 0; i < seconds; i++) {
        await Future.delayed(const Duration(seconds: 1));
        samples.add({
          'at': i + 1,
          'position': player.state.position.inMilliseconds,
          'buffer': player.state.buffer.inMilliseconds,
          'buffering': player.state.buffering,
          for (final name in names) name: native.getProperty(name),
        });
      }
    } finally {
      await player.dispose();
    }

    final available = <String>[];
    final missing = <String>[];
    for (final name in names) {
      final any = samples.any(
        (s) => (s[name] as String?)?.isNotEmpty ?? false,
      );
      (any ? available : missing).add(name);
    }
    return {
      'pass': samples.isNotEmpty && available.isNotEmpty,
      'available': available,
      'missing': missing,
      'samples': samples,
    };
  }

  /// LibrePili: fetches the recogniser's models for real, against the real
  /// URLs, into a throwaway directory — the one part of the pipeline whose
  /// failure modes (a dead mirror, a renamed release asset, a tarball whose
  /// member paths moved) only show up against the live internet.
  static Future<Map<String, dynamic>> _asrDownload(
    String dir, {
    bool english = false,
  }) async {
    // An empty --asr-download resolves Directory('') to the working
    // directory, and 240 MB of models landed in the repo. A blank argument
    // means "wherever the app keeps them", which under --selftest is the
    // self test's own profile and persists between runs.
    final store = AsrModelStore(
      root: dir.trim().isEmpty ? null : Directory(dir),
    );
    final started = DateTime.now();
    var lastLabel = '';
    final steps = <String>[];
    // one background job over both, as the app holds one per user action
    // (lib/services/background_transfer.dart). Scheduled only if the app is
    // on screen: `am start` behind the lock screen gets `keepAlive` false,
    // and the download is then cut off with the rest of the app's network.
    final transfer = BackgroundTransfer.instance;
    final bytes = [
      ...store.missing,
      if (english && !store.isEnglishReady) AsrModelCatalog.parakeet,
    ].fold(0, (sum, model) => sum + model.totalSize);
    await transfer.run(
      title: '下载语音识别模型',
      bytes: bytes,
      token: AsrCancelToken(),
      body: (keepAlive) async {
        void onProgress(AsrProgress p) {
          keepAlive(p);
          if (p.label != lastLabel) {
            lastLabel = p.label;
            steps.add(p.label);
          }
        }

        await store.ensureAll(onProgress: onProgress);
        // `--with-english`: the optional English model too (Parakeet, from
        // the project's mirror), with the licence files it is installed with
        if (english) {
          await store.ensure(AsrModelCatalog.parakeet, onProgress: onProgress);
        }
      },
    );
    final ms = DateTime.now().difference(started).inMilliseconds;
    final models = [
      ...AsrModelCatalog.required,
      if (english) AsrModelCatalog.parakeet,
    ];
    return {
      'pass':
          store.isReady &&
          (!english || store.isInstalled(AsrModelCatalog.parakeet)),
      'ms': ms,
      'bytes': store.installedBytes(),
      'steps': steps,
      'keepAlive': transfer.lastStart?.scheduled,
      'keepAliveReason': transfer.lastStart?.reason,
      if (english)
        'englishNotice': File(
          path.join(store.dirOf(AsrModelCatalog.parakeet).path, 'NOTICE.txt'),
        ).existsSync(),
      'files': [
        for (final model in models)
          for (final file in model.files)
            {
              'name': file.name,
              'size': store.fileOf(model, file).existsSync()
                  ? store.fileOf(model, file).lengthSync()
                  : 0,
              'expected': file.size,
            },
      ],
    };
  }

  /// LibrePili: end-to-end on-device transcription over a real file or URL —
  /// libmpv audio extraction, Silero VAD, SenseVoice — with the timings the
  /// benchmarks are compared against.
  /// Chunked transcription, probe P0
  /// (research/chunked-transcription-design-2026-09-25.md): audio extracted
  /// from each position in [at], [window] seconds of it, through a proxy
  /// that counts the bytes. Answers where a run from a position really
  /// starts (the PCM is kept in [dir] to be lined up against a run from 0),
  /// whether the audio before it is downloaded, and how long it takes.
  static Future<Map<String, dynamic>> _asrStartProbe(
    String source, {
    required List<double> at,
    required double window,
    required String dir,
  }) async {
    await Directory(dir).create(recursive: true);
    final last = at.reduce(math.max);
    final runs = <Map<String, Object?>>[];
    for (final start in at) {
      final proxy = _CuttingProxy(1 << 50);
      await proxy.start();
      final output = path.join(dir, 'pcm_${start.round()}.pcm');
      final cancel = '$output.cancel';
      // the run from 0 goes past every other start, to line them up with
      final seconds = start == 0 ? last + window : window;
      final clock = Stopwatch()..start();
      Timer? watch;
      watch = Timer.periodic(const Duration(milliseconds: 100), (_) {
        final file = File(output);
        if (file.existsSync() &&
            file.lengthSync() >= seconds * asrBytesPerSecond) {
          File(cancel).writeAsStringSync('stop');
          watch?.cancel();
        }
      });
      Object? error;
      try {
        await AsrAudioExtractor.extract(
          source: proxy.wrap(source),
          output: output,
          referer: HttpString.baseUrl,
          userAgent: BrowserUa.pc,
          cancelPath: cancel,
          startSeconds: start,
          timeout: const Duration(minutes: 10),
        );
      } catch (e) {
        error = e;
      } finally {
        watch.cancel();
        await proxy.close();
      }
      final landing = File(AsrAudioExtractor.landingFileFor(output));
      runs.add({
        'at': start,
        'wallMs': clock.elapsedMilliseconds,
        'pcmBytes': File(output).existsSync() ? File(output).lengthSync() : 0,
        'bytesDownloaded': proxy.bytesSent,
        'requests': proxy.requests,
        'landing': landing.existsSync()
            ? jsonDecode(landing.readAsStringSync())
            : null,
        'error': ?error?.toString(),
      });
    }
    return {'pass': runs.every((r) => r['error'] == null), 'runs': runs};
  }

  /// Chunked transcription, V7
  /// (research/chunked-transcription-design-2026-09-25.md): a transcription
  /// as a page runs it — [AsrService.start], extraction and recognition
  /// overlapping — and what its session ends up holding, written as SRT with
  /// [srtOut]. `--asr` drives the recogniser alone and never sees the
  /// session; a change to how the session keeps the text is checked with
  /// this, a run before it against a run after, cue for cue.
  /// Every segment (by its time) and cue (by its start and text) of
  /// [session], for `--asr-off-at`: what was made before the switch-off
  /// must all be there at the end.
  static List<String> _switchKeys(AsrSession session) => [
    for (final s in session.segments)
      'segment ${s.start.toStringAsFixed(2)}+${s.duration.toStringAsFixed(2)}',
    for (final c in session.cues)
      'cue ${c.from.toStringAsFixed(2)} ${c.content}',
  ];

  static AsrPower? _power(String? name) =>
      AsrPower.values.where((p) => p.name == name).firstOrNull;

  /// `--asr-session`'s power: `--asr-power` when given; otherwise, with no
  /// [playhead] to move, unlimited. A playhead that stays at 0 never draws
  /// the lead along, so under the battery rule a lead cap shorter than the
  /// clip left the session in standby until the 30 min deadline failed it.
  /// Null: the device's own, as the app reads it.
  @visibleForTesting
  static AsrPower? asrSessionPower(String? name, {required bool playhead}) =>
      _power(name) ?? (playhead ? null : AsrPower.unlimited);

  static bool _isBiliUrl(String source) {
    final host = Uri.tryParse(source)?.host ?? '';
    return host.contains('bilivideo') || host.contains('akamaized');
  }

  /// [power] forces the lead rule (design 12) — `battery` on a desktop is
  /// how pausing and resuming are exercised here — and [playheadSpeed]
  /// moves a pretend playhead from 0 at that many times real time, as a
  /// viewer watching straight through would (only faster). Without it the
  /// playhead stays at 0, as it did before there was one, and the power is
  /// unlimited unless `--asr-power` says otherwise (see [asrSessionPower]).
  ///
  /// [offAt] and [onAt] (media seconds of that playhead; `--asr-off-at`,
  /// `--asr-on-at`) turn the subtitle switch off and on again there
  /// (design 2026-09-26, 4): [AsrSession.windDown], then
  /// [AsrSession.resumeOn]. Reported under `switch`: where the wind-down
  /// was to stop and where it did, every stage seen while off, the runs
  /// started meanwhile, and whether any segment made before the switch-off
  /// was gone at the end. Without [onAt] it ends 10 s after winding down.
  ///
  /// A local file is kept in the subtitle cache (design 2026-09-26, 9B):
  /// run again on the same profile, what was kept is shown at once and only
  /// the rest is transcribed. Reported under `cache`: the seconds the entry
  /// covered at the start, and the recogniser runs it took after. [stopAt]
  /// (`--asr-stop-at`) stops the session once what it covers from 0 reaches
  /// that far, for a partial entry.
  static Future<Map<String, dynamic>> _asrSession(
    String source, {
    String? srtOut,
    AsrPower? power,
    double? playheadSpeed,
    double? offAt,
    double? onAt,
    double? stopAt,
    bool? english,
    bool seekable = true,
  }) async {
    final service = AsrService.to;
    if (!service.modelsReady) {
      return {'pass': false, 'reason': 'models missing'};
    }
    // `--asr-english 0|1`: the English model switched off or on, as the
    // setting does (it is on unless switched off)
    if (english != null) {
      await GStorage.setting.put(SettingBoxKey.asrEnglishModel, english);
    }
    if ((offAt != null || onAt != null) && playheadSpeed == null) {
      return {'pass': false, 'reason': '--asr-off-at needs a playhead speed'};
    }
    final isFile = File(source).existsSync();
    final clock = Stopwatch()..start();
    double playheadNow() => clock.elapsedMilliseconds / 1000 * playheadSpeed!;
    var changes = 0;
    final session = await service.start(
      key: 'selftest-session',
      source: source,
      referer: _isBiliUrl(source) ? HttpString.baseUrl : null,
      userAgent: isFile ? null : BrowserUa.pc,
      power: power,
      seekable: seekable,
      playhead: playheadSpeed == null ? null : playheadNow,
      cache: isFile ? SubtitleCacheKey.local(source) : null,
    );
    // each change is one segment's cues arriving: the pace every listener
    // (page gates, the translation track) is woken at
    final sub = session.cues.listen((_) => changes++);
    _progress = () => {
      ...session.debugStatus,
      'runs': session.runCount,
      'pauses': session.pauses,
      'resumes': session.resumes,
      'covered': session.coveredSeconds,
      'englishLoadMs': session.englishLoadMs,
      'englishFrom': session.englishFrom,
    };
    // when the first cue was there: at once, from a cache entry
    int? firstCueMs;
    final firstCue = session.cues.listen((cues) {
      if (cues.isNotEmpty) firstCueMs ??= clock.elapsedMilliseconds;
    });
    final deadline = DateTime.now().add(const Duration(minutes: 30));
    var stopped = false;
    while (session.state.value.isBusy && DateTime.now().isBefore(deadline)) {
      await Future.delayed(const Duration(milliseconds: 200));
      if (offAt != null && playheadNow() >= offAt) break;
      if (stopAt != null && session.transcript.coveredEnd(0) >= stopAt) {
        stopped = true;
        break;
      }
    }
    // the switch, when asked for
    Map<String, Object?>? switched;
    List<String>? before;
    final stagesOff = <String>[];
    DateTime? woundAt;
    var on = false;
    // standby is alive too: paused ahead of a playhead still coming, or
    // switched off
    while (!stopped &&
        (session.state.value.isBusy ||
            session.state.value.stage == AsrStage.standby) &&
        DateTime.now().isBefore(deadline)) {
      final p = playheadSpeed == null ? 0.0 : playheadNow();
      if (offAt != null && switched == null && p >= offAt) {
        before = _switchKeys(session);
        session.windDown();
        switched = {
          'offAt': p,
          'windDownUntil': session.windDownUntil,
          'window': (session.windDownUntil ?? p) - p,
          'speedAtOff': session.pace.speed,
          'restartCostAtOff': session.pace.restartCost,
          'coveredEndAtOff': coveredEndOf(session.transcript.covered, p),
          'runsAtOff': session.runCount,
          'segmentsAtOff': before.length,
        };
      }
      if (switched != null && !on) {
        final stage = session.state.value.stage.name;
        if (stagesOff.isEmpty || stagesOff.last != stage) stagesOff.add(stage);
        if (woundAt == null && session.isWoundDown) {
          woundAt = DateTime.now();
          switched
            ..['woundDownAtPlayhead'] = p
            ..['coveredEndAtWoundDown'] = coveredEndOf(
              session.transcript.covered,
              offAt!,
            )
            ..['runsAtWoundDown'] = session.runCount
            ..['messageAtWoundDown'] = session.state.value.message;
        }
        if (onAt != null && p >= onAt) {
          on = true;
          switched
            ..['onAt'] = p
            ..['runsAtOn'] = session.runCount
            ..['stageAtOn'] = stage
            ..['coveredEndAtOn'] = coveredEndOf(
              session.transcript.covered,
              offAt!,
            );
          session.resumeOn();
        }
        if (onAt == null &&
            woundAt != null &&
            DateTime.now().difference(woundAt) > const Duration(seconds: 10)) {
          switched
            ..['runsAtEnd'] = session.runCount
            ..['stageAtEnd'] = stage;
          break;
        }
      }
      await Future.delayed(const Duration(milliseconds: 200));
    }
    if (switched != null) {
      final after = _switchKeys(session).toSet();
      switched
        ..['stagesWhileOff'] = stagesOff
        ..['missingAfter'] = [
          for (final k in before!)
            if (!after.contains(k)) k,
        ];
    }
    await sub.cancel();
    await firstCue.cancel();
    final cues = session.cues.toList();
    final segments = session.segments.length;
    final segmentList = session.segments;
    final state = session.state.value;
    final runs = session.runCount;
    final pace = session.pace;
    final coveredAtEnd = session.coveredSeconds;
    await service.stop(only: session);
    // the entry written as the session ended, before the report says so
    final entry = session.cache;
    if (entry != null) await entry.save();
    if (srtOut != null && cues.isNotEmpty) {
      await File(srtOut).writeAsString(cues.toSrt());
    }
    return {
      'runs': runs,
      'pauses': session.pauses,
      'resumes': session.resumes,
      'power': session.power.name,
      'speed': pace.speed,
      'speedSamples': pace.speedSamples,
      'restartCost': pace.restartCost,
      'restartSamples': pace.costSamples,
      'seams': session.debugSeams,
      'pass': (stopped || state.stage == AsrStage.done) && cues.isNotEmpty,
      'switch': ?switched,
      'cache': {
        'kept': entry != null,
        'cachedSecondsAtStart': session.cachedSeconds,
        'coveredSecondsAtEnd': coveredAtEnd,
        'firstCueMs': firstCueMs,
        'stoppedAt': stopped ? session.transcript.coveredEnd(0) : null,
        'dir': service.cache.dir.path,
      },
      'source': source,
      'stage': state.stage.name,
      'language': state.language,
      'ms': clock.elapsedMilliseconds,
      'cueCount': cues.length,
      'segmentCount': segments,
      'cueChanges': changes,
      'lastCueEnd': cues.isEmpty ? null : cues.last.to,
      // the English model (AsrEnglishGate): whether it was there, where the
      // gate said English, how long its background load took, and where
      // its first segment starts — every one after it in a run from 0 is
      // its own
      'english': {
        'setting': Pref.asrEnglishModel,
        'installed': service.store.isEnglishReady,
        'wanted': session.englishWanted,
        'decidedAt': session.englishDecidedAt,
        'loadMs': session.englishLoadMs,
        'from': session.englishFrom,
      },
      'segments': [
        for (final s in segmentList)
          {
            'start': s.start,
            'duration': s.duration,
            'lang': s.language,
            'run': s.run,
          },
      ],
    };
  }

  /// Chunked transcription, V4/V5
  /// (research/chunked-transcription-design-2026-09-25.md): a transcription
  /// as a page runs it, the viewer jumping to each of [seeks] in turn; for
  /// each, how long until the transcript covers [window] seconds from there
  /// — what the page hands the player at once when it does — and how many
  /// runs the session has made by then.
  static Future<Map<String, dynamic>> _asrSeekProbe(
    String source, {
    required List<double> seeks,
    required double window,
    int dwell = 0,
  }) async {
    final service = AsrService.to;
    if (!service.modelsReady) {
      return {'pass': false, 'reason': 'models missing'};
    }
    final isFile = File(source).existsSync();
    final isBili =
        (Uri.tryParse(source)?.host ?? '').contains('bilivideo') ||
        (Uri.tryParse(source)?.host ?? '').contains('akamaized');
    final clock = Stopwatch()..start();
    // the viewer: at each seek point in turn, playing on from there
    var seekAt = seeks.first;
    final seekClock = Stopwatch()..start();
    final session = await service.start(
      key: 'selftest-seek',
      source: source,
      referer: isBili ? HttpString.baseUrl : null,
      userAgent: isFile ? null : BrowserUa.pc,
      playhead: () => seekAt + seekClock.elapsedMilliseconds / 1000,
    );
    bool covers(double from, double to) {
      final span = coveredSpanOf(session.transcript.covered, from);
      return span.from <= from && span.to >= to;
    }

    final rows = <Map<String, Object?>>[];
    for (final p in seeks) {
      seekAt = p;
      seekClock.reset();
      final runsBefore = session.runCount;
      final coveredBefore = covers(p, p + window);
      final deadline = DateTime.now().add(const Duration(minutes: 20));
      while (!covers(p, p + window) &&
          session.state.value.stage != AsrStage.failed &&
          DateTime.now().isBefore(deadline)) {
        await Future.delayed(const Duration(milliseconds: 50));
      }
      rows.add({
        'seek': p,
        'coveredAlready': coveredBefore,
        'msToCover': covers(p, p + window)
            ? seekClock.elapsedMilliseconds
            : null,
        'sinceStartMs': clock.elapsedMilliseconds,
        'runsBefore': runsBefore,
        'runsAfter': session.runCount,
        'stage': session.state.value.stage.name,
      });
      // a little viewing before the next jump
      await Future.delayed(Duration(seconds: dwell));
      rows.last['runsAfterDwell'] = session.runCount;
    }
    final covered = [
      for (final s in session.transcript.covered) [s.from, s.to],
    ];
    final pace = session.pace;
    await service.stop(only: session);
    return {
      'pass': rows.every((r) => r['msToCover'] != null),
      'speed': pace.speed,
      'restartCost': pace.restartCost,
      'seams': session.debugSeams,
      'source': source,
      'window': window,
      'rows': rows,
      'covered': covered,
    };
  }

  /// Chunked transcription, V3
  /// (research/chunked-transcription-design-2026-09-25.md): seams against a
  /// transcription from 0.
  ///
  /// First the whole media from 0, never pausing: the baseline. Then a
  /// session whose viewer lands at each of [at] in turn — each moved to the
  /// middle of the baseline cue nearest it, so the jump lands mid-speech —
  /// and jumps on once [lead] seconds past it are known. On a desktop that
  /// session then runs forward to the end and fills the gaps, so every kind
  /// of seam appears: a start mid-speech, a start exactly where known text
  /// ends, and joins into known text. Both transcripts, cue by cue with
  /// their times, and what each seam did go to [out] for comparison.
  static Future<Map<String, dynamic>> _asrSeamProbe(
    String source, {
    required List<double> at,
    required double lead,
    String? out,
  }) async {
    final service = AsrService.to;
    if (!service.modelsReady) {
      return {'pass': false, 'reason': 'models missing'};
    }
    final isFile = File(source).existsSync();
    Future<AsrSession> open(String key, double Function() playhead) =>
        service.start(
          key: key,
          source: source,
          referer: _isBiliUrl(source) ? HttpString.baseUrl : null,
          userAgent: isFile ? null : BrowserUa.pc,
          power: AsrPower.unlimited,
          playhead: playhead,
        );
    Future<void> settle(AsrSession session) async {
      final deadline = DateTime.now().add(const Duration(minutes: 30));
      while (session.state.value.stage != AsrStage.done &&
          session.state.value.stage != AsrStage.failed &&
          DateTime.now().isBefore(deadline)) {
        await Future.delayed(const Duration(milliseconds: 200));
      }
    }

    List<Map<String, Object?>> dump(List<AsrCue> cues) => [
      for (final c in cues) {'from': c.from, 'to': c.to, 'text': c.content},
    ];

    final baseClock = Stopwatch()..start();
    final base = await open('selftest-seam-base', () => 0);
    await settle(base);
    final baseCues = base.cues.toList();
    final baseStage = base.state.value.stage.name;
    await service.stop(only: base);
    final baseMs = baseClock.elapsedMilliseconds;

    // each point moved into the cue nearest it
    final points = [
      for (final t in at)
        if (baseCues.isNotEmpty)
          () {
            final cue = baseCues.reduce(
              (a, b) =>
                  ((a.from + a.to) / 2 - t).abs() <=
                      ((b.from + b.to) / 2 - t).abs()
                  ? a
                  : b,
            );
            return (cue.from + cue.to) / 2;
          }(),
    ];
    if (points.isEmpty) {
      return {'pass': false, 'reason': 'baseline has no cues'};
    }
    var viewer = points.first;
    final viewClock = Stopwatch()..start();
    final clock = Stopwatch()..start();
    final session = await open(
      'selftest-seam',
      () => viewer + viewClock.elapsedMilliseconds / 1000,
    );
    final jumps = <Map<String, Object?>>[];
    for (var i = 0; i < points.length; i++) {
      viewer = points[i];
      viewClock.reset();
      jumps.add({'to': viewer, 'atMs': clock.elapsedMilliseconds});
      if (i == points.length - 1) break;
      final deadline = DateTime.now().add(const Duration(minutes: 5));
      while (DateTime.now().isBefore(deadline)) {
        final span = coveredSpanOf(session.transcript.covered, viewer);
        if (span.from <= viewer && span.to >= viewer + lead) break;
        await Future.delayed(const Duration(milliseconds: 100));
      }
    }
    await settle(session);
    final cues = session.cues.toList();
    final result = {
      'pass':
          baseStage == 'done' &&
          session.state.value.stage == AsrStage.done &&
          cues.isNotEmpty,
      'source': source,
      'baseStage': baseStage,
      'baseMs': baseMs,
      'stage': session.state.value.stage.name,
      'ms': clock.elapsedMilliseconds,
      'runs': session.runCount,
      'language': session.state.value.language,
      'speed': session.pace.speed,
      'restartCost': session.pace.restartCost,
      'jumps': jumps,
      'seams': session.debugSeams,
      'covered': [
        for (final s in session.transcript.covered) [s.from, s.to],
      ],
      'baseCueCount': baseCues.length,
      'cueCount': cues.length,
    };
    await service.stop(only: session);
    if (out != null) {
      await File(out).writeAsString(
        jsonEncode({
          ...result,
          'baseCues': dump(baseCues),
          'cues': dump(cues),
        }),
      );
    }
    return result;
  }

  /// Chunked transcription, V0
  /// (research/chunked-transcription-design-2026-09-25.md): does stopping a
  /// transcription give back the recogniser's native memory?
  ///
  /// Each cycle goes through the app's own path — [AsrService.start], then
  /// [AsrService.stop] once the first segment is in, the way leaving a page
  /// does — and the process RSS is read [settleMs] after the stop. A stop
  /// that leaks shows as RSS climbing by about one recogniser per cycle; one
  /// that does not, as a flat line within noise.
  static Future<Map<String, dynamic>> _asrLeak(
    String source, {
    required int cycles,
    required int settleMs,
  }) async {
    final service = AsrService.to;
    if (!service.modelsReady) {
      return {
        'pass': false,
        'error': 'models missing under ${service.store.root.path}',
      };
    }
    int rssMb() => ProcessInfo.currentRss ~/ (1024 * 1024);
    final isBili =
        (Uri.tryParse(source)?.host ?? '').contains('bilivideo') ||
        (Uri.tryParse(source)?.host ?? '').contains('akamaized');
    final rows = <Map<String, Object?>>[];
    final baseline = rssMb();
    String? error;
    for (var i = 0; i < cycles; i++) {
      final clock = Stopwatch()..start();
      final session = await service.start(
        key: 'selftest-leak',
        source: source,
        referer: isBili ? HttpString.baseUrl : null,
        userAgent: BrowserUa.pc,
      );
      // stop mid-run, as a page does: the recogniser is loaded and busy
      final deadline = DateTime.now().add(const Duration(seconds: 90));
      while (session.segments.isEmpty &&
          session.state.value.stage != AsrStage.failed &&
          DateTime.now().isBefore(deadline)) {
        await Future.delayed(const Duration(milliseconds: 100));
      }
      final firstSegmentMs = clock.elapsedMilliseconds;
      final segments = session.segments.length;
      final stage = session.state.value.stage.name;
      final running = rssMb();
      final transcriber = session.debugTranscriber;
      final stopClock = Stopwatch()..start();
      int? exitMs;
      unawaited(
        transcriber?.exited.then((_) => exitMs = stopClock.elapsedMilliseconds),
      );
      await service.stop(only: session);
      final stopMs = stopClock.elapsedMilliseconds;
      await Future.delayed(Duration(milliseconds: settleMs));
      rows.add({
        // how long the caller was held, and how long the isolate took to go
        'stopMs': stopMs,
        'exitMs': exitMs,
        'killed': transcriber?.killed,
        'cycle': i,
        'firstSegmentMs': firstSegmentMs,
        'segments': segments,
        'stageAtStop': stage,
        'rssRunningMb': running,
        'rssAfterStopMb': rssMb(),
      });
      if (segments == 0) {
        error = 'cycle $i produced no segment (stage $stage)';
        break;
      }
    }
    // anything freed late shows up here rather than in the last row
    await Future.delayed(const Duration(seconds: 10));
    final after = [for (final r in rows) r['rssAfterStopMb'] as int];
    return {
      'pass': error == null,
      'error': ?error,
      'source': source,
      'cycles': rows.length,
      'settleMs': settleMs,
      'rssBaselineMb': baseline,
      'rssAfterStopSeriesMb': after,
      'rssFinalMb': rssMb(),
      // first stop to last: one-off growth (models mapped once, caches
      // warmed) is in the first row, a per-stop leak is in the slope
      'mbPerCycle': after.length < 2
          ? null
          : (after.last - after.first) / (after.length - 1),
      'rows': rows,
    };
  }

  static Future<Map<String, dynamic>> _asr(
    String source, {
    String? modelDir,
    String? srtOut,
    String? pcmOut,
    String? forceLanguage,
  }) async {
    final store = AsrModelStore(
      root: modelDir == null ? null : Directory(modelDir),
    );
    if (!store.isReady) {
      return {
        'pass': false,
        'error': 'models missing under ${store.root.path}',
        'missing': [for (final m in store.missing) m.id],
      };
    }

    final pcm = pcmOut ?? path.join(tmpDirPath, 'asr', 'selftest.pcm');
    final extractStarted = DateTime.now();
    // bilibili's CDN refuses a request with no Referer; YouTube's does not
    // need one, and sending it bilibili's would tell Google where the
    // request came from for no benefit.
    final isBili =
        !(Uri.tryParse(source)?.host.contains('googlevideo') ?? false);
    final audio = await AsrAudioExtractor.extract(
      source: source,
      output: pcm,
      referer: isBili ? HttpString.baseUrl : null,
      userAgent: BrowserUa.pc,
    );
    final extractMs = DateTime.now().difference(extractStarted).inMilliseconds;

    final transcribeStarted = DateTime.now();
    final cues = <AsrCue>[];
    String? language;
    // the whole sequence, not the first: the language is now decided by a
    // running vote and corrects itself after a noisy opening, which a
    // first-wins capture cannot see
    final languageEvents = <String>[];
    // what the VAD called speech, so an uncovered stretch can be told apart
    // from a silent one
    final segments = <({double start, double duration})>[];
    // what the recogniser actually emits, which decides where a cue may end
    final rawTokens = <String>[];
    // every segment with its full token list, so the boundaries between
    // them can be judged: is a VAD cut a sentence end, a breath, or the 20 s
    // hard cap? That decides what unit a translator should be handed.
    final segmentDump = <Map<String, Object?>>[];
    String? error;
    final vote = AsrLanguageVote();
    final transcriber = await AsrTranscriber.start((
      pcmPath: audio.path,
      modelPath: store
          .fileOf(
            AsrModelCatalog.senseVoice,
            AsrModelCatalog.senseVoice.files[0],
          )
          .path,
      tokensPath: store
          .fileOf(
            AsrModelCatalog.senseVoice,
            AsrModelCatalog.senseVoice.files[1],
          )
          .path,
      vadPath: store
          .fileOf(AsrModelCatalog.vad, AsrModelCatalog.vad.files.first)
          .path,
      threads: Pref.asrThreads,
      // empty lets the recogniser decide; a value forces it, which is how
      // to tell "the model cannot do this language" from "the model picked
      // the wrong one"
      language: forceLanguage ?? '',
      // the probe extracts first and transcribes after, so the file is
      // complete before this starts: measuring the recogniser, not the
      // download it now runs alongside
      follow: false,
      japaneseSegmenter: await loadJapaneseSegmenter(),
      chineseSegmenter: await loadChineseSegmenter(),
      // `--asr-itn 0` turns it off, to see which recogniser artefacts it causes
      itn: _itn,
    ));
    await for (final event in transcriber.events) {
      switch (event) {
        case AsrCuesEvent(cues: final batch):
          cues.addAll(batch);
        case AsrSegmentEvent(
          :final start,
          :final duration,
          :final tokens,
          :final times,
          language: final tagged,
          :final weight,
          :final hidden,
        ):
          // the vote a session keeps (see AsrLanguageVote)
          if (vote.add(tagged, weight) case final lang?) {
            language = lang;
            if (languageEvents.isEmpty || languageEvents.last != lang) {
              languageEvents.add(lang);
            }
          }
          segments.add((start: start, duration: duration));
          if (rawTokens.length < 60) rawTokens.addAll(tokens);
          segmentDump.add({
            'start': start,
            'duration': duration,
            // SenseVoice's own tag for this segment, before the vote
            'lang': tagged,
            // not shown, and why (AsrSegmentFilter); its 'lang' is then
            // empty, withheld from the vote like its text from the screen
            'hidden': ?hidden?.name,
            'text': tokens.join(),
            'tokens': tokens,
            'times': times,
          });
        case AsrErrorEvent(message: final message):
          error = message;
        case AsrProgressUpdate() || AsrRunEndEvent() || AsrTagEvent():
          break;
      }
    }
    final transcribeMs = DateTime.now()
        .difference(transcribeStarted)
        .inMilliseconds;
    if (srtOut != null && cues.isNotEmpty) {
      await File(srtOut).writeAsString(cues.toSrt());
    }
    if (pcmOut == null) {
      try {
        await File(pcm).delete();
      } catch (_) {}
    }

    final shown = cues.displayed;
    return {
      'pass': error == null && cues.isNotEmpty,
      'error': ?error,
      'source': source,
      'audioSeconds': audio.durationSeconds,
      'extractMs': extractMs,
      'transcribeMs': transcribeMs,
      'rtf': audio.durationSeconds == 0
          ? null
          : (extractMs + transcribeMs) / 1000 / audio.durationSeconds,
      'language': language,
      'languageEvents': languageEvents,
      // echoed so "the flag never arrived" and "the model ignored it" are
      // not the same observation
      'forcedLanguage': forceLanguage ?? '(auto)',
      // Measured as SHOWN, not as built. The two differ — gaps are closed
      // when the track is serialised — and measuring the wrong one is how a
      // real defect stayed invisible for three rounds: every cue duration in
      // the file was fine while the player was reloading the track every
      // five seconds and blinking the line off screen.
      'rawTokens': rawTokens.take(60).toList(),
      'segments': segmentDump,
      'cueCount': shown.length,
      'builtCueCount': cues.length,
      'cueStats': _cueStats(shown, audio.durationSeconds),
      'script': _scriptMix(shown),
      'coverageVsVad': _coverageVsVad(shown, segments, audio.durationSeconds),
      // every cue as built, before layout: what translation units are made
      // of, for replaying the translation layout on real speech
      'builtCues': [
        for (final cue in cues)
          {'from': cue.from, 'to': cue.to, 'content': cue.content},
      ],
      'cues': [
        for (final cue in shown.take(40))
          {
            'from': cue.from,
            'to': cue.to,
            'content': cue.content,
          },
      ],
    };
  }

  /// Opens a video file / folder with the local player, optionally starts
  /// playback, and reports position, duration and loaded danmaku.
  /// Chunked transcription P4 on a real page (research/chunked-
  /// transcription-design-2026-09-25.md, 13): a local [file] played with its
  /// transcript under the battery rule, a seek that leaves a gap, the menu's
  /// status read along the way, and 保存字幕 driven through the settings
  /// sheet — cancelled once, then sent to the background and left to finish.
  /// Saves go to [dir] instead of the save dialog.
  static Future<Map<String, dynamic>> _asrExportProbe(
    String file, {
    required String dir,
  }) async {
    if (!AsrService.to.modelsReady) {
      return {'pass': false, 'reason': 'models missing'};
    }
    Directory(dir).createSync(recursive: true);
    final written = <String, int>{};
    final wrote = Completer<String>();
    VideoDetailController.debugSaveTo = (name, bytes) async {
      final out = path.join(dir, name);
      await File(out).writeAsBytes(bytes);
      written[out] = bytes.length;
      if (!wrote.isCompleted) wrote.complete(out);
    };
    const heroTag = 'selftest_asr_export';
    final clock = Stopwatch()..start();
    final seen = <Map<String, Object?>>[];
    final steps = <String, Object?>{};
    try {
      unawaited(LocalPlayer.open(file, heroTag: heroTag));
      await Future.delayed(const Duration(seconds: 6));
      final ctr = Get.find<VideoDetailController>(tag: heroTag)
        ..autoPlay = true;
      await ctr.playerInit(autoplay: true);
      final player = ctr.plPlayerController;
      await ctr.showTranscript();
      AsrSession? session;
      for (var i = 0; i < 100 && session == null; i++) {
        session = ctr.asrSession.value;
        await Future.delayed(const Duration(milliseconds: 100));
      }
      if (session == null) return {'pass': false, 'reason': 'no session'};
      // a desktop never pauses: the phone's battery rule, so that there is
      // a lead to pause at and a gap for the save to fill
      session
        ..power = AsrPower.battery
        ..debugPowerFixed = true;

      void note(String at) {
        final label = ctr.menuStatus('asr')?.text;
        if (seen.isEmpty || seen.last['label'] != label) {
          seen.add({
            'at': at,
            'ms': clock.elapsedMilliseconds,
            'playhead': player.position.value,
            'label': label,
            'stage': session!.state.value.stage.name,
            'covered': [
              for (final s in session.transcript.covered)
                '${s.from.toStringAsFixed(1)}-${s.to.toStringAsFixed(1)}',
            ],
          });
        }
      }

      /// The menu, opened the way a viewer opens it: the transcript's row.
      Future<String?> menuLabel() async {
        player.showControls.value = true;
        await Future.delayed(const Duration(milliseconds: 700));
        if (!await _tapTooltip('字幕')) return null;
        final prefix = onDeviceLabel(null);
        final element = _findElement(
          (e) =>
              e.widget is Text && _textOf(e.widget as Text).startsWith(prefix),
        );
        final text = element == null ? null : _textOf(element.widget as Text);
        Get.back();
        await Future.delayed(const Duration(milliseconds: 500));
        return text;
      }

      // 1. running from 0 until paused ahead of the viewer
      for (
        var i = 0;
        i < 120 && session.state.value.stage != AsrStage.standby;
        i++
      ) {
        note('first run');
        await Future.delayed(const Duration(milliseconds: 500));
      }
      note('paused');
      steps['menuWhilePaused'] = await menuLabel();
      final duration = session.duration ?? player.duration.value.toDouble();
      steps['duration'] = duration;

      // 2. a seek well past what is known: a second stretch, a gap between
      final seekTo = (duration * 0.85).floorToDouble();
      await player.seekTo(Duration(seconds: seekTo.toInt()), isSeek: false);
      final runs = session.runCount;
      for (var i = 0; i < 120; i++) {
        note('after seek');
        if (session.runCount > runs &&
            session.state.value.stage == AsrStage.standby) {
          break;
        }
        await Future.delayed(const Duration(milliseconds: 500));
      }
      note('after seek, settled');
      steps['menuWithGap'] = await menuLabel();
      steps['coveredBeforeSave'] = [
        for (final s in session.transcript.covered) [s.from, s.to],
      ];

      /// 保存字幕 through the settings sheet, else straight to the
      /// controller (the sheet is a lazy list: the row may not be built).
      Future<String> startSave() async {
        player.showControls.value = true;
        await Future.delayed(const Duration(milliseconds: 700));
        if (await _tapTooltip('更多设置') && await _tapText('保存字幕')) {
          final prefix = onDeviceLabel(null);
          if (await _tap(
            (e) =>
                e.widget is Text &&
                _textOf(e.widget as Text).startsWith(prefix),
          )) {
            return 'ui';
          }
          Get.back();
        }
        final index = ctr.subtitles.indexWhere((s) => s.lan == 'asr');
        ctr.saveOnDeviceSubtitle(index, SubtitleFormat.vtt, name: 'p4.vtt');
        await Future.delayed(const Duration(milliseconds: 600));
        return 'controller';
      }

      String? dialogTitle() => switch (_findElement(
        (e) =>
            e.widget is Text && _textOf(e.widget as Text).startsWith('正在补全字幕'),
      )) {
        final e? => _textOf(e.widget as Text),
        null => null,
      };

      // 3. 取消: nothing saved, the lead rule back
      steps['saveVia'] = await startSave();
      steps['dialogAtCancel'] = dialogTitle();
      steps['fullWhileDialog'] = session.fullCoverageRequested;
      steps['cancelTapped'] = await _tapText('取消');
      steps['fullAfterCancel'] = session.fullCoverageRequested;
      steps['dialogAfterCancel'] = dialogTitle();
      await Future.delayed(const Duration(seconds: 2));
      steps['writtenAfterCancel'] = written.length;
      note('after cancel');

      // 4. again, 放到后台继续, and left to finish
      steps['saveVia2'] = await startSave();
      steps['dialogAtBackground'] = dialogTitle();
      steps['backgroundTapped'] = await _tapText('放到后台继续');
      steps['dialogAfterBackground'] = dialogTitle();
      steps['fullInBackground'] = session.fullCoverageRequested;
      final started = clock.elapsedMilliseconds;
      String? out;
      while (clock.elapsedMilliseconds - started < 180000 && out == null) {
        note('background');
        if (wrote.isCompleted) out = await wrote.future;
        await Future.delayed(const Duration(milliseconds: 250));
      }
      steps['savedAfterMs'] = out == null
          ? null
          : clock.elapsedMilliseconds - started;
      steps['toastSeen'] = _seesText('字幕已补全并保存');
      await Future.delayed(const Duration(seconds: 1));
      note('saved');
      steps['menuWhenWhole'] = await menuLabel();
      steps['fullAfterSave'] = session.fullCoverageRequested;
      final cues = out == null
          ? 0
          : RegExp('-->').allMatches(File(out).readAsStringSync()).length;
      steps['savedFile'] = out;
      steps['savedCues'] = cues;
      steps['sessionCues'] = session.cues.length;
      steps['runs'] = session.runCount;
      final pass =
          out != null &&
          written.length == 1 &&
          steps['writtenAfterCancel'] == 0 &&
          steps['fullAfterCancel'] == false &&
          steps['fullAfterSave'] == false &&
          session.state.value.stage == AsrStage.done &&
          cues > 0;
      Get.back();
      await Future.delayed(const Duration(seconds: 2));
      return {'pass': pass, 'steps': steps, 'labels': seen};
    } finally {
      VideoDetailController.debugSaveTo = null;
    }
  }

  /// `--sub-autospace FILE --shots DIR`: a line of Chinese mixed with
  /// Latin letters and digits shown as a subtitle over FILE, with 中英文间距
  /// on (`autospace_on.png`) and off (`autospace_off.png`); with
  /// `--cjk-tracking 0,0.05,0.08@300*1.05^0.07~2…`, on with each spacing
  /// between CJK characters, at a font weight after `@`, Latin letters and
  /// digits scaled by what follows `*`, lowered by what follows `^` em, and
  /// drawn at what follows `~` times the resolution and scaled down (`~4l`:
  /// in one step, not halved a step at a time)
  /// (`tracking_<v>[_w<weight>][_x<scale>][_d<drop>][_s<k>].png`).
  /// `--sub-text T` shows T instead (`\n` for a new line), `--sub-scale S`
  /// at S times the font size (the subtitle setting's scale).
  /// One `--cjk-tracking` variant: `v[@weight][*scale][^drop][~k[l]]`.
  static (double, int?, double?, double?, String?)? _subVariant(String s) {
    final ss = s.split('~').skip(1).firstOrNull;
    final rest = s.split('~').first;
    final drop = double.tryParse(rest.split('^').skip(1).firstOrNull ?? '');
    final v = rest.split('^').first;
    final t = double.tryParse(v.split('@').first.split('*').first);
    if (t == null) return null;
    return (
      t,
      int.tryParse((v.split('@').skip(1).firstOrNull ?? '').split('*').first),
      double.tryParse(v.split('*').skip(1).firstOrNull ?? ''),
      drop,
      ss,
    );
  }

  static Future<Map<String, dynamic>> _subAutospace(
    String target, {
    String? text,
    double? scale,
    List<(double, int?, double?, double?, String?)> tracking = const [],
  }) async {
    const heroTag = 'selftest_autospace';
    final dir = _shots;
    if (dir == null) return {'pass': false, 'reason': '--shots DIR needed'};
    unawaited(LocalPlayer.open(target, heroTag: heroTag));
    await Future.delayed(const Duration(seconds: 6));
    final ctr = Get.find<VideoDetailController>(tag: heroTag)..autoPlay = true;
    await ctr.playerInit(autoplay: true);
    await Future.delayed(const Duration(seconds: 2));
    final player = PlPlayerController.instance;
    if (player == null) return {'pass': false, 'reason': 'no player'};
    final srt = File(path.join(dir, 'autospace.srt'))
      ..createSync(recursive: true)
      ..writeAsStringSync(
        '1\n00:00:00,000 --> 00:10:00,000\n'
        '${text ?? '我用iPhone 15拍了3张4K照片，用Python写了script\n'
                'これはTestです，第2集去Café，α粒子\n'
                '今天天气很好，我们一起去公园散步吧。'}\n\n',
      );
    final scaleWas = player.subtitleFontScale;
    if (scale != null) {
      player
        ..subtitleFontScale = scale
        ..updateSubtitleStyle();
    }
    await player.setSubtitle(SubtitleTrack.uri(srt.path, title: 'autospace'));
    await Future.delayed(const Duration(seconds: 2));
    final was = player.subtitleAutospace.value;
    player.subtitleAutospace.value = true;
    await Future.delayed(const Duration(milliseconds: 600));
    final on = await _shot('autospace_on');
    player.subtitleAutospace.value = false;
    await Future.delayed(const Duration(milliseconds: 600));
    final off = await _shot('autospace_off');
    final tracked = <String, String?>{};
    final kept = SpacedSubtitleView.tracking;
    final weight = player.subtitleFontWeight;
    final latinWas = SpacedSubtitleView.latinScale;
    final dropWas = SpacedSubtitleView.latinDrop;
    final superWas = SpacedSubtitleView.supersample;
    final cascadeWas = SpacedSubtitleView.supersampleCascade;
    for (final (v, w, k, d, ss) in tracking) {
      SpacedSubtitleView.tracking = v;
      SpacedSubtitleView.latinScale = k ?? latinWas;
      SpacedSubtitleView.latinDrop = d ?? dropWas;
      SpacedSubtitleView.supersample =
          double.tryParse(ss?.replaceAll('l', '') ?? '') ?? superWas;
      // `l`: scaled down in one step, not halved a step at a time
      SpacedSubtitleView.supersampleCascade = !(ss?.endsWith('l') ?? false);
      player
        ..subtitleFontWeight = w == null ? weight : w ~/ 100 - 1
        ..updateSubtitleStyle();
      // a redraw: the switch is what the view listens to
      player.subtitleAutospace.value = true;
      await Future.delayed(const Duration(milliseconds: 400));
      final name = [
        '$v',
        if (w != null) 'w$w',
        if (k != null) 'x$k',
        if (d != null) 'd$d',
        if (ss != null) 's$ss',
      ].join('_');
      tracked[name] = await _shot('tracking_$name');
      player.subtitleAutospace.value = false;
    }
    SpacedSubtitleView.tracking = kept;
    SpacedSubtitleView.latinScale = latinWas;
    SpacedSubtitleView.latinDrop = dropWas;
    SpacedSubtitleView.supersample = superWas;
    SpacedSubtitleView.supersampleCascade = cascadeWas;
    player
      ..subtitleFontScale = scaleWas
      ..subtitleFontWeight = weight
      ..updateSubtitleStyle();
    player.subtitleAutospace.value = was;
    final shown = player.videoPlayerController?.state.subtitle.toString();
    Get.back();
    await Future.delayed(const Duration(seconds: 1));
    return {
      'pass':
          on != null &&
          off != null &&
          (shown?.contains(text?.split('\n').first ?? 'iPhone') ?? false),
      'shown': shown,
      'on': on,
      'off': off,
      'tracking': tracked,
    };
  }

  static Future<Map<String, dynamic>> _openLocal(
    String target,
    int hold, {
    required bool play,
  }) async {
    const heroTag = 'selftest_local';
    PlDanmakuController.lastLoadedCount = -1;
    unawaited(LocalPlayer.open(target, heroTag: heroTag));
    await Future.delayed(const Duration(seconds: 6));
    // read only: getInstance() would raise the player count
    final player = PlPlayerController.instance;
    if (play) {
      // same steps as tapping play on the page (handlePlay)
      final ctr = Get.find<VideoDetailController>(tag: heroTag)
        ..autoPlay = true;
      await ctr.playerInit(autoplay: true);
    }
    await Future.delayed(Duration(seconds: hold));
    final pos = player?.positionInMilliseconds ?? 0;
    return {
      'pass': !play || pos > 0,
      'positionMs': pos,
      // no player (nothing playing): 0, the scripted checks read these as
      // numbers
      'durationMs': player?.durationInMilliseconds ?? 0,
      'danmakuLoaded': PlDanmakuController.lastLoadedCount,
    };
  }

  static Future<Map<String, dynamic>> _openCaptcha(
    int hold, {
    String? search,
    String? v4Gt,
    String? voucher,
  }) async {
    if (voucher != null) {
      final shown = GaiaWebviewDialog.verify(voucher);
      var closed = false;
      try {
        await shown.timeout(Duration(seconds: hold));
        closed = true;
      } on TimeoutException {
        await _shot('captcha-voucher');
        Get.back();
      }
      final lines = [
        for (final line in EventLog.recent)
          if (line.contains('[captcha]')) line,
      ];
      return {
        'pass':
            lines.any((l) => l.contains('risk sdk: loaded')) &&
            lines.any(
              (l) =>
                  l.contains('risk sdk: failed') &&
                  !l.contains('not loaded') &&
                  !l.contains('Network Error'),
            ),
        'closed': closed,
        'lines': lines,
      };
    }
    if (v4Gt != null) {
      final shown = GeetestWebviewDialog.geetest(v4Gt, 'selftest');
      var closed = false;
      try {
        await shown.timeout(Duration(seconds: hold));
        closed = true;
      } on TimeoutException {
        Get.back();
      }
      final lines = [
        for (final line in EventLog.recent)
          if (line.contains('[captcha]')) line,
      ];
      return {
        'pass': closed && lines.any((l) => l.contains('not shown:')),
        'closed': closed,
        'lines': lines,
      };
    }
    if (search != null) {
      final res = await SearchHttp.searchByType(
        searchType: SearchType.video,
        keyword: search,
        page: 1,
        onSuccess: (token) => EventLog.add('captcha', 'passed: vtoken'),
      );
      if (res is! Error || res.errMsg != '触发风控') {
        return {'pass': false, 'reason': 'no risk check: $res'};
      }
      // RequestUtils.validate opens bilibili's captcha component (the
      // geetest dialog on Linux)
      await Future<void>.delayed(Duration(seconds: hold));
      final shot = await _shot('captcha-search');
      final lines = [
        for (final line in EventLog.recent)
          if (line.contains('[captcha]')) line,
      ];
      return {
        'pass': lines.any(
          RegExp(r'risk sdk: shown: [1-9]|geetest boxes shown: [1-9]').hasMatch,
        ),
        'lines': lines,
        'shot': ?shot,
      };
    }
    final res = await Request().get(Api.getCaptcha);
    final data = res.data;
    final geetest = data is Map ? (data['data']?['geetest']) : null;
    final gt = geetest?['gt'];
    final challenge = geetest?['challenge'];
    if (gt is! String || challenge is! String) {
      return {'pass': false, 'reason': 'no captcha: $data'};
    }
    final shown = GeetestWebviewDialog.geetest(gt, challenge);
    await Future<void>.delayed(Duration(seconds: hold));
    final shot = await _shot('captcha');
    final lines = [
      for (final line in EventLog.recent)
        if (line.contains('[captcha]')) line,
    ];
    Get.back();
    await shown;
    return {
      'pass': lines.any(RegExp('geetest boxes shown: [1-9]').hasMatch),
      'lines': lines,
      'shot': ?shot,
    };
  }

  /// Opens the newest completed download (merged file present) in the
  /// offline player and keeps it on screen for [hold] seconds, so a caller
  /// can screenshot it. Reports which folder extras it should pick up.
  static Future<Map<String, dynamic>> _openOffline(
    int hold, {
    int? tab,
    String? entry,
    bool play = false,
    bool replyDetail = false,
    bool fullscreenReplyCheck = false,
    bool fullscreenEscCheck = false,
  }) async {
    const heroTag = 'selftest_offline';
    final service = Get.find<DownloadService>();
    await service.waitForInitialization;
    // the completed ones with their file there, in the download list's
    // order; `--entry N` (an index into these), `cid:C` or `avid:A` picks
    // one, else the first
    final completed = service.downloadList
        .whereType<BiliDownloadEntryInfo>()
        .where((e) => e.mergedPath != null && File(e.mergedPath!).existsSync())
        .toList();
    final BiliDownloadEntryInfo? found;
    switch (entry?.split(':')) {
      case null:
        found = completed.firstOrNull;
      case [final n] when (int.tryParse(n) ?? -1) >= 0:
        found = completed.elementAtOrNull(int.parse(n));
      case ['cid', final c] when int.tryParse(c) != null:
        found = completed.firstWhereOrNull((e) => e.cid == int.parse(c));
      case ['avid', final a] when int.tryParse(a) != null:
        found = completed.firstWhereOrNull((e) => e.avid == int.parse(a));
      case _:
        return {
          'pass': false,
          'error': '--entry takes N, cid:C or avid:A, not "$entry"',
        };
    }
    if (found == null) {
      return {
        'pass': false,
        'error': entry == null
            ? 'no completed download with a video file'
            : 'no completed download for --entry $entry '
                  '(${completed.length} with a video file)',
        'completed': completed.length,
      };
    }
    final chosen = found;
    final merged = chosen.mergedPath!;
    final folder = Directory(path.dirname(merged));
    final base = path.basenameWithoutExtension(merged);
    final extras = [
      for (final f in folder.listSync().whereType<File>())
        if (path.basename(f.path).startsWith('$base.') &&
            !f.path.endsWith('.mp4'))
          path.basename(f.path).substring(base.length),
    ];
    unawaited(
      PageUtils.toVideoPage(
        aid: chosen.avid,
        cid: chosen.cid,
        cover: chosen.cover,
        title: chosen.showTitle,
        isVertical: chosen.pageData?.isVertical ?? false,
        extraArguments: {
          'sourceType': SourceType.file,
          'entry': chosen,
          'dirPath': chosen.entryDirPath,
          'heroTag': heroTag,
        },
      ),
    );
    PlDanmakuController.lastLoadedCount = -1;
    if (play) {
      await Future.delayed(const Duration(seconds: 5));
      final ctr = Get.find<VideoDetailController>(tag: heroTag)
        ..autoPlay = true;
      await ctr.playerInit(autoplay: true);
    }
    String? tabs;
    if (tab != null) {
      await Future.delayed(const Duration(seconds: 5));
      final ctr = Get.find<VideoDetailController>(tag: heroTag);
      final tabCtr = WpRead.tabsOf(ctr);
      tabs = 'tabs=${tabCtr.length}, showReply=${ctr.showReply}';
      if (tab < tabCtr.length) tabCtr.animateTo(tab);
    }
    await Future.delayed(Duration(seconds: hold));
    // read only: getInstance() would raise the player count
    final player = PlPlayerController.instance;
    final detail = Get.find<VideoDetailController>(tag: heroTag);
    final intro = Get.find<LocalIntroController>(tag: heroTag).intro.value;
    final shot = await _shot('offline');
    // `--fullscreen-reply`: the comments scrolled down, the video into
    // fullscreen and out again as the player's button does; where the list
    // is after, and whether it is the same list (its scroll state) or a new one
    // the page this check opened, checked before anything is done to it:
    // a page that does not validate is not read in another's place
    if (WpRead.find(heroTag) case (page: null, :final why)) {
      return {
        'pass': false,
        'measured': false,
        'error': 'the offline page does not validate: $why',
        'end': WpRead.read(heroTag),
      };
    }
    Map<String, Object?>? fullscreenReply;
    if (fullscreenReplyCheck) {
      // in this page only (a page under it is still mounted), and without
      // a dependency: Scrollable.maybeOf would make the comment depend on
      // the scroll view, and the check would change what it measures
      // (design §5 「自测」)
      ScrollableState? list() {
        ScrollableState? found;
        void visit(Element e) {
          if (found != null) return;
          if (e.widget is ReplyItemGrpc) {
            found = e.findAncestorStateOfType<ScrollableState>();
            return;
          }
          e.visitChildren(visit);
        }

        // this page only: gone or covered by another validation failure,
        // no list (and the step that wanted one says so)
        WpRead.find(heroTag).page?.subtree.visitChildren(visit);
        return found;
      }

      final before = list();
      final fs = PlPlayerController.instance;
      if (before == null || fs == null) {
        fullscreenReply = {
          'error': 'no comment list or no player',
          'page': WpRead.find(heroTag).why ?? 'validates',
        };
      } else {
        final to = math.min(600.0, before.position.maxScrollExtent);
        before.position.jumpTo(to);
        await Future.delayed(const Duration(seconds: 1));
        final at = before.position.pixels;
        await fs.triggerFullScreen(status: true);
        await Future.delayed(const Duration(seconds: 3));
        final during = list();
        final duringPixels = during?.position.pixels;
        await fs.triggerFullScreen(status: false);
        await Future.delayed(const Duration(seconds: 3));
        final after = list();
        fullscreenReply = {
          'scrolledTo': at,
          'during': duringPixels,
          'duringSameList': identical(during, before),
          'after': after?.position.pixels,
          'afterSameList': identical(after, before),
          'kept': after != null && (after.position.pixels - at).abs() < 1,
        };
      }
    }
    // `--fullscreen-esc`: Esc in fullscreen, as on the YouTube page's probe
    final esc = fullscreenEscCheck && PlPlayerController.instance != null
        ? await _fullScreenEsc(PlPlayerController.instance!)
        : null;
    // the first comment shown, opened as a tap on it would (评论详情)
    String? detailShot;
    var comments = 0;
    if (replyDetail) {
      ReplyItemGrpc? first;
      void visit(Element e) {
        if (e.widget case final ReplyItemGrpc w) {
          comments++;
          first ??= w;
        }
        e.visitChildren(visit);
      }

      // this page's comments only
      WpRead.find(heroTag).page?.subtree.visitChildren(visit);
      if (first case final w?) {
        w.replyReply?.call(w.replyItem, null);
        await Future.delayed(const Duration(seconds: 3));
        detailShot = await _shot('offline_detail');
      }
    }
    // every reading of the page, at the end (lib/utils/self_test_watch.dart)
    final end = WpRead.read(heroTag);
    return {
      'pass': true,
      // the page opened and was held, and read at the end: measured as the
      // endpoint is
      'measured': end['measured'] == true,
      'entry': {
        'index': completed.indexOf(chosen),
        'of': completed.length,
        'cid': chosen.cid,
        'avid': chosen.avid,
      },
      'end': end,
      'title': chosen.showTitle,
      'introPath': detail.localIntroPath,
      if (intro != null)
        'intro': {
          'title': intro.view.title,
          'owner': intro.card?.card?.name ?? intro.view.owner?.name,
          'follower': intro.card?.follower,
          'view': intro.view.stat?.view,
          'tags': intro.tags.length,
          'faces': intro.faces.length,
          'staff': intro.view.staff?.length ?? 0,
        },
      'shot': ?shot,
      if (replyDetail) ...{
        'commentWidgets': comments,
        'detailShot': detailShot,
      },
      'subtitles': [for (final s in detail.subtitles) s.lan],
      'subtitleIndex': detail.vttSubtitlesIndex.value,
      'extras': extras,
      'tabs': ?tabs,
      'fullscreenReply': ?fullscreenReply,
      'fullscreenEsc': ?esc,
      if (play) ...{
        'positionMs': player?.positionInMilliseconds ?? 0,
        'durationMs': player?.durationInMilliseconds ?? 0,
        'danmakuLoaded': PlDanmakuController.lastLoadedCount,
      },
    };
  }

  /// Diagnoses the local feed: the web API it uses (searchArchive, WBI) vs
  /// the app API (spaceArchive, app-signed), both anonymous.
  static Future<Map<String, dynamic>> _feed(int mid) async {
    final web = await MemberHttp.searchArchive(mid: mid, pn: 1, ps: 10);
    final app = await MemberHttp.spaceArchive(
      type: ContributeType.video,
      mid: mid,
    );
    final webOk = web is Success<SearchArchiveData>;
    final appOk = app is Success<SpaceArchiveData>;
    return {
      'pass': webOk,
      'mid': mid,
      'web_searchArchive': webOk
          ? 'ok, ${web.response.list?.vlist?.length ?? 0} items'
          : '$web',
      'app_spaceArchive': appOk
          ? 'ok, ${app.response.item?.length ?? 0} items'
          : '$app',
      if (appOk && (app.response.item?.isNotEmpty ?? false))
        'app_first_item': {
          'title': app.response.item!.first.title,
          'bvid': app.response.item!.first.bvid,
          'param': app.response.item!.first.param,
          'ctime': app.response.item!.first.ctime,
          'duration': app.response.item!.first.duration,
        },
    };
  }

  /// `--local-feed-probe MID`: the 本地 → 动态 page as the user meets it:
  /// MID followed locally (in the self-test profile only), the local page
  /// opened, and what its feed tab then shows — how many video cards, and
  /// whether it says fetching failed.
  static Future<Map<String, dynamic>> _localFeedProbe(int mid) async {
    await LocalLibrary.follow(mid);
    final clock = Stopwatch()..start();
    unawaited(Get.to(() => const Scaffold(body: LocalPage())));
    var cards = 0;
    var failedText = '';
    var emptyText = false;
    while (clock.elapsed < const Duration(seconds: 30)) {
      await Future.delayed(const Duration(milliseconds: 500));
      cards = 0;
      failedText = '';
      emptyText = false;
      void visit(Element e) {
        final w = e.widget;
        if (w is VideoCardH) cards++;
        if (w is Text) {
          final t = w.data ?? '';
          if (t.contains('获取失败')) failedText = t;
          if (t == '暂无投稿') emptyText = true;
        }
        e.visitChildren(visit);
      }

      void findFeed(Element e) {
        if (e.widget is LocalFeedTab) {
          e.visitChildren(visit);
          return;
        }
        e.visitChildren(findFeed);
      }

      WidgetsBinding.instance.rootElement?.visitChildren(findFeed);
      if (cards > 0 || failedText.isNotEmpty || emptyText) break;
    }
    final ms = clock.elapsedMilliseconds;
    Get.back();
    await LocalLibrary.unfollow(mid);
    return {
      'pass': cards > 0 && failedText.isEmpty,
      'mid': mid,
      'cards': cards,
      'ms': ms,
      'failed': failedText.isEmpty ? null : failedText,
      'empty': emptyText,
    };
  }

  static Future<Map<String, dynamic>> _localLibrary() async {
    const mid = 999999999999; // not a real UP, never collides with user data
    const key = 'av999999999999';
    final steps = <String, bool>{};
    void expect(String step, bool cond) => steps[step] = cond;

    final data = LocalLibrary.buildFavData(
      aid: 999999999999,
      bvid: 'BV_selftest',
      title: 'selftest item',
      durationSec: 3725,
      pubdate: 1700000000,
      mid: mid,
      author: 'selftest',
    );
    try {
      expect('notFollowedInitially', !LocalLibrary.isFollowed(mid));
      expect('followReturnsTrue', await LocalLibrary.toggleFollow(mid));
      expect('isFollowed', LocalLibrary.isFollowed(mid));
      await LocalLibrary.updateFollowInfo(mid, name: 'renamed');
      expect(
        'followInfoUpdated',
        LocalLibrary.followList().any(
          (f) => f.mid == mid && f.name == 'renamed',
        ),
      );
      expect('unfollowReturnsFalse', !await LocalLibrary.toggleFollow(mid));
      expect('notFollowedAfter', !LocalLibrary.isFollowed(mid));

      final folder = await LocalLibrary.createFolder('selftest folder');
      expect(
        'folderCreated',
        LocalLibrary.folders().any((f) => f.id == folder.id),
      );
      await LocalLibrary.renameFolder(folder.id, 'selftest renamed');
      expect(
        'folderRenamed',
        LocalLibrary.folders().any(
          (f) => f.id == folder.id && f.title == 'selftest renamed',
        ),
      );
      final ids = [for (final f in LocalLibrary.folders()) f.id];
      await LocalLibrary.reorderFolders([
        folder.id,
        ...ids.where((e) => e != folder.id),
      ]);
      expect('folderReordered', LocalLibrary.folders().first.id == folder.id);
      await LocalLibrary.reorderFolders(ids); // restore user order

      await LocalLibrary.setFolders(key, data, {folder.id});
      expect('favAdded', LocalLibrary.isFav(key));
      expect('favInFolder', LocalLibrary.folderCount(folder.id) == 1);
      final item = LocalLibrary.folderItems(folder.id).single.toVideoItem();
      expect('favItemTitle', item.title == 'selftest item');
      expect('favItemDuration', item.duration == 3725);
      expect('favItemPubdate', item.pubdate == 1700000000);

      await LocalLibrary.deleteFolder(folder.id);
      expect(
        'folderDeleted',
        !LocalLibrary.folders().any((f) => f.id == folder.id),
      );
      expect('favRemovedWithFolder', !LocalLibrary.isFav(key));
      expect(
        'defaultFolderKept',
        LocalLibrary.folders().any((f) => f.id == LocalLibrary.defaultFolderId),
      );
    } finally {
      // never leave test data behind
      await LocalLibrary.unfollow(mid);
      await LocalLibrary.setFolders(key, data, {});
      for (final f in LocalLibrary.folders()) {
        if (f.title.startsWith('selftest')) {
          await LocalLibrary.deleteFolder(f.id);
        }
      }
    }
    return {'pass': steps.values.every((e) => e), 'steps': steps};
  }

  /// `--download-transcribe BV [--yield-at F]`: a finished download is
  /// transcribed to its end in the background (DownloadTranscripts). The
  /// video is downloaded (480P, kept); what the list would show is sampled
  /// every second until its mark goes. With [yieldAt] (a fraction), a job of
  /// another "page" is started there — on the same file under another key —
  /// and stopped 8 s later: the background job is to give way, and go on
  /// from where it was once it is let.
  static Future<Map<String, dynamic>> _downloadTranscribe(
    String bvid, {
    double? yieldAt,
  }) async {
    final service = Get.find<DownloadService>();
    final transcripts = service.transcripts;
    // the transcript's state as it changes, from before the download: the
    // background run starts once the merge is done and can end while the
    // download's comments etc. are still being saved — before the timeline
    // below starts — so this is what sees it running, and under which key
    BiliDownloadEntryInfo? entry() =>
        [
          ...service.waitDownloadQueue,
          ...service.extrasQueue,
          ...service.downloadList,
        ].whereType<BiliDownloadEntryInfo>().firstWhereOrNull(
          (e) => e.bvid == bvid,
        );
    final states = <String>[];
    final runningKeys = <String>{};
    var runningSeen = false;
    double? runningFrom;
    void note() {
      final e = entry();
      // the key's form changes with the adapters (cid now, bili:<cid> then),
      // so its own key is written as `entry`, anything else as it is
      if (transcripts.running.value case final running?) {
        runningKeys.add(e != null && running == e.key ? 'entry' : running);
      }
      if (e == null) return;
      final state = transcripts.stateOf(e.key);
      if (state != null && state.running) {
        runningSeen = true;
        runningFrom ??= state.fraction;
      }
      // the percentages are when it was looked at, not what it went through
      final label = transcriptLabel(
        state,
        pending: e.transcriptPending,
      ).trim().replaceAll(RegExp(r'\d+%'), 'N%');
      if (label.isNotEmpty && states.lastOrNull != label) states.add(label);
    }

    final subscriptions = [
      transcripts.progress.listen((_) => note()),
      transcripts.running.listen((_) => note()),
    ];
    final Map<String, dynamic> result;
    try {
      result = await _downloadTranscribeRun(bvid, yieldAt: yieldAt);
    } finally {
      for (final s in subscriptions) {
        unawaited(s.cancel());
      }
    }
    result
      ..['states'] = states
      ..['runningSeen'] = runningSeen
      ..['runningFrom'] = runningFrom
      ..['runningKeys'] = runningKeys.toList();
    if (result['checks'] case final Map<String, bool> checks) {
      checks['seen running under its key'] = runningSeen;
    }
    result['pass'] = result['pass'] == true && runningSeen;
    return result;
  }

  static Future<Map<String, dynamic>> _downloadTranscribeRun(
    String bvid, {
    double? yieldAt,
  }) async {
    final asr = AsrService.to;
    if (!asr.modelsReady) return {'pass': false, 'reason': 'models missing'};
    final downloaded = await _download(bvid, 32, keep: true);
    if (downloaded['pass'] != true) {
      return {
        'pass': false,
        'reason': 'download failed',
        'download': downloaded,
      };
    }
    final service = Get.find<DownloadService>();
    final entry = service.downloadList
        .whereType<BiliDownloadEntryInfo>()
        .firstWhereOrNull(
          (e) => e.bvid == bvid && e.isCompleted && e.mergedPath != null,
        );
    final merged = entry?.mergedPath;
    if (entry == null || merged == null) {
      return {'pass': false, 'reason': 'no finished download'};
    }
    final cid = entry.cid;
    final key = entry.key;
    final transcripts = service.transcripts;
    final clock = Stopwatch()..start();
    final timeline = <String>[];
    String? last;
    var yielded = false;
    AsrSession? other;
    int? otherAt;
    final deadline = DateTime.now().add(const Duration(minutes: 15));
    while (DateTime.now().isBefore(deadline)) {
      final label = transcriptLabel(
        transcripts.stateOf(key),
        pending: entry.transcriptPending,
      ).trim();
      if (label != last) {
        timeline.add('${clock.elapsedMilliseconds ~/ 100 / 10} s: $label');
        last = label;
      }
      final fraction = transcripts.progress[key] ?? 0;
      if (yieldAt != null && !yielded && fraction >= yieldAt) {
        yielded = true;
        otherAt = clock.elapsedMilliseconds;
        timeline.add('${otherAt ~/ 100 / 10} s: another job starts');
        other = await asr.start(
          key: 'selftest-other-page',
          source: merged,
          cache: SubtitleCacheKey.local(merged),
        );
      }
      if (other != null &&
          otherAt != null &&
          clock.elapsedMilliseconds - otherAt > 8000) {
        timeline.add('${clock.elapsedMilliseconds ~/ 100 / 10} s: it stops');
        await asr.stop(only: other);
        other = null;
      }
      if (!entry.transcriptPending && other == null) break;
      await Future.delayed(const Duration(seconds: 1));
    }
    await asr.cache.flush();
    await TranscriptFiles.flush();
    final onDisk = File(path.join(entry.entryDirPath, 'entry.json'));
    final saved = onDisk.existsSync()
        ? jsonDecode(onDisk.readAsStringSync()) as Map
        : const {};
    final events = [
      for (final line in EventLog.recent)
        if (line.contains('[asr]') &&
            (line.contains('background') || line.contains('download $cid')))
          line,
    ];
    final checks = {
      'transcribed to the end': (transcripts.progress[key] ?? 0) >= 1,
      'the mark is gone': !entry.transcriptPending,
      'and from entry.json': !saved.containsKey('transcript_pending'),
      'the files are there': File(TranscriptFiles.srtPath(merged)).existsSync(),
      'gave way': yieldAt == null || events.any((e) => e.contains('gave way')),
      'nothing running': transcripts.running.value == null && !asr.hasJob,
    };
    return {
      'pass': checks.values.every((v) => v),
      'checks': checks,
      'timeline': timeline,
      'events': events,
      'seconds': clock.elapsedMilliseconds / 1000,
      'videoSeconds': entry.totalTimeMilli / 1000,
    };
  }

  /// `--asr-download-files BV [--asr-stop-at S]`: a download's transcript
  /// beside its video (TranscriptFiles). The video is downloaded (480P,
  /// kept), then
  /// 1. transcribed from its file, under its part's cache key, to [stopAt]
  ///    s: the cache keeping it writes `base.asr.srt` and `base.asr.json`,
  ///    the SRT the very text the session shows;
  /// 2. the two files deleted and the extras saved again: written from what
  ///    the cache has (a download of a part already transcribed);
  /// 3. the cache cleared: the entry beside the video puts it back, all of
  ///    it.
  static Future<Map<String, dynamic>> _asrDownloadFiles(
    String bvid, {
    required double stopAt,
  }) async {
    final asr = AsrService.to;
    if (!asr.modelsReady) return {'pass': false, 'reason': 'models missing'};
    final downloaded = await _download(bvid, 32, keep: true);
    if (downloaded['pass'] != true) {
      return {
        'pass': false,
        'reason': 'download failed',
        'download': downloaded,
      };
    }
    final service = Get.find<DownloadService>();
    final entry = service.downloadList
        .whereType<BiliDownloadEntryInfo>()
        .firstWhereOrNull(
          (e) => e.bvid == bvid && e.isCompleted && e.mergedPath != null,
        );
    final merged = entry?.mergedPath;
    if (entry == null || merged == null) {
      return {'pass': false, 'reason': 'no finished download'};
    }
    final key = SubtitleCacheKey.bilibili(entry.cid);
    final srt = File(TranscriptFiles.srtPath(merged));
    final json = File(TranscriptFiles.entryPath(merged));
    Future<bool> appear(File f) async {
      for (var i = 0; i < 50 && !f.existsSync(); i++) {
        await Future.delayed(const Duration(milliseconds: 100));
      }
      return f.existsSync();
    }

    void delete() {
      for (final f in [srt, json]) {
        if (f.existsSync()) f.deleteSync();
      }
    }

    // 1. transcribed after the download
    await asr.cache.clear();
    delete();
    final session = await asr.start(
      key: 'selftest-download-files',
      source: merged,
      cache: key,
    );
    final deadline = DateTime.now().add(const Duration(minutes: 10));
    while (session.state.value.isBusy &&
        session.transcript.coveredEnd(0) < stopAt &&
        DateTime.now().isBefore(deadline)) {
      await Future.delayed(const Duration(milliseconds: 200));
    }
    final shown = session.forDisplay(session.cues).toSrt();
    final covered = session.coveredSeconds;
    await asr.keepCache();
    await asr.stop(only: session);
    final afterSession = await appear(srt) && await appear(json);
    // what the cache kept last may be a moment behind what was shown:
    // compared as the entry has it
    final kept = await asr.cache.open(key, AsrService.recogniserId);
    final keptSrt = TranscriptFiles.displayed(kept).toSrt();
    final srtText = afterSession ? srt.readAsStringSync() : '';
    // 2. a download of a part already transcribed
    delete();
    await DownloadExtras.export(
      entry: entry,
      folder: path.dirname(merged),
      base: path.basenameWithoutExtension(merged),
      transcriptKey: key,
    );
    final afterExport = srt.existsSync() && json.existsSync();
    // 3. the cache gone
    await asr.cache.clear();
    final beside = await TranscriptFiles.read(
      merged,
      key,
      AsrService.recogniserId,
    );
    final adopted = beside != null && await asr.cache.adopt(beside);
    final restored = (await asr.cache.open(
      key,
      AsrService.recogniserId,
    )).coveredSeconds;
    // the adopted entry is written beside the video again: what is left
    // once it is done
    await asr.cache.flush();
    await TranscriptFiles.flush();
    final scratch = [
      for (final f in Directory(path.dirname(merged)).listSync())
        if (f.path.endsWith('.tmp')) path.basename(f.path),
    ];
    final checks = {
      'no scratch file left': scratch.isEmpty,
      'transcribed': covered > 0,
      'written as the cache kept it': afterSession,
      'the SRT is what the cache has, as shown': srtText == keptSrt,
      'written from the cache by the extras': afterExport,
      'put back in a cleared cache': adopted,
      'all of it': (restored - kept.coveredSeconds).abs() < 0.01,
    };
    return {
      'pass': checks.values.every((v) => v),
      'checks': checks,
      'covered': covered,
      'keptCovered': kept.coveredSeconds,
      'restored': restored,
      'shownIsKept': shown == keptSrt,
      'scratch': scratch,
      'srtLines': '\n'.allMatches(srtText).length,
      'srtHead': srtText.length > 400 ? srtText.substring(0, 400) : srtText,
      'video': merged,
    };
  }

  /// `--download-queue A B [--shots DIR]`: what the cache page shows while
  /// B downloads behind A, whose merge failed — its video stream is damaged
  /// just before the merge, as a bad transfer left one in the user's queue
  /// (user 2026-10-23: 「未显示正在下载的那个」, only the failed one shown).
  /// Sampled every 0.5 s on the page itself: the one item of 「正在缓存」,
  /// its count, and whether B is in the list below; B must be seen while it
  /// is the one working (downloading, or saving its extras — waiting behind
  /// another's it may not be). `--damage-times N`
  /// (default 99, every merge as the user's did): A's merges damaged.
  static Future<Map<String, dynamic>> _downloadQueue(
    String a,
    String b, {
    required int damageTimes,
  }) async {
    final service = Get.find<DownloadService>();
    await service.waitForInitialization;
    final resA = await VideoHttp.videoIntro(bvid: a);
    final resB = await VideoHttp.videoIntro(bvid: b);
    if (resA is! Success<VideoDetailData> ||
        resB is! Success<VideoDetailData>) {
      return {'pass': false, 'error': 'videoIntro failed: $resA / $resB'};
    }
    final detailA = resA.response;
    final detailB = resB.response;
    final pageA = detailA.pages!.first;
    final pageB = detailB.pages!.first;
    final cidA = pageA.cid!;
    final cidB = pageB.cid!;
    Future<void> clean() async {
      for (final e in [
        ...service.downloadList,
        ...service.waitDownloadQueue,
      ].whereType<BiliDownloadEntryInfo>()) {
        if (e.cid == cidA || e.cid == cidB) {
          await service.deleteDownload(
            entry: e,
            removeList: true,
            removeQueue: true,
            deleteExported: true,
          );
        }
      }
    }

    await clean();
    // the middle third of A's video overwritten, its length kept: complete
    // to the transfer, damaged to the merge (box headers in it)
    var damaged = 0;
    DownloadService.selfTestBeforeMerge = (entry) async {
      if (entry.cid != cidA || damaged >= damageTimes) return;
      damaged++;
      final file = File(
        path.join(
          entry.entryDirPath,
          entry.streamTypeTag,
          PathUtils.videoNameType2,
        ),
      );
      final length = file.lengthSync();
      final raf = await file.open(mode: FileMode.append);
      try {
        final junk = Uint8List(1 << 20)..fillRange(0, 1 << 20, 0xA5);
        for (var at = length ~/ 3; at < length * 2 ~/ 3; at += junk.length) {
          await raf.setPosition(at);
          await raf.writeFrom(junk, 0, math.min(junk.length, length - at));
        }
      } finally {
        await raf.close();
      }
    };
    final quality = VideoQuality.fromCode(80);
    BiliDownloadEntryInfo? find(int cid) =>
        [
          ...service.waitDownloadQueue,
          ...service.extrasQueue,
          ...service.downloadList,
        ].whereType<BiliDownloadEntryInfo>().firstWhereOrNull(
          (e) => e.cid == cid,
        );

    // the export folders there before A: a new one when A has stopped is
    // its own (B starts only after that), left behind by its failed merges
    // unless the merge removed it (feature-logs/download-platforms AC1)
    final exportDir = Directory(await DownloadService.exportDir());
    Set<String> exportFolders() => {
      for (final e in exportDir.listSync())
        if (e is Directory &&
            !RegExp(
              r'^(s_)?\d+$',
              caseSensitive: false,
            ).hasMatch(path.basename(e.path)))
          path.basename(e.path),
    };
    final foldersBefore = exportFolders();
    final trailA = _StatusTrail(service, () => find(cidA));
    try {
      final started = DateTime.now();
      double at() => DateTime.now().difference(started).inMilliseconds / 1000;
      final statusesA = <String>[];
      String? lastA;
      void noteA() {
        final s = find(cidA)?.status.name ?? 'none';
        if (s != lastA) statusesA.add('${at()}: ${lastA = s}');
      }

      trailA.start();
      service.downloadVideo(pageA, detailA, null, quality);
      // A merged and failed for good (or, retried, done): B is downloaded
      // behind it. Failed for good is the "no more retries" line or a
      // failure that held for 3 s, not the moment a merge fails: a retry
      // follows that a second or two later, and a B queued in between had
      // A's retry restarted as a start of the user's (its retries counted
      // from nothing again, B hidden behind it)
      bool gaveUpA() => EventLog.entries(since: started).any(
        (e) =>
            e.$2.contains('[download] $cidA: ') &&
            e.$2.contains('no more retries'),
      );
      DateTime? failedSince;
      final untilA = DateTime.now().add(const Duration(minutes: 10));
      while (DateTime.now().isBefore(untilA)) {
        await Future.delayed(const Duration(milliseconds: 500));
        noteA();
        final e = find(cidA);
        failedSince = e != null && e.status.isFailed
            ? failedSince ?? DateTime.now()
            : null;
        if (damaged > 0 &&
            e != null &&
            (service.downloadList.contains(e) ||
                gaveUpA() ||
                (failedSince != null &&
                    DateTime.now().difference(failedSince) >=
                        const Duration(seconds: 3)))) {
          break;
        }
      }
      if (damaged == 0) {
        return {'pass': false, 'error': 'A never merged', 'a': statusesA};
      }
      final aAfterMerge = find(cidA)?.status.name;
      final aExportFolderLeft = exportFolders()
          .difference(foldersBefore)
          .isNotEmpty;
      final fileA = find(cidA)?.entryDirPath;
      final aStreamsLeft = fileA == null
          ? null
          : [
              for (final f in Directory(fileA).listSync(recursive: true))
                if (f is File &&
                    path.basename(f.path).startsWith(RegExp('video|audio')))
                  '${path.basename(f.path)} ${f.lengthSync()}',
            ];

      unawaited(Get.to(() => const DownloadPage()));
      await Future.delayed(const Duration(milliseconds: 1500));
      service.downloadVideo(pageB, detailB, null, quality);

      String phaseB() {
        bool hasB(Iterable<DownloadEntry> list) =>
            list.whereType<BiliDownloadEntryInfo>().any((e) => e.cid == cidB);
        if (hasB(service.waitDownloadQueue)) {
          return service.curCid == 'bili:$cidB' ? 'downloading' : 'queued';
        }
        if (hasB(service.extrasQueue)) return 'extras';
        if (hasB(service.downloadList)) return 'done';
        return 'none';
      }

      final timeline = <Map<String, Object?>>[];
      final shots = <String?>[];
      var invisible = 0.0;
      final until = DateTime.now().add(const Duration(minutes: 15));
      var doneAt = 0.0;
      while (DateTime.now().isBefore(until)) {
        await Future.delayed(const Duration(milliseconds: 500));
        noteA();
        final slot = <int>[];
        final list = <int>[];
        void visit(Element e) {
          // the one of 「正在缓存」 is the item without a delete action
          if (e.widget case final DetailItem item) {
            (item.onDelete == null ? slot : list).add(
              (item.entry as BiliDownloadEntryInfo).cid,
            );
          }
          e.visitChildren(visit);
        }

        WidgetsBinding.instance.rootElement?.visitChildren(visit);
        final count = _visibleTexts().firstWhereOrNull(
          (t) => t.startsWith('正在缓存'),
        );
        final phase = phaseB();
        final statusB = find(cidB)?.status;
        final seen = slot.contains(cidB) || list.contains(cidB);
        final working =
            phase == 'downloading' ||
            phase == 'done' ||
            statusB == DownloadStatus.savingExtras;
        if (working && !seen) invisible += 0.5;
        final row = {
          't': at(),
          'b': phase,
          'bStatus': statusB?.name,
          'slot': [
            for (final c in slot) c == cidA ? 'A' : (c == cidB ? 'B' : '$c'),
          ],
          'count': count,
          'bListed': list.contains(cidB),
          'a': find(cidA)?.status.name,
        };
        final last = timeline.lastOrNull;
        if (last == null ||
            last['b'] != row['b'] ||
            last['bStatus'] != row['bStatus'] ||
            '${last['slot']}' != '${row['slot']}' ||
            last['count'] != row['count'] ||
            last['bListed'] != row['bListed'] ||
            last['a'] != row['a']) {
          timeline.add(row);
          shots.add(await _shot('queue_${timeline.length}_$phase'));
        }
        if (phase == 'done') {
          if (doneAt == 0) doneAt = at();
          if (at() - doneAt > 3) break;
        }
      }
      Get.back();
      return {
        'pass': phaseB() == 'done' && invisible == 0,
        'damagedMerges': damaged,
        'downloadLog': [
          for (final line in EventLog.recent)
            if (line.contains('[download]')) line,
        ],
        'cidA': cidA,
        'cidB': cidB,
        'aStatuses': statusesA,
        // every status A went through, each as it was set (aStatuses is
        // sampled every 500 ms and misses the short ones)
        'aStatusTransitions': trailA.statuses,
        'aAfterMerge': aAfterMerge,
        'aExportFolderLeft': aExportFolderLeft,
        'aStreamsAfterMerge': aStreamsLeft,
        'bInvisibleSeconds': invisible,
        'timeline': timeline,
        'shots': shots,
      };
    } finally {
      DownloadService.selfTestBeforeMerge = null;
      trailA.stop();
      await clean();
    }
  }

  /// `--download-list-shots DIR --shots OUT`: the download list as drawn
  /// (feature-logs/download-platforms AC1 截图对比), from fixed records and
  /// with no network. DIR (the repo's `test/fixtures/download_list`) is
  /// copied into a fresh download folder, one entry is set watched half way
  /// and one to the end, and six shots are taken: the list, the two-part
  /// video's page, the bangumi's page, an entry's and a group's long-press
  /// menu, and a search that finds two entries. Builds are compared shot by
  /// shot, pixel by pixel, so the window is set to one size first and every
  /// row is opened through its callback (a tap's ink ripple would still be
  /// fading in the shot).
  static Future<Map<String, dynamic>> _downloadListShots(
    String fixtures,
  ) async {
    if (_shots == null) return {'pass': false, 'error': 'no --shots DIR'};
    final from = Directory(fixtures);
    if (!from.existsSync()) return {'pass': false, 'error': 'no $fixtures'};
    final service = Get.find<DownloadService>();
    await service.waitForInitialization;
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      await SelfTestWindow.setSize(const Size(1000, 720));
      await Future.delayed(const Duration(seconds: 1));
    }

    final oldRoot = downloadPath;
    final root = Directory(path.join(appSupportDirPath, 'download_list_shots'));
    if (root.existsSync()) await root.delete(recursive: true);
    for (final e in from.listSync(recursive: true)) {
      if (e is! File) continue;
      final to = File(
        path.join(root.path, path.relative(e.path, from: from.path)),
      );
      await to.parent.create(recursive: true);
      await e.copy(to.path);
    }
    downloadPath = root.path;
    service.reloadDownloadList();
    await service.waitForInitialization;

    Element? under(Element? root, bool Function(Element) test) {
      Element? found;
      void visit(Element e) {
        if (found != null) return;
        if (test(e)) {
          found = e;
          return;
        }
        e.visitChildren(visit);
      }

      root?.visitChildren(visit);
      return found;
    }

    // the routes below stay in the tree (the home page has a 搜索 too): look
    // on the list page only
    Element? list() => _findElement((e) => e.widget is DownloadPage);
    InkWell? inkAbove(Element? e) {
      InkWell? found;
      e?.visitAncestorElements((a) {
        if (a.widget case final InkWell w) found = w;
        return found == null;
      });
      return found;
    }

    List<String> menu() {
      final dialog = _findElement((e) => e.widget is SimpleDialog);
      final texts = <String>[];
      void visit(Element e) {
        if (e.widget case final Text t) texts.add(_textOf(t));
        e.visitChildren(visit);
      }

      dialog?.visitChildren(visit);
      return texts;
    }

    Future<void> settle() => Future.delayed(const Duration(milliseconds: 1500));
    // the fixtures' two-part video, its first part watched half way, and the
    // official client's episode, watched to the end
    const groupTitle = '夹具：同一视频的两个分P';
    const bangumiTitle = '夹具番剧';
    const halfCid = 279001;
    const watchedCid = 279004;
    final bili = service.downloadList.whereType<BiliDownloadEntryInfo>();
    final half = bili.firstWhereOrNull((e) => e.cid == halfCid);
    final watched = bili.firstWhereOrNull((e) => e.cid == watchedCid);
    final shots = <String?>[];
    final result = <String, dynamic>{
      'entries': service.downloadList.length,
      'shots': shots,
    };
    var routes = 0;
    try {
      if (half == null || watched == null) {
        return result
          ..['pass'] = false
          ..['error'] = 'fixtures without cid $halfCid / $watchedCid';
      }
      await GStorage.watchProgress.put('$halfCid', half.totalTimeMilli ~/ 2);
      await GStorage.watchProgress.put('$watchedCid', watched.totalTimeMilli);

      unawaited(Get.to(() => const DownloadPage()));
      routes++;
      await settle();
      result['seasonBadge'] = under(list(), _isText('番剧')) != null;
      shots.add(await _shot('list_1_cache'));
      // the scale of the screen the window opened on (Windows picks it) and
      // so the size of all six shots: shots are compared at one size only
      final view = WidgetsBinding.instance.renderViews.first.flutterView;
      result['devicePixelRatio'] = view.devicePixelRatio;
      result['shotSize'] =
          '${view.physicalSize.width.round()}x'
          '${view.physicalSize.height.round()}';

      for (final (title, name) in const [
        (groupTitle, 'list_2_group'),
        (bangumiTitle, 'list_3_bangumi'),
      ]) {
        inkAbove(under(list(), _isText(title)))?.onTap?.call();
        await settle();
        shots.add(await _shot(name));
        Get.back();
        await settle();
      }

      inkAbove(
        under(
          list(),
          (e) => e.widget is Text && _textOf(e.widget as Text) == watched.title,
        ),
      )?.onLongPress?.call();
      await settle();
      result['entryMenu'] = menu();
      shots.add(await _shot('list_4_entry_menu'));
      Get.back();
      await settle();

      inkAbove(
        under(list(), _isText(groupTitle)),
      )?.onLongPress?.call();
      await settle();
      result['groupMenu'] = menu();
      shots.add(await _shot('list_5_group_menu'));
      Get.back();
      await settle();

      final search = under(
        list(),
        (e) =>
            e.widget is IconButton && (e.widget as IconButton).tooltip == '搜索',
      );
      (search?.widget as IconButton?)?.onPressed?.call();
      await settle();
      if (search != null) routes++;
      final ctr = Get.find<DownloadSearchController>();
      ctr.editController.text = '两个分P';
      // no caret blinking in the shot
      ctr.focusNode.unfocus();
      await ctr.onRefresh();
      await settle();
      result['searchHits'] = ctr.loadingState.value.data?.length;
      shots.add(await _shot('list_6_search'));

      const menuItems = ['删除', '同步弹幕和评论'];
      result['pass'] =
          shots.length == 6 &&
          shots.every((s) => s != null && !s.startsWith('failed')) &&
          result['seasonBadge'] == true &&
          const ListEquality<String>().equals(result['entryMenu'], menuItems) &&
          const ListEquality<String>().equals(result['groupMenu'], menuItems) &&
          result['searchHits'] == 2;
      return result;
    } finally {
      for (var i = 0; i < routes; i++) {
        Get.back();
        await Future.delayed(const Duration(milliseconds: 500));
      }
      await GStorage.watchProgress.deleteAll(['$halfCid', '$watchedCid']);
      downloadPath = oldRoot;
      service.reloadDownloadList();
      await service.waitForInitialization;
      try {
        await root.delete(recursive: true);
      } catch (_) {}
    }
  }

  /// Queues every part of [bvid] at [qn] and waits, without a deadline,
  /// until each is complete with its extras saved, or nothing has moved
  /// for 30 minutes. Keeps everything; reports each part's state.
  static Future<Map<String, dynamic>> _downloadAll(String bvid, int qn) async {
    final service = Get.find<DownloadService>();
    await service.waitForInitialization;
    final res = await VideoHttp.videoIntro(bvid: bvid);
    if (res is! Success<VideoDetailData>) {
      return {'pass': false, 'error': 'videoIntro failed: $res'};
    }
    final detail = res.response;
    final pages = detail.pages!;
    final cids = {for (final p in pages) p.cid!};
    final quality = VideoQuality.fromCode(qn);
    for (final page in pages) {
      service.downloadVideo(page, detail, null, quality);
    }

    List<BiliDownloadEntryInfo> ours() =>
        [
              ...service.waitDownloadQueue,
              ...service.extrasQueue,
              ...service.downloadList,
            ]
            .whereType<BiliDownloadEntryInfo>()
            .where((e) => cids.contains(e.cid))
            .toList();
    bool finished(BiliDownloadEntryInfo e) =>
        e.isCompleted && !e.extrasPending && !service.isSavingExtras(e);
    Map<String, int> counts() {
      final out = <String, int>{};
      final seen = <int>{};
      for (final e in ours()) {
        if (!seen.add(e.cid)) continue;
        final k = finished(e) ? 'done' : e.status.name;
        out[k] = (out[k] ?? 0) + 1;
      }
      return out;
    }

    _progress = () => {
      'parts': cids.length,
      'counts': counts(),
      'current': switch (service.curDownload.value) {
        final BiliDownloadEntryInfo e when cids.contains(e.cid) => {
          'page': e.pageData?.page,
          'status': e.status.name,
          'progress': (e.progress.value * 1000).round() / 10,
        },
        _ => null,
      },
      'lastError': service.lastError,
    };
    var lastKey = '';
    var lastMove = DateTime.now();
    while (true) {
      await Future.delayed(const Duration(seconds: 10));
      final entries = ours();
      final done = {for (final e in entries) if (finished(e)) e.cid};
      if (done.length == cids.length) break;
      final cur = service.curDownload.value;
      final key =
          '${done.length} ${cur?.key} ${cur?.progress.value} '
          '${entries.map((e) => e.status.name).join(',')}';
      if (key != lastKey) {
        lastKey = key;
        lastMove = DateTime.now();
      } else if (DateTime.now().difference(lastMove) >
          const Duration(minutes: 30)) {
        break;
      }
    }
    final entries = ours();
    final parts = [
      for (final p in pages)
        if (entries.firstWhereOrNull((e) => e.cid == p.cid) case final e?)
          {
            'page': p.page,
            'state': finished(e) ? 'done' : e.status.name,
            'quality': e.qualityLabel,
            'folder': e.entryDirPath,
          }
        else
          {'page': p.page, 'state': 'missing'},
    ];
    final allDone = parts.every((p) => p['state'] == 'done');
    return {
      'pass': allDone,
      'bvid': bvid,
      'title': detail.title,
      'counts': counts(),
      'lastError': service.lastError,
      'parts': parts,
    };
  }

  static Future<Map<String, dynamic>> _download(
    String bvid,
    int qn, {
    required bool keep,
  }) async {
    final service = Get.find<DownloadService>();
    await service.waitForInitialization;

    // `hot`: first video of the current popular list, so the test does not
    // depend on one video staying online
    if (bvid == 'hot') {
      final hot = await VideoHttp.hotVideoList(pn: 1, ps: 10);
      final picked = hot is Success<List<HotVideoItemModel>>
          ? hot.response.firstWhereOrNull((e) => e.bvid != null)?.bvid
          : null;
      if (picked == null) {
        return {'pass': false, 'error': 'hot list failed: $hot'};
      }
      bvid = picked;
    }
    final res = await VideoHttp.videoIntro(bvid: bvid);
    if (res is! Success<VideoDetailData>) {
      return {'pass': false, 'error': 'videoIntro failed: $res'};
    }
    final detail = res.response;
    final page = detail.pages!.first;
    final cid = page.cid!;

    // start from a clean state
    for (final e in [
      ...service.downloadList,
      ...service.waitDownloadQueue,
    ].whereType<BiliDownloadEntryInfo>()) {
      if (e.cid == cid) {
        await service.deleteDownload(
          entry: e,
          removeList: true,
          removeQueue: true,
          deleteExported: true,
        );
      }
    }

    // the stream picked, read where the merge is about to start: its
    // folder and index.json are removed once the merge has worked
    String? streamKey;
    final beforeMerge = DownloadService.selfTestBeforeMerge;
    DownloadService.selfTestBeforeMerge = (entry) async {
      if (entry.cid == cid) streamKey = _streamKeyOf(entry);
      await beforeMerge?.call(entry);
    };
    final logSince = DateTime.now();
    // every status it goes through, each as it is set ([statuses] below is
    // sampled every 500 ms: a merge shorter than that is seen or not)
    final trail = _StatusTrail(
      service,
      () =>
          [
            ...service.waitDownloadQueue,
            ...service.extrasQueue,
            ...service.downloadList,
          ].whereType<BiliDownloadEntryInfo>().firstWhereOrNull(
            (e) => e.cid == cid,
          ),
    )..start();
    final quality = VideoQuality.fromCode(qn);
    service.downloadVideo(page, detail, null, quality);

    final statuses = <String>[];
    // the one bar over all parts, sampled: [seconds, status, %, label]
    final timeline = <List<Object?>>[];
    final started = DateTime.now();
    void sample() {
      final e =
          [
            ...service.waitDownloadQueue,
            ...service.extrasQueue,
            ...service.downloadList,
          ].whereType<BiliDownloadEntryInfo>().firstWhereOrNull(
            (e) => e.cid == cid,
          );
      if (e == null) return;
      final p = e.progress;
      final row = [
        DateTime.now().difference(started).inMilliseconds / 1000,
        e.status.name,
        (p.value * 1000).round() / 10,
        p.extrasLabel ??
            (p.mediaTotal > 0 ? '${p.mediaReceived}/${p.mediaTotal}' : null),
        service.isSavingExtras(e),
      ];
      final last = timeline.lastOrNull;
      // a row per change (not per tick)
      if (last == null ||
          last[1] != row[1] ||
          last[2] != row[2] ||
          last[3] != row[3]) {
        timeline.add(row);
      }
    }

    final deadline = DateTime.now().add(const Duration(minutes: 15));
    BiliDownloadEntryInfo? done;
    try {
      while (DateTime.now().isBefore(deadline)) {
        await Future.delayed(const Duration(milliseconds: 500));
        sample();
        final cur = service.curDownload.value;
        if (cur is BiliDownloadEntryInfo && cur.cid == cid) {
          final s = cur.status.name;
          if (statuses.isEmpty || statuses.last != s) statuses.add(s);
          if (s.startsWith('fail')) {
            return {
              'pass': false,
              'error': 'download status $s: ${service.lastError}',
              'statuses': statuses,
            };
          }
        }
        done = service.downloadList
            .whereType<BiliDownloadEntryInfo>()
            .firstWhereOrNull((e) => e.cid == cid);
        if (done != null) break;
      }
    } finally {
      DownloadService.selfTestBeforeMerge = beforeMerge;
      if (done == null) trail.stop();
    }
    if (done == null) {
      return {'pass': false, 'error': 'timeout', 'statuses': statuses};
    }

    // extras run after completion: let them finish so the folder report
    // includes them (deleting below would cancel them anyway)
    final savingAtCompletion = service.isSavingExtras(done);
    final valueAtCompletion = done.progress.value;
    final extras = service.extrasDone(done.key);
    if (extras != null) {
      var finished = false;
      unawaited(extras.whenComplete(() => finished = true));
      final until = DateTime.now().add(const Duration(minutes: 5));
      while (!finished && DateTime.now().isBefore(until)) {
        await Future.delayed(const Duration(milliseconds: 500));
        sample();
      }
    }
    // the job's own completion (status, entry.json) runs right after
    await Future.delayed(const Duration(milliseconds: 200));
    sample();
    trail.stop();
    final values = [for (final r in timeline) r[2] as double];
    var monotonic = true;
    for (var i = 1; i < values.length; i++) {
      if (values[i] < values[i - 1]) monotonic = false;
    }
    final merged = done.mergedPath;
    final mergedFile = merged == null ? null : File(merged);
    final streamDir = path.join(done.entryDirPath, done.streamTypeTag);
    final leftovers = [
      PathUtils.videoNameType2,
      PathUtils.audioNameType2,
      PathUtils.videoNameType1,
    ].where((n) => File(path.join(streamDir, n)).existsSync()).toList();
    final entryJson = File(path.join(done.entryDirPath, 'entry.json'));
    final savedMergedPath = entryJson.existsSync()
        ? (jsonDecode(await entryJson.readAsString()) as Map)['merged_path']
        : null;
    final saved = entryJson.existsSync()
        ? jsonDecode(await entryJson.readAsString()) as Map
        : null;
    final info = merged == null
        ? null
        : File(path.join(path.dirname(merged), DownloadExtras.infoName));

    final result = <String, dynamic>{
      // through the parallel fetch: what came from the pieces kept on disk
      'fetchStats': PlPlayerController.fetchStats.toString(),
      'bvid': bvid,
      'cid': cid,
      'quality': done.qualityPithyDescription,
      'statuses': statuses,
      'statusTransitions': trail.statuses,
      'mergedPath': merged,
      'mergedExists': mergedFile?.existsSync() ?? false,
      'mergedBytes': mergedFile?.existsSync() == true
          ? mergedFile!.lengthSync()
          : 0,
      'downloadedBytes': done.totalBytes,
      'streamLeftovers': leftovers,
      'entryJsonMergedPath': savedMergedPath,
      'progress': {
        'savingExtrasAtCompletion': savingAtCompletion,
        'percentAtCompletion': (valueAtCompletion * 1000).round() / 10,
        'savingExtrasAfter': service.isSavingExtras(done),
        'final': (done.progress.value * 1000).round() / 10,
        'monotonic': monotonic,
        'extrasPendingSaved': entryJson.existsSync()
            ? (jsonDecode(await entryJson.readAsString())
                  as Map)['extras_pending']
            : null,
        'timeline': timeline,
      },
      'entryDir': done.entryDirPath,
      // per-video folder contents (video + danmaku / subtitles / comments)
      if (merged != null)
        'folderFiles': {
          for (final f in Directory(path.dirname(merged)).listSync())
            if (f is File) path.basename(f.path): f.lengthSync(),
        },
      // what the download wrote down (feature-logs/download-platforms AC1):
      // the record's keys, the values the play URL's resolve put in it and
      // their copy in the export's own record, the stream picked, and the
      // tracks the merge wrote
      'entryJsonKeys': saved?.keys.map((k) => '$k').sorted(),
      'entryFields': _resolvedFields(saved),
      if (info != null)
        'exportFields': _resolvedFields(
          info.existsSync()
              ? jsonDecode(await info.readAsString()) as Map
              : null,
        ),
      'streamKey': streamKey,
      if (merged != null) 'mergedStreams': await _streamsOf(merged),
      'downloadLog': [
        for (final (_, line) in EventLog.entries(since: logSince))
          if (line.contains('[download]')) line,
      ],
    };
    final prog = result['progress'] as Map;
    result['pass'] =
        merged != null &&
        result['mergedExists'] == true &&
        (result['mergedBytes'] as int) > 0 &&
        leftovers.isEmpty &&
        savedMergedPath == merged &&
        prog['monotonic'] == true &&
        prog['final'] == 100.0 &&
        prog['savingExtrasAfter'] == false &&
        prog['extrasPendingSaved'] == null;

    if (!keep) {
      await service.deleteDownload(
        entry: done,
        removeList: true,
        deleteExported: true,
      );
      result['cleanedUp'] = !(mergedFile?.existsSync() ?? false);
    }
    return result;
  }

  /// The fields of a download record ([json]: `entry.json`, or the
  /// export's `librepili.json`) that the play URL's resolve writes
  /// (DownloadHttp.getVideoUrl), with the size of the stream picked; a key
  /// the record does not have is left out, not reported as null.
  static Map<String, Object?>? _resolvedFields(Map? json) => json == null
      ? null
      : {
          for (final key in const [
            'media_type',
            'type_tag',
            'video_quality',
            'quality_pithy_description',
            'has_dash_audio',
          ])
            if (json.containsKey(key)) key: json[key],
          for (final part in const ['page_data', 'ep'])
            if (json[part] case final Map size) ...{
              '$part.width': size['width'],
              '$part.height': size['height'],
            },
        };

  /// The key the download service gives the stream [entry] is downloading
  /// (its private `_streamKey`, restated: dash `id/codecid/WxH` of the video
  /// and the audio picked, or the durl segment sizes), read from the
  /// `index.json` in the stream folder; null when there is none.
  static String? _streamKeyOf(BiliDownloadEntryInfo entry) {
    final file = File(
      path.join(entry.entryDirPath, entry.streamTypeTag, 'index.json'),
    );
    if (!file.existsSync()) return null;
    try {
      final json = jsonDecode(file.readAsStringSync());
      if (json is! Map) return 'not a map';
      String first(Object? list) {
        if (list is! List || list.isEmpty || list.first is! Map) return '';
        final f = list.first as Map;
        return '${f['id']}/${f['codecid']}/${f['width']}x${f['height']}';
      }

      if (json['video'] != null) {
        return 'dash:${first(json['video'])}:${first(json['audio'])}';
      }
      if (json['segment_list'] case final List segments) {
        return 'durl:${segments.map((e) => e is Map ? e['bytes'] : null).join(',')}';
      }
      return 'neither dash nor durl';
    } catch (e) {
      return 'unreadable: $e';
    }
  }

  /// The tracks in [file] as ffmpeg names them (`Video: h264`, `Audio:
  /// aac`), in order. Read with `ffmpeg -i` (the ffmpeg on PATH; ffprobe is
  /// not always there): desktop only, null without one.
  static Future<List<String>?> _streamsOf(String file) async {
    if (!Platform.isWindows && !Platform.isLinux && !Platform.isMacOS) {
      return null;
    }
    try {
      final res = await Process.run('ffmpeg', ['-hide_banner', '-i', file]);
      return [
        for (final m in RegExp(
          r'Stream #\d+:\d+.*?: (\w+): (\w+)',
        ).allMatches('${res.stderr}'))
          '${m[1]}: ${m[2]}',
      ];
    } catch (_) {
      return null;
    }
  }
}

/// Every status one download goes through, in order, each read as it is set
/// rather than sampled: the download service follows each change of an
/// entry's status with a notification (the current download refreshed, a
/// list changed, the entry's progress told), and the status is read on every
/// one of them. [find] gives the entry (null before it is created).
final class _StatusTrail {
  _StatusTrail(this.service, this.find);

  final DownloadService service;
  final DownloadEntry? Function() find;

  /// Adjacent repeats dropped; `none` while there is no entry.
  final statuses = <String>[];
  final _subscriptions = <StreamSubscription<Object?>>[];
  DownloadEntry? _entry;

  void start() {
    _subscriptions.addAll([
      service.curDownload.listen((_) => _note()),
      service.waitDownloadQueue.listen((_) => _note()),
      service.extrasQueue.listen((_) => _note()),
    ]);
    service.flagNotifier.add(_note);
    _note();
  }

  void _note() {
    final entry = find();
    if (!identical(entry, _entry)) {
      _entry?.progress.removeListener(_note);
      _entry = entry?..progress.addListener(_note);
    }
    final status = entry?.status.name ?? 'none';
    if (statuses.lastOrNull != status) statuses.add(status);
  }

  void stop() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    _subscriptions.clear();
    service.flagNotifier.remove(_note);
    _entry?.progress.removeListener(_note);
    _entry = null;
  }
}

/// 调试模式's overlay as a probe sees it (`--debug-overlay`): its lines once
/// a second, a shot every few, and a line of its own counting up in place —
/// whether anything else reports progress during the run or not.
class _OverlayWatch {
  final _samples = <Map<String, Object?>>[];
  final _shots = <String?>[];
  Timer? _timer;
  var _ticks = 0;

  /// Keys whose line changed while it stayed one line.
  final _inPlace = <String>{};
  final _lastText = <String, String>{};
  var _maxLines = 0;
  var _mpvNonErrors = 0;
  var _eventLines = 0;

  void start() {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    _ticks++;
    // the probe's own line: 0..100 over 20 s, in place; then left alone,
    // to go 15 s later
    if (_ticks <= 20) {
      final n = _ticks * 5;
      DebugOverlay.progress('selftest', 'selftest', () => 'overlay probe $n%');
    }
    // the bars shown before a shot: the lines move up above them
    if (_ticks == 11) PlPlayerController.instance?.controls = true;
    if (_ticks == 42) unawaited(_menu());
    final lines = DebugOverlay.model.lines;
    if (lines.length > _maxLines) _maxLines = lines.length;
    final byKey = <String, int>{};
    var events = 0;
    for (final line in lines) {
      final key = line.key;
      if (key == null) {
        events++;
        if (line.text.contains('[mpv]') &&
            !line.text.contains('[mpv] error') &&
            !line.text.contains('[mpv] fatal')) {
          _mpvNonErrors++;
        }
        continue;
      }
      byKey[key] = (byKey[key] ?? 0) + 1;
      final was = _lastText[key];
      if (was != null && was != line.text) _inPlace.add(key);
      _lastText[key] = line.text;
    }
    // a key on two lines at once would not be in place
    _inPlace.removeWhere((key) => (byKey[key] ?? 0) > 1);
    _eventLines = math.max(_eventLines, events);
    _samples.add({
      's': _ticks,
      'lines': [for (final line in lines) line.text],
    });
    if (_ticks % 4 == 0 && _ticks <= 40) {
      SelfTest._shot(
        'debug_overlay_${_ticks.toString().padLeft(2, '0')}',
      ).then(_shots.add);
    }
  }

  /// 调试模式 in the player's ⋮ menu: off and on again from there, at once.
  final _menuSteps = <String, Object?>{};
  Future<void> _menu() async {
    PlPlayerController.instance?.controls = true;
    await Future.delayed(const Duration(milliseconds: 500));
    _menuSteps['opened'] = await SelfTest._tapTooltip('更多设置');
    // near the end of a long list: scrolled to, as a viewer would
    // (a lazy list may not have built it yet: the list's end first)
    final tile = SelfTest._findElement(SelfTest._isText('调试模式'));
    _menuSteps['found'] = tile != null;
    if (tile != null) {
      final position = Scrollable.maybeOf(tile)?.position;
      if (position != null) {
        position.jumpTo(position.maxScrollExtent);
        _menuSteps['scrolledTo'] = position.pixels.round();
      }
      await Future.delayed(const Duration(milliseconds: 300));
      if (tile.mounted) await Scrollable.ensureVisible(tile, alignment: 0.5);
      await Future.delayed(const Duration(milliseconds: 700));
    }
    _menuSteps['shot'] = await SelfTest._shot(
      'debug_overlay_menu',
      whole: true,
    );
    _menuSteps['tappedOff'] = await SelfTest._tapText('调试模式');
    _menuSteps['offAfter'] = !DebugOverlay.on;
    _menuSteps['storedOff'] = !Pref.debugMode;
    _menuSteps['tappedOn'] = await SelfTest._tapText('调试模式');
    _menuSteps['onAfter'] = DebugOverlay.on;
    _menuSteps['shotOn'] = await SelfTest._shot(
      'debug_overlay_menu_on',
      whole: true,
    );
    Get.back();
  }

  Future<Map<String, dynamic>> finish() async {
    _timer?.cancel();
    final shot = await SelfTest._shot('debug_overlay_end', whole: true);
    return {
      'pass':
          _inPlace.contains('selftest') &&
          _eventLines > 0 &&
          _maxLines <= DebugOverlay.model.maxLines &&
          _mpvNonErrors == 0 &&
          _menuSteps['offAfter'] == true &&
          _menuSteps['onAfter'] == true,
      'menu': _menuSteps,
      'updatedInPlace': _inPlace.toList(),
      'mostEventLines': _eventLines,
      'mostLines': _maxLines,
      'mpvNonErrorLines': _mpvNonErrors,
      'shots': [..._shots, shot],
      'samples': _samples,
    };
  }
}

/// The loading gate of a page as a probe sees it: when it went up, when it
/// offered 先播放视频, and when it came down, in ms from [start] — with a
/// screenshot of the app when the skip appears (see SelfTest._shot).
class _GateWatch {
  _GateWatch(
    RxBool pending,
    RxBool skippable,
    this.start, {
    required String shot,
    this.pageOpenedAt,
    this.pageSkippableAt,
  }) {
    if (pending.value) openedMs = _ms();
    if (skippable.value) skippableMs = _ms();
    _workers = [
      ever<bool>(pending, (up) {
        if (up) {
          openedMs ??= _ms();
        } else if (openedMs != null) {
          closedMs ??= _ms();
        }
      }),
      ever<bool>(skippable, (can) {
        if (!can || skippableMs != null) return;
        skippableMs = _ms();
        SelfTest._shot(shot).then((path) => shotPath = path);
      }),
    ];
  }

  final DateTime start;

  /// The page's own record of when its gate went up and offered the skip:
  /// exact, where the watch may attach after the gate is already up.
  final DateTime? Function()? pageOpenedAt;
  final DateTime? Function()? pageSkippableAt;
  late final List<Worker> _workers;
  int? openedMs;
  int? skippableMs;
  int? closedMs;
  String? shotPath;

  int _ms() => DateTime.now().difference(start).inMilliseconds;

  void dispose() {
    for (final w in _workers) {
      w.dispose();
    }
  }

  Map<String, Object?> toJson() => {
    'openedMs': openedMs,
    'skippableMs': skippableMs,
    'closedMs': closedMs,
    // the wait before 先播放视频 was offered: 5 s by design
    'skipAfterMs': skippableMs == null || openedMs == null
        ? null
        : skippableMs! - openedMs!,
    'pageSkipAfterMs': switch ((
      pageOpenedAt?.call(),
      pageSkippableAt?.call(),
    )) {
      (final DateTime a, final DateTime b) => b.difference(a).inMilliseconds,
      _ => null,
    },
    'shot': shotPath,
  };
}

/// A `--wp-steps` check stopped: not measured, for [reason]. Only the
/// harness stops a run (the window refused, the page never opened, the
/// material cannot give the state, a precondition the design makes part of
/// measured); what a regression can change is recorded as a value and the
/// run goes on (S0b part 3a review).
final class _WpStop implements Exception {
  _WpStop(this.reason);

  final String reason;

  @override
  String toString() => reason;
}

/// One `--wp-steps` check as it runs (SelfTest._wpSteps): the page it drives
/// and what it has read.
final class _WpRun {
  _WpRun(this.spec, this.steps);

  final String spec;
  final List<String> steps;
  String? tag;
  String? kind;
  String? error;
  final moments = <String, Object?>{};
  final events = <String, Object?>{};
  final shots = <String, Object?>{};
  final _log = <String>[];
  final _clock = Stopwatch()..start();
  final _cleanUps = <void Function()>[];

  /// Steps that found nothing to act on (a button not built, a list not
  /// there): recorded, the run goes on (events.skipped).
  final _skipped = <Object?>[];

  /// The identities each page's first reading saw: what `kept` compares
  /// with (by tag: a run can drive two pages, R9 / R10).
  final _bases = <String, Map<String, Object?>>{};

  /// Every list key a reading of a page has seen, with its last record: a
  /// list gone later is still written, with every key `absent`, never
  /// dropped (by tag).
  final _seenListsOf = <String, Map<String, Map<String, Object?>>>{};

  /// Every list key `kept` has seen (by tag).
  final _keptKeysOf = <String, Set<String>>{};

  /// The pages the run drives, by name (`main`, the one opened first;
  /// `top`, `top2`… pushed over it), and the names pushed, oldest first
  /// (`blank` for a page that is no watch page).
  final _pages =
      <String, ({String tag, String kind, PlPlayerController player})>{};
  final _pushed = <String>[];

  /// [tag]'s page as [name], with its player taken now: a back or Esc can
  /// take the page away, and GetX deletes its controller with the route
  /// (RouterReportManager on the route's dispose); what is read after that
  /// goes through this reference, never a lookup of the controller.
  void addPage(String name, String tag) {
    final kind = WpRead.find(tag).page!.kind;
    _pages[name] = (
      tag: tag,
      kind: kind,
      player: kind == 'yt'
          ? Get.find<YtVideoController>(tag: tag).plPlayerController
          : Get.find<VideoDetailController>(tag: tag).plPlayerController,
    );
    // the hooks a page sets on itself that cannot be named from here
    // (private methods): what the player has as the page is added, which
    // its onInit has just set, kept to compare with later (R9 钩子)
    final player = _pages[name]!.player;
    _ownHooks[name] = (
      reopen: player.onReopen,
      sourceExpired: player.onSourceExpired,
    );
  }

  final _ownHooks = <String, ({Object? reopen, Object? sourceExpired})>{};

  /// The query-delay hook's answer by BV id (`*` for every one), seconds
  /// (S0a's `debugQueryDelay`; R9, R10: only the page on top held).
  final _delays = <String, int>{};

  void delay(String bvid, int? seconds) {
    if (seconds == null) {
      _delays.remove(bvid);
    } else {
      _delays[bvid] = seconds;
    }
    VideoDetailController.debugQueryDelay = _delays.isEmpty
        ? null
        : (bvid, _) => switch (_delays[bvid] ?? _delays['*']) {
            final s? => Duration(seconds: s),
            null => null,
          };
  }

  void note(String what) => _log.add('${_clock.elapsedMilliseconds} $what');

  Never stop(String reason) => throw _WpStop(reason);

  /// [step] had nothing to act on: recorded, not a stop.
  void skip(String step, String why) {
    _skipped.add({'step': step, 'why': why});
    note('skipped $step: $why');
  }

  /// The current page's controller. A step that needs it on a page that has
  /// gone stops the run (only `state`, `back` and `key` record the page
  /// gone as a value; the tables put nothing else after a back that a
  /// mutant can turn into a pop).
  VideoDetailController get bili {
    if (kind != 'bili') stop('a bilibili page step on a $kind page');
    if (!Get.isRegistered<VideoDetailController>(tag: tag)) {
      stop('the page $tag is gone (its controller was deleted)');
    }
    return Get.find<VideoDetailController>(tag: tag);
  }

  YtVideoController get yt {
    if (!Get.isRegistered<YtVideoController>(tag: tag)) {
      stop('the page $tag is gone (its controller was deleted)');
    }
    return Get.find<YtVideoController>(tag: tag);
  }

  /// The current page's player, as taken when the page was added: it is
  /// the one shared player, there after the page has gone.
  PlPlayerController get player {
    final p = _pages.values.firstWhereOrNull((p) => p.tag == tag)?.player;
    if (p != null) return p;
    return kind == 'yt' ? yt.plPlayerController : bili.plPlayerController;
  }

  /// Whether the current page's controller is still registered (the page
  /// not disposed).
  bool get _pageThere => kind == 'yt'
      ? Get.isRegistered<YtVideoController>(tag: tag)
      : Get.isRegistered<VideoDetailController>(tag: tag);

  // ------------------------------------------------------------ result

  Map<String, dynamic> result({String? error, String? stack}) {
    final why = error ?? this.error;
    final measured =
        why == null &&
        moments.isNotEmpty &&
        moments.values.every((m) => m is Map && m['measured'] == true);
    events['skipped'] = _skipped;
    return {
      'pass': measured,
      'measured': measured,
      'error': ?(why ?? (measured ? null : 'a reading did not validate')),
      'stack': ?stack,
      'open': spec,
      'tag': _pages['main']?.tag ?? tag ?? WpRead.unread('noPage'),
      'kind': _pages['main']?.kind ?? kind ?? WpRead.unread('noPage'),
      if (_pages.length > 1)
        'pages': {
          for (final MapEntry(:key, :value) in _pages.entries)
            key: {'tag': value.tag, 'kind': value.kind},
        },
      'steps': steps,
      'moments': moments,
      'events': events,
      if (shots.isNotEmpty) 'shots': shots,
      if (_frames.isNotEmpty)
        'frames': {'columns': _frameColumns, 'rows': _frames},
      'log': _log,
    };
  }

  void dispose() {
    _framesOn = false;
    for (final c in _cleanUps.reversed) {
      try {
        c();
      } catch (_) {}
    }
    _cleanUps.clear();
  }

  // ------------------------------------------------------------ reading

  Map<String, Object?> _identities() => {
    'player': WpRead.playerState(tag!),
    'tabArea': WpRead.tabAreaState(tag!),
    'lists': WpRead.listStates(tag!),
  };

  /// Whether each identity is the object the first reading saw: true /
  /// false, `new` (not there then), `none` (not there now). The lists by
  /// the same keys as the reading's `lists`; one seen before and not there
  /// now is `none`, never a dropped key.
  Map<String, Object?> _kept() {
    final now = _identities();
    final base = _bases.putIfAbsent(tag!, () => now);
    final keptKeys = _keptKeysOf.putIfAbsent(tag!, () => <String>{});
    Object one(Object? then, Object? now) => now == null
        ? 'none'
        : then == null
        ? 'new'
        : identical(then, now);
    final thenLists = base['lists']! as Map<String, ScrollableState>;
    final nowLists = now['lists']! as Map<String, ScrollableState>;
    keptKeys
      ..addAll(thenLists.keys)
      ..addAll(nowLists.keys);
    return {
      'player': one(base['player'], now['player']),
      'tabArea': one(base['tabArea'], now['tabArea']),
      'lists': {
        for (final key in keptKeys) key: one(thenLists[key], nowLists[key]),
      },
      'gone': [
        for (final key in thenLists.keys)
          if (!nowLists.containsKey(key)) key,
      ],
    };
  }

  /// The reading's lists, every one any reading of this run has seen: one
  /// there now has `absent: false`, one gone has every key `absent`.
  Object _lists(Object? lists) {
    if (lists is! Map<String, Object?>) {
      return lists ?? WpRead.unread('noLists');
    }
    final out = <String, Object?>{};
    final seen = _seenListsOf.putIfAbsent(tag!, () => {});
    for (final MapEntry(:key, :value) in lists.entries) {
      if (value is Map<String, Object?>) {
        seen[key] = value;
        out[key] = {...value, 'absent': false};
      } else {
        out[key] = value;
      }
    }
    for (final MapEntry(:key, :value) in seen.entries) {
      out.putIfAbsent(
        key,
        () => {for (final k in value.keys) k: 'absent', 'absent': true},
      );
    }
    return out;
  }

  /// A reading now: WpRead's of the page, its lists kept by key across the
  /// run, `kept`, and the bilibili page's tab controller (its index and
  /// length, read through WpRead.tabsOf, the one place S1 moves it behind a
  /// getter).
  Map<String, Object?> readNow() {
    final r = Map<String, Object?>.of(WpRead.read(tag!));
    if (r['measured'] == true && WpRead.walks) {
      r['lists'] = _lists(r['lists']);
      r['kept'] = _kept();
    }
    if (kind == 'bili' && Get.isRegistered<VideoDetailController>(tag: tag)) {
      final tabs = WpRead.tabsOf(Get.find<VideoDetailController>(tag: tag));
      r['tabCtr'] = {'index': tabs.index, 'length': tabs.length};
    } else {
      r['tabCtr'] = 'none';
    }
    return r;
  }

  /// [label]'s reading, settled first (§6.2: 1 s without a metrics change,
  /// then read after a frame).
  Future<void> read(String label) async {
    final r = await WpRead.settled(readNow);
    if (r == null) stop('read $label: the window never settled');
    moments[label] = r;
    if (r['measured'] != true) {
      stop('read $label: the page does not validate (${r['page']})');
    }
  }

  // ------------------------------------------------------------ waiting

  Future<void> ready(String mode, int seconds) async {
    if (mode != 'play' && mode != 'page') {
      stop('--wp-ready takes play or page, not "$mode"');
    }
    // play waits for playback: with autoplay off there is none to wait for
    if (mode == 'play' && kind == 'bili' && !bili.autoPlay) {
      stop(
        '--wp-ready play needs autoplay on; with it off use --wp-ready page',
      );
    }
    final clock = Stopwatch()..start();
    bool done() {
      if (mode == 'page') return true;
      if (kind == 'yt') return yt.stage.value != YtPageStage.loading;
      final c = bili;
      if (!c.isFileSource && c.isQuerying) return false;
      return c.videoState.value;
    }

    while (!done() && clock.elapsed < Duration(seconds: seconds)) {
      await Future.delayed(const Duration(milliseconds: 200));
    }
    events['ready'] = done();
    note('ready ${done()} after ${clock.elapsedMilliseconds} ms');
    if (!done()) stop('the page was not ready within $seconds s ($mode)');
    if (await WpRead.settled(() => true) == null) {
      stop('the window never settled after opening');
    }
  }

  ScrollableState? _list(String role) =>
      WpRead.listStates(tag!)[WpRead.listKey(role)];

  bool _cond(String c) => switch (c) {
    'playing' => player.playerStatus.isPlaying,
    'paused' => player.playerStatus.value == PlayerStatus.paused,
    'url' => !bili.isQuerying && bili.videoUrl != null,
    'querying' => bili.isQuerying,
    'vertical' => bili.isVertical.value,
    'notvertical' => !bili.isVertical.value,
    'fullscreen' => player.isFullScreen.value,
    'windowed' => !player.isFullScreen.value,
    // Android: picture in picture, the window's orientation
    'pip' => Platform.isAndroid && AndroidHelper.isPipMode,
    'nopip' => Platform.isAndroid && !AndroidHelper.isPipMode,
    'portrait' || 'landscape' => Platform.isAndroid && _orientation() == c,
    // the current page's ownership of the shared player, and the player's
    // own status (R10 「失败的是下面那一页」, R9)
    'owns' => bili.ownsPlayer,
    'notowns' => !bili.ownsPlayer,
    'dserror' => player.dataStatus.value == DataStatus.error,
    'standin' => !bili.videoState.value,
    // the stand-in gone: the page's view up on a player that has its video
    // controller (a reopen's first frame), R9 back
    'playerup' => bili.videoState.value && player.videoController != null,
    // the subtitle gate up (R9c)
    'gate' => kind == 'yt' ? yt.asrPending.value : bili.asrPending.value,
    // the YouTube page has its streams (with --yt-source invidious: from an
    // Invidious instance; none answering is the material missing)
    'ytready' => yt.stage.value == YtPageStage.ready,
    'ytfailed' => yt.stage.value == YtPageStage.failed,
    // the collection in (the intro's controller, the page's own), the view
    // points in (R7)
    'season' =>
      Get.isRegistered<UgcIntroController>(tag: tag) &&
          Get.find<UgcIntroController>(
                tag: tag,
              ).videoDetail.value.ugcSeason !=
              null,
    'viewpoints' => bili.viewPointList.isNotEmpty,
    'medialist' => bili.mediaList.isNotEmpty,
    // R5f's premises (§6.6): a play URL, or a file (the offline page has
    // no URL: handlePlay and the bar skip that check for it, B:812-826)
    'r5f' =>
      !bili.isQuerying &&
          (bili.isFileSource || bili.videoUrl != null) &&
          bili.ownsPlayer &&
          bili.playedTime == null,
    final t when t.startsWith('tabs=') =>
      WpRead.tabsOf(bili).length == int.tryParse(t.substring(5)),
    final g when g.startsWith('grew:') => _grew(g),
    // pixels:ROLE>N, max:ROLE>N: the list's offset / extent now
    final m when m.startsWith('pixels:') || m.startsWith('max:') => _extent(m),
    _ => stop('no condition "$c"'),
  };

  bool _extent(String c) {
    final colon = c.indexOf(':');
    final gt = c.indexOf('>');
    if (gt < 0) stop('$c: ROLE>N');
    final list = _list(c.substring(colon + 1, gt));
    final n = double.parse(c.substring(gt + 1));
    if (list == null || !list.position.hasContentDimensions) return false;
    final p = list.position;
    return (c.startsWith('pixels:') ? p.pixels : p.maxScrollExtent) > n;
  }

  /// `grew:A:B`: the tab watch saw A tabs and, later, B.
  bool _grew(String g) {
    final p = g.split(':');
    final seq = (events['tabSeq'] as List?) ?? const [];
    final lengths = [for (final s in seq) (s as Map)['length']];
    final a = lengths.indexOf(int.tryParse(p.elementAtOrNull(1) ?? ''));
    return a >= 0 &&
        lengths.skip(a + 1).contains(int.tryParse(p.elementAtOrNull(2) ?? ''));
  }

  // ------------------------------------------------------------ steps

  Future<void> step(String step) async {
    final colon = step.indexOf(':');
    var verb = colon < 0 ? step : step.substring(0, colon);
    var arg = colon < 0 ? '' : step.substring(colon + 1);
    // fs:<how>@<orientation>, fsexit@<orientation> (Android)
    String? orient;
    if (verb.startsWith('fsexit@')) {
      orient = verb.substring('fsexit@'.length);
      verb = 'fsexit';
    } else if (verb == 'fs' && arg.contains('@')) {
      orient = arg.substring(arg.indexOf('@') + 1);
      arg = arg.substring(0, arg.indexOf('@'));
    }
    if (verb == 'fs' || verb == 'fsexit') _orientArg(step, orient);
    switch (verb) {
      case 'read':
        await read(arg);
      case 'shot':
        shots[arg] =
            await SelfTest._shot('wp_$arg') ?? WpRead.unread('noShots');
      case 'settle':
        if (await WpRead.settled(() => true) == null) {
          stop('settle: the window never settled');
        }
      case 'wait':
        await Future.delayed(Duration(milliseconds: int.parse(arg)));
      case 'size':
        if (player.isFullScreen.value) await read('before:$step');
        final asked = await WpWindow.apply(
          (name) => name == '--window-size' ? arg : null,
        );
        if (asked?['error'] case final e?) stop('size $arg: $e');
      case 'maximize' || 'restore':
        if (player.isFullScreen.value) await read('before:$step');
        // maximize answers whether the window is maximized after it,
        // restore whether it is STILL maximized (flutter_window.cpp)
        final ok = verb == 'maximize'
            ? await SelfTestWindow.maximize()
            : !await SelfTestWindow.restore();
        if (!ok) stop('$verb: the window did not');
        if (await WpRead.settled(() => true) == null) {
          stop('$verb: the window never settled');
        }
      case 'fs':
        if (arg != 'inapp' && arg != 'native') {
          stop('fs takes inapp or native, not "$arg"');
        }
        await read('enterBefore');
        _startFrames();
        _askedAt = _clock.elapsedMilliseconds;
        unawaited(
          player.triggerFullScreen(
            status: true,
            inAppFullScreen: arg == 'inapp',
          ),
        );
        await _fsDone(true, 'enterDone', orient);
      case 'fsexit':
        await read('exitBefore');
        _askedAt = _clock.elapsedMilliseconds;
        unawaited(player.triggerFullScreen(status: false));
        await _fsDone(false, 'exitDone', orient);
        // the exit left fullscreen, flag and all (§6.4 R3)
        events['exitCleared'] =
            !player.isFullScreen.value && !player.fsProcessing;
        // on a phone the rotation can land after the flag (PC
        // resetScreenRotation; R3 F0 「手机上」 records 2 s at least)
        await Future.delayed(Duration(seconds: Platform.isAndroid ? 3 : 1));
        _framesOn = false;
      case 'tab' || 'taptab':
        final bars = WpRead.tabBars(tag!);
        if (bars.isEmpty) {
          skip(step, 'no tab bar');
          events[step] = WpRead.unread('noTabBar');
          return;
        }
        final bar = bars.first;
        final i = arg.startsWith('#')
            ? int.parse(arg.substring(1))
            : bar.roles.indexOf(arg);
        if (i < 0 || i >= bar.tabs.length) {
          skip(step, 'no such tab in ${bar.roles}');
          events[step] = WpRead.unread('noSuchTab');
          return;
        }
        if (verb == 'tab') {
          final ctr = bar.bar.controller;
          if (ctr == null) stop('$step: the tab bar has no controller');
          ctr.animateTo(i);
          await Future.delayed(const Duration(milliseconds: 600));
        } else if (!await SelfTest._wpTapElement(bar.tabs[i])) {
          skip(step, 'the tab has no box');
          events[step] = WpRead.unread('noBox');
          return;
        }
        if (await WpRead.settled(() => true) == null) {
          stop('$step: the window never settled');
        }
      case 'scroll' || 'wheel' || 'seed':
        final eq = arg.indexOf('=');
        if (eq < 0) stop('$verb takes ROLE=..., not "$arg"');
        final role = arg.substring(0, eq);
        final value = arg.substring(eq + 1);
        final list = _list(role);
        if (list == null) {
          final have = WpRead.listStates(tag!).keys;
          // seeding is the harness's: a list that cannot be seeded is not
          // the state the check is about
          if (verb == 'seed') stop('$step: no list "$role" ($have)');
          skip(step, 'no list "$role" ($have)');
          events[step] = WpRead.unread('noList');
          return;
        }
        if (verb == 'wheel') {
          final parts = value.split('*');
          if (parts.length != 2) stop('wheel takes ROLE=DY*N, not "$arg"');
          final box = list.context.findRenderObject();
          if (box is! RenderBox || !box.hasSize) stop('$step: no box');
          await SelfTest._scroll(
            box.localToGlobal(box.size.center(Offset.zero)),
            double.parse(parts[0]),
            times: int.parse(parts[1]),
          );
        } else {
          final p = list.position;
          final to = value == 'max'
              ? p.maxScrollExtent
              : math.min(double.parse(value), p.maxScrollExtent);
          p.jumpTo(to);
          await Future.delayed(const Duration(milliseconds: 300));
        }
        final pixels = list.position.pixels;
        note('$role at $pixels');
        if (verb == 'seed') {
          // a verified nonzero offset: what a return to the top, or a kept
          // position, is then measured against
          if (pixels <= 0) {
            stop(
              '$step: the list could not be moved off 0 '
              '(max ${list.position.maxScrollExtent})',
            );
          }
          events[step] = WpRead.half(pixels);
        }
      case 'waitlist':
        // the data / layout milestone a reading of this list depends on:
        // the list there, with content, its extent unchanged for 1 s
        final at = arg.indexOf('@');
        final role = at < 0 ? arg : arg.substring(0, at);
        final ms = at < 0 ? 20000 : int.parse(arg.substring(at + 1));
        final clock = Stopwatch()..start();
        double? last;
        final still = Stopwatch();
        var met = false;
        while (clock.elapsedMilliseconds < ms) {
          final list = _list(role);
          final p = list?.position;
          final max = p != null && p.hasContentDimensions
              ? p.maxScrollExtent
              : null;
          if (max == null || max <= 0 || max != last) {
            last = max;
            still
              ..reset()
              ..start();
          } else if (still.elapsedMilliseconds >= 1000) {
            met = true;
            break;
          }
          await Future.delayed(const Duration(milliseconds: 100));
        }
        events[step] = met;
        if (!met) skip(step, 'the list did not settle within $ms ms');
      case 'play':
        await player.play();
        await Future.delayed(const Duration(milliseconds: 300));
      case 'pause':
        await player.pause();
        await Future.delayed(const Duration(milliseconds: 300));
      case 'seek':
        await player.seekTo(
          Duration(milliseconds: int.parse(arg)),
          isSeek: false,
        );
        await Future.delayed(const Duration(milliseconds: 300));
      case 'waitfor':
        // recorded, never a stop: what a regression delays shows in the
        // readings after it; a precondition is a `require`
        final at = arg.indexOf('@');
        final c = at < 0 ? arg : arg.substring(0, at);
        final ms = at < 0 ? 20000 : int.parse(arg.substring(at + 1));
        final clock = Stopwatch()..start();
        var met = _cond(c);
        while (!met && clock.elapsedMilliseconds <= ms) {
          await Future.delayed(const Duration(milliseconds: 50));
          met = _cond(c);
        }
        events[step] = met;
        if (!met) skip(step, 'not within $ms ms');
      case 'require':
        // the design's preconditions (part of measured: §6.4 R1 isVertical,
        // R4 2 -> 3 tabs, §6.6 R5f, M5): none of them a §6.6 mutant changes
        final held = _cond(arg);
        events[step] = held;
        if (!held) stop('$step: it does not hold');
      case 'tapbar' || 'tapsettings':
        final bar = WpRead.collapsedBar(tag!);
        final target = verb == 'tapbar' ? bar.label : bar.settings;
        if (target == null) {
          // what the bar shows is the reading's (extras.bar): a button a
          // regression took away is recorded, the run goes on
          skip(step, 'not built');
          events[verb == 'tapbar' ? 'tapbar' : 'settings'] = WpRead.unread(
            'not built',
          );
          return;
        }
        final routes = Ctl.routes.stack.length;
        if (!await SelfTest._wpTapElement(target)) stop('$step: no box');
        if (verb == 'tapbar') {
          events['tapbar'] = 'tapped';
        } else {
          await Future.delayed(const Duration(seconds: 1));
          final opened = Ctl.routes.stack.length > routes;
          events['settings'] = {'opened': opened};
          if (opened) {
            Get.back();
            await Future.delayed(const Duration(milliseconds: 800));
          }
        }
      case 'snap':
        // the controller's scalars this moment, no settling, no walk
        // (an event-defined reading: right after a tap, R5e)
        final page = WpRead.find(tag!).page;
        events['snap:$arg'] = page == null
            ? WpRead.unread('pageRoute')
            : WpRead.controllerScalars(page);
      case 'nullplayed':
        bili.playedTime = null;
      case 'nullurl':
        if (bili.isQuerying) stop('$step: the page is asking its URL');
        bili.videoUrl = null;
      case 'expandplay':
        await _expandPlay(arg.isEmpty ? 3 : int.parse(arg));
      case 'tabwatch':
        _watchTabs();
      case 'opens':
        if (arg == 'mark') {
          _opensMark = player.openCount;
          // the count itself too: a fresh profile's player has opened only
          // what this run opened (the YouTube page with autoplay off opens
          // before its first step)
          events['opensAtMark'] = player.openCount;
        } else {
          final mark = _opensMark ?? stop('opens:delta before opens:mark');
          events['opensDelta'] = player.openCount - mark;
        }
      case 'nextep':
        final ctr = bili;
        final from = ctr.cid.value;
        final next = Get.find<PgcIntroController>(tag: tag).nextPlay();
        events['nextep'] = {'from': from, 'moved': next};
        if (!next) stop('$step: there is no next episode');
        final clock = Stopwatch()..start();
        while (ctr.cid.value == from) {
          if (clock.elapsed > const Duration(seconds: 20)) {
            stop('$step: the cid did not change');
          }
          await Future.delayed(const Duration(milliseconds: 50));
        }
      // ---------------------------------------------- second half (3b)
      case 'push':
        await _push(arg);
      case 'pop':
        await _pop();
      case 'on':
        final p =
            _pages[arg] ?? stop('on:$arg: no page named so (${_pages.keys})');
        tag = p.tag;
        kind = p.kind;
      case 'delay':
        // delay:BV=S holds that video's play URL S s; delay:BV=off
        final eq = arg.indexOf('=');
        if (eq < 0) stop('delay takes BV=S or BV=off, not "$arg"');
        final value = arg.substring(eq + 1);
        final seconds = value == 'off' ? null : int.tryParse(value);
        if (value != 'off' && seconds == null) stop('delay: "$value"');
        delay(arg.substring(0, eq), seconds);
      case 'releasegate':
        bili.debugReleaseGate();
        await Future.delayed(const Duration(milliseconds: 300));
      case 'skipgate':
        // 先播放视频 on the gate, as the viewer chooses it (R9c: the page on
        // top takes the player without waiting for its subtitles)
        if (kind == 'yt') {
          yt.skipSubtitleGate();
        } else {
          bili.skipSubtitleGate();
        }
        await Future.delayed(const Duration(milliseconds: 300));
      case 'callbacks':
        // the play callback's lines since the last push (R9: whether the
        // page under was called while the one pushed opened, wp2#4)
        events['callbacks:$arg'] = _callbackLines(
          _lastPushAt ?? stop('callbacks:$arg before any push'),
        );
      case 'probes':
        // the Invidious source's range probes (`probe <host> -> <status>`,
        // invidious_source.dart), the host left out (§6.4 YouTube 不同)
        final lines = _logSince(_runStart, '[invidious] probe ');
        events['probes:$arg'] = {
          'count': lines.length,
          'statuses': [
            for (final l in lines)
              int.tryParse(l.split('-> ').last.trim()) ?? l,
          ],
        };
      case 'playcb':
        await _playCallback(arg);
      case 'hooks':
        events['hooks:$arg'] = _hooks();
      case 'state':
        events['state:$arg'] = _state();
      case 'lock' || 'unlock':
        player.onLockControl(verb == 'lock');
        await Future.delayed(const Duration(milliseconds: 300));
      case 'key':
        await _key(arg);
      case 'back':
        // a back as the system sends it: the navigator's maybePop, so the
        // popScope's canPop decides (T2, R8)
        events['back:$arg'] = await _navigate(
          'back:$arg',
          () async => Get.key.currentState?.maybePop(),
        );
      case 'tapcover':
        final cover = WpRead.firstUnder(
          WpRead.slotLayersOf(tag!)['cover'],
          (w) => w is GestureDetector,
        );
        if (cover == null || !await SelfTest._wpTapElement(cover)) {
          skip(step, 'no cover layer');
          events['tapcover'] = WpRead.unread('not built');
          return;
        }
        events['tapcover'] = 'tapped';
      case 'hit':
        events['hit:$arg'] = _hitTest(arg);
      case 'popup':
        await _popup(arg);
      case 'closesheet':
        await _closeSheet();
      case 'pip' || 'pipexit':
        // desktop picture in picture: covers a screen, batch only
        if (verb == 'pip') {
          await player.enterDesktopPip();
        } else {
          await player.exitDesktopPip();
        }
        if (await WpRead.settled(() => true) == null) {
          stop('$verb: the window never settled');
        }
        events[verb] = {'pip': player.isDesktopPip};
      // ---- Android only (a desktop table never names them)
      case 'host':
        await _host(arg);
      case 'sys':
        _androidOnly(step);
        events['sys:$arg'] =
            await WpRead.settled(WpRead.androidSystem) ??
            WpRead.unread('notSettled');
      case 'syspip':
        _androidOnly(step);
        player.enterPip();
        await _waitPip(true, step);
      case 'brightness':
        _androidOnly(step);
        events['brightness:$arg'] = await _brightness();
      case 'setbrightness':
        _androidOnly(step);
        final v = double.tryParse(arg);
        if (v == null || v < 0 || v > 1) {
          stop('setbrightness takes 0 to 1, not "$arg"');
        }
        // what the player view's brightness swipe does (PLVideoPlayer
        // setBrightness; setSystemBrightness off, the plan's default)
        await ScreenBrightnessPlatform.instance.setApplicationScreenBrightness(
          v,
        );
        player.brightness.value = v;
        await Future.delayed(const Duration(milliseconds: 300));
      case 'closeall':
        _androidOnly(step);
        await _closeAll();
      default:
        stop('no step "$step"');
    }
  }

  // ------------------------------------------------------------ android

  /// The report's path (`--out`): the host handshake writes beside it.
  String? hostOut;
  int _hostN = 0;

  /// When the last fullscreen ask was made, on the run's clock.
  int _askedAt = 0;

  void _androidOnly(String step) {
    if (!Platform.isAndroid) stop('$step: Android only');
  }

  /// fs / fsexit's orientation: required on Android (§6.2 v13: part of
  /// 「完成」; the table names it from fullScreenMode and the material),
  /// refused elsewhere.
  void _orientArg(String step, String? orient) {
    if (!Platform.isAndroid) {
      if (orient != null) stop('$step: @orientation is Android only');
      return;
    }
    if (orient == null) {
      stop(
        '$step: on Android name the orientation (@portrait, @landscape, '
        '@any)',
      );
    }
    if (!const {'portrait', 'landscape', 'any'}.contains(orient)) {
      stop('$step: @portrait, @landscape or @any, not "@$orient"');
    }
  }

  String _orientation() =>
      WpRead.androidSystem()['orientation'] as String? ?? 'unknown';

  /// `host:ACTION`: written to `<out>.host`, done by the driver, answered
  /// through `debug.librepili.ack` (a `debug.*` property: only the shell
  /// and root can set it). The token carries the profile, so an answer
  /// left from another run is never taken for this one.
  Future<void> _host(String action) async {
    _androidOnly('host:$action');
    final out = hostOut;
    if (out == null) stop('host:$action: needs --out');
    final n = ++_hostN;
    final token = '$selfTestProfileDir:$n';
    final asked = _clock.elapsedMilliseconds;
    File('$out.host').writeAsStringSync(
      jsonEncode({'n': n, 'token': token, 'action': action, 'atMs': asked}),
    );
    note('host $action ($token)');
    final clock = Stopwatch()..start();
    while (true) {
      final r = await Process.run('getprop', ['debug.librepili.ack']);
      if ('${r.stdout}'.trim() == token) break;
      if (clock.elapsed > const Duration(seconds: 60)) {
        stop('host:$action: no answer from the host in 60 s');
      }
      await Future.delayed(const Duration(milliseconds: 200));
    }
    events['host:$action#$n'] = {
      'askedMs': asked,
      'ackMs': _clock.elapsedMilliseconds,
    };
  }

  /// Until the activity is (not) in picture in picture, at most 10 s, else
  /// the run stops unmeasured (the state the step is for never came); then
  /// the window settled. events[step]: what it came to and when.
  Future<void> _waitPip(bool target, String step) async {
    final clock = Stopwatch()..start();
    while (AndroidHelper.isPipMode != target &&
        clock.elapsed < const Duration(seconds: 10)) {
      await Future.delayed(const Duration(milliseconds: 50));
    }
    events[step] = {
      'pip': AndroidHelper.isPipMode,
      'ms': clock.elapsedMilliseconds,
    };
    if (AndroidHelper.isPipMode != target) {
      stop(
        '$step: picture in picture ${target ? 'never came' : 'never left'} '
        '(10 s)',
      );
    }
    if (await WpRead.settled(() => true) == null) {
      stop('$step: the window never settled');
    }
  }

  /// R9: the app's own brightness (the window's), not the system's: a
  /// value only when the app changed it, `system` otherwise (the system's
  /// follows the room).
  Future<Map<String, Object?>> _brightness() async {
    final b = ScreenBrightnessPlatform.instance;
    double r3(double v) => (v * 1000).roundToDouble() / 1000;
    final changed = await b.hasApplicationScreenBrightnessChanged;
    return {
      'changed': changed,
      'application': changed ? r3(await b.application) : 'system',
      'player': r3(player.brightness.value),
    };
  }

  /// `closeall`: the top bar's 返回主页 (B:761-762, the fullscreen header's
  /// too: onCloseAll), then the page's route gone (10 s) and its
  /// controller (5 s), the window settled; events.closeall.
  Future<void> _closeAll() async {
    final route = WpRead.find(tag!).page?.route;
    final since = DateTime.now();
    player.onCloseAll();
    final clock = Stopwatch()..start();
    var gone = false;
    while (!gone && clock.elapsed < const Duration(seconds: 10)) {
      await Future.delayed(const Duration(milliseconds: 50));
      gone = route == null || !Ctl.routes.stack.contains(route);
    }
    final out = Stopwatch()..start();
    while (_pageThere && out.elapsed < const Duration(seconds: 5)) {
      await Future.delayed(const Duration(milliseconds: 50));
    }
    if (await WpRead.settled(() => true) == null) {
      stop('closeall: the window never settled');
    }
    events['closeall'] = {
      'gone': gone,
      'pops': _logSince(since, '[selftest] pop: '),
      ..._state(),
    };
  }

  /// F0 on a phone (R3 「手机上」): from the ask to now, when the flag came
  /// and the orientation, and every size the frames saw, in order
  /// ([ms, width, height] at each change).
  Map<String, Object?> _rotation(int flagMs, int? orientMs) {
    final sizes = <List<Object?>>[];
    for (final row in _frames) {
      if ((row[0] as int) < _askedAt) continue;
      if (sizes.isEmpty || sizes.last[1] != row[2] || sizes.last[2] != row[3]) {
        sizes.add([row[0], row[2], row[3]]);
      }
    }
    return {
      'askMs': _askedAt,
      'flagMs': flagMs,
      'orientMs': orientMs,
      'sizes': sizes,
    };
  }

  // ------------------------------------------------------------ pages

  /// `push:SPEC` (a spec as `--wp-open` takes, or `blank`: a plain page that
  /// is no watch page, so the one under it is covered and nothing takes
  /// its player): pushed over the current page; a watch page becomes the
  /// current page, named `top` (`top2`…). Waits for it to validate.
  Future<void> _push(String spec) async {
    _lastPushAt = DateTime.now();
    if (spec == 'blank') {
      unawaited(
        Get.to<void>(
          () => const _WpBlankPage(),
          routeName: '/selftestBlank',
        ),
      );
      await Future.delayed(const Duration(milliseconds: 800));
      if (await WpRead.settled(() => true) == null) {
        stop('push:blank: the window never settled');
      }
      _pushed.add('blank');
      events['push:blank'] = Get.currentRoute;
      return;
    }
    var name = 'top';
    for (var n = 2; _pages.containsKey(name); n++) {
      name = 'top$n';
    }
    final t = await SelfTest._wpOpenPage(
      spec,
      this,
      fixedTag: 'selftest_wp_$name',
    );
    if (t == null) stop('push:$spec: ${error ?? 'no page'}');
    addPage(name, t);
    _pushed.add(name);
    tag = t;
    kind = _pages[name]!.kind;
    note('pushed $t as $name');
  }

  DateTime? _lastPushAt;
  final _runStart = DateTime.now();

  /// The play callback's log lines since [since]: called / not set, and
  /// which page answered.
  Map<String, Object?> _callbackLines(DateTime since) {
    final called = _logSince(since, '[selftest] play callback ');
    return {
      'called': called.where((l) => l == 'called').length,
      'notSet': called.where((l) => l == 'not set').length,
      'answeredBy': [
        for (final line in called)
          if (RegExp(r'^answered: bilibili page (\S+),').firstMatch(line)
              case final m?)
            _nameOf(m[1]!),
      ],
    };
  }

  /// `pop`: the route pushed last popped as a back button does (Get.back);
  /// the page under it is the current page again.
  Future<void> _pop() async {
    if (_pushed.isEmpty) stop('pop: nothing was pushed');
    final name = _pushed.removeLast();
    Get.back<void>();
    await Future.delayed(const Duration(milliseconds: 1000));
    if (await WpRead.settled(() => true) == null) {
      stop('pop: the window never settled');
    }
    final under = _pushed.lastWhereOrNull((n) => n != 'blank') ?? 'main';
    tag = _pages[under]!.tag;
    kind = _pages[under]!.kind;
    note('popped $name, on $under');
  }

  /// The name of the page with [tag], `other` for a page the run did not
  /// open.
  String _nameOf(String tag) =>
      _pages.entries.firstWhereOrNull((e) => e.value.tag == tag)?.key ??
      'other';

  /// The event log's lines with [marker] added since [since], less a
  /// millisecond: a line written in the same clock tick as [since] (a key
  /// handled synchronously) has the same time, and isAfter is false.
  static List<String> _logSince(DateTime since, String marker) => [
    for (final (_, line) in EventLog.entries(
      since: since.subtract(const Duration(milliseconds: 1)),
    ))
      if (line.contains(marker))
        line.substring(line.indexOf(marker) + marker.length),
  ];

  /// `playcb:L`: the app's one play callback called as the lock screen,
  /// a headset or an audio-focus return does (PlPlayerController
  /// .playIfExists): whether one was set, and which page answered (S0a's
  /// observation point, R9 「是哪一页在响应」).
  Future<void> _playCallback(String label) async {
    final since = DateTime.now();
    await PlPlayerController.playIfExists();
    await Future.delayed(const Duration(milliseconds: 800));
    final called = _logSince(since, '[selftest] play callback ');
    final answered = [
      for (final line in called)
        if (RegExp(r'^answered: bilibili page (\S+),').firstMatch(line)
            case final m?)
          _nameOf(m[1]!),
    ];
    events['playcb:$label'] = {
      'callback': called.contains('called')
          ? 'called'
          : called.contains('not set')
          ? 'notSet'
          : 'none',
      'answeredBy': answered.isEmpty ? 'none' : answered,
      'playing': player.playerStatus.isPlaying,
    };
  }

  /// The player's public hooks and which of the run's bilibili pages set
  /// them (the methods compared by `==`, a tear-off of one controller's
  /// method equal to another of the same: R9 钩子, wp3#17); the private ones
  /// (onReopen, onSourceExpired) cannot be named from here. `none`: unset;
  /// `other`: neither page's (the YouTube page's, say).
  Map<String, Object?> _hooks() {
    final p = player;
    final pages = {
      for (final MapEntry(:key, :value) in _pages.entries)
        if (value.kind == 'bili' &&
            Get.isRegistered<VideoDetailController>(tag: value.tag))
          key: Get.find<VideoDetailController>(tag: value.tag),
    };
    String owner(Object? hook, Object? Function(VideoDetailController) of) {
      if (hook == null) return 'none';
      for (final MapEntry(:key, :value) in pages.entries) {
        if (hook == of(value)) return key;
      }
      return 'other';
    }

    // the private two by the values each page had when it was added
    String saved(Object? hook, Object? Function(String name) of) {
      if (hook == null) return 'none';
      for (final name in _ownHooks.keys) {
        if (of(name) case final own? when hook == own) return name;
      }
      return 'other';
    }

    return {
      'cdnFailover': owner(p.onCdnFailover, (c) => c.switchToNextCdn),
      'streamCut': owner(p.onStreamCut, (c) => c.replaceCutStreams),
      'streamSlow': owner(p.onStreamSlow, (c) => c.replaceSlowStreams),
      'streamRoomy': owner(p.onStreamRoomy, (c) => c.raiseQuality),
      'reopen': saved(p.onReopen, (n) => _ownHooks[n]!.reopen),
      'sourceExpired': saved(
        p.onSourceExpired,
        (n) => _ownHooks[n]!.sourceExpired,
      ),
      'ownsPlayer': {
        for (final MapEntry(:key, :value) in pages.entries)
          key: value.ownsPlayer,
      },
    };
  }

  /// `state:L` with no walk: whether the current page is still there (and
  /// on top), the routes, the player's fullscreen / picture in picture /
  /// lock. A back or Esc that left the page shows here, as a value (the run
  /// goes on; a `read` of a page that is gone stops it).
  Map<String, Object?> _state() {
    final found = WpRead.find(tag!);
    final stack = Ctl.routes.stack;
    final p = player;
    return {
      'alive': found.page != null,
      'controller': _pageThere,
      'top':
          found.page != null && identical(stack.lastOrNull, found.page!.route),
      'routes': [for (final r in stack) r.settings.name ?? '${r.runtimeType}'],
      'isFullScreen': p.isFullScreen.value,
      'fsProcessing': p.fsProcessing,
      'pip': p.isDesktopPip,
      'controlsLock': p.controlsLock.value,
      if (Platform.isAndroid) 'androidPip': AndroidHelper.isPipMode,
    };
  }

  /// `key:K` (space, d, enter, escape, l): pressed as a keyboard does
  /// (SelfTest._press, to the focused node: the page's PlayerFocus has
  /// autofocus); Esc goes to the app's back (main.dart _onBack). Waited out
  /// and recorded as [_navigate] does.
  Future<void> _key(String k) async {
    final (logical, physical) = switch (k) {
      'space' => (LogicalKeyboardKey.space, PhysicalKeyboardKey.space),
      'd' => (LogicalKeyboardKey.keyD, PhysicalKeyboardKey.keyD),
      'enter' => (LogicalKeyboardKey.enter, PhysicalKeyboardKey.enter),
      'escape' => (LogicalKeyboardKey.escape, PhysicalKeyboardKey.escape),
      'l' => (LogicalKeyboardKey.keyL, PhysicalKeyboardKey.keyL),
      _ => stop('key takes space, d, enter, escape or l, not "$k"'),
    };
    events['key:$k'] = await _navigate(
      'key:$k',
      () => SelfTest._press(logical, physical),
    );
  }

  /// A back or a key ([act]) that can leave fullscreen or picture in
  /// picture, or take the page away, waited out by events, not by a sleep:
  /// the page's route out of the stack (and its controller deleted, up to
  /// 5 s), or the player out of its switch (fsProcessing false), then the
  /// window quiet for 1 s and a frame (§6.2 「完成」). In fullscreen or
  /// picture in picture the page is read before (`before:<step>`) and after
  /// (`after:<step>`): the exit-before / exit-done readings of a back that
  /// leaves fullscreen. A page that has gone is recorded so
  /// (`after:<step>` = `{gone: true}`, and `alive: false` in the step's
  /// event), never a stop: what a regression makes of a back is a value.
  Future<Map<String, Object?>> _navigate(
    String step,
    Future<void> Function() act,
  ) async {
    final p = player;
    final route = WpRead.find(tag!).page?.route;
    final around = p.isFullScreen.value || p.isDesktopPip;
    if (around) await read('before:$step');
    final since = DateTime.now();
    final routes = Ctl.routes.stack.length;
    await act();
    final clock = Stopwatch()..start();
    var gone = false;
    while (clock.elapsed < const Duration(seconds: 10)) {
      await Future.delayed(const Duration(milliseconds: 50));
      gone = route == null || !Ctl.routes.stack.contains(route);
      if (gone || !p.fsProcessing) break;
    }
    if (gone) {
      final out = Stopwatch()..start();
      while (_pageThere && out.elapsed < const Duration(seconds: 5)) {
        await Future.delayed(const Duration(milliseconds: 50));
      }
    }
    if (await WpRead.settled(() => true) == null) {
      stop('$step: the window never settled');
    }
    if (around) {
      final found = WpRead.find(tag!);
      if (found.page != null) {
        await read('after:$step');
      } else {
        moments['after:$step'] = {
          'measured': true,
          'gone': true,
          'page': {'tag': tag, 'why': found.why},
        };
      }
    }
    return {
      'pops': _logSince(since, '[selftest] pop: '),
      'routesAdded': Ctl.routes.stack.length - routes,
      ..._state(),
    };
  }

  /// `hit:back`: a hit test where the autoplay-off top bar's 返回 is (its
  /// centre): which slot layer the topmost hit belongs to (§3.2 插槽叠放
  /// 顺序, P1: under the cover layer a tap there would play instead).
  Object _hitTest(String what) {
    if (what != 'back') stop('hit takes back, not "$what"');
    final layers = WpRead.slotLayersOf(tag!);
    final back = WpRead.firstUnder(
      layers['manualPlayer'],
      (w) => w is IconButton && w.tooltip == '返回',
    );
    final box = back?.findRenderObject();
    if (back == null || box is! RenderBox || !box.hasSize || !box.attached) {
      skip('hit:$what', 'no top bar');
      return WpRead.unread('not built');
    }
    final at = box.localToGlobal(box.size.center(Offset.zero));
    final roots = <RenderObject, String>{
      for (final MapEntry(:key, :value) in layers.entries)
        ?value.findRenderObject(): key,
    };
    final result = HitTestResult();
    final view = WidgetsBinding.instance.platformDispatcher.implicitView!;
    WidgetsBinding.instance.hitTestInView(result, at, view.viewId);
    for (final entry in result.path) {
      final target = entry.target;
      if (target is! RenderObject) continue;
      for (RenderObject? r = target; r != null; r = r.parent) {
        if (roots[r] case final role?) {
          var onButton = false;
          for (RenderObject? b = target; b != null; b = b.parent) {
            if (identical(b, box)) onButton = true;
          }
          return {'layer': role, 'onButton': onButton};
        }
      }
    }
    return {'layer': 'none', 'onButton': false};
  }

  /// `popup:KIND`: one of the page's bottom sheets (R7) opened the way its
  /// button opens it: the callback the page hands the widget that has the
  /// button (found in the page's tree, built or offstage), or the
  /// controller's own opener with the page's context. Then 1.2 s and a
  /// settle; the next `read` has where it opened (`sheet`). KIND: episodes
  /// (the player's 选集, with the arguments its button computes:
  /// play-all, collection, multi-part or pgc), viewpoints (the player's 看点),
  /// medialist (播放列表), post (PostPanel), notes (笔记), member (the UP's
  /// popup), pgcdetail (the pgc intro's 详情), ai (AI 总结: the intro's
  /// callback, with a summary the test puts in the intro's controller, as
  /// `nullurl` writes the page's: unlogged the page never fetches one),
  /// settings (更多设置, the header's button, both pages), reply (the first
  /// comment's 评论详情: a saved or online bilibili comment, or the YouTube
  /// page's thread, by its row's own handler).
  Future<void> _popup(String what) async {
    final page = WpRead.find(tag!).page ?? stop('popup: the page is gone');
    Element? widget(bool Function(Widget w) test) =>
        WpRead.firstUnder(page.subtree, test);
    Object opened = 'opened';
    void none(String why) {
      skip('popup:$what', why);
      opened = WpRead.unread(why);
    }

    switch (what) {
      case 'episodes':
        // as the player's own 选集 button computes it (pl_player
        // view.dart, buildBottomControl / BottomControlType.episode):
        // there in a window, in fullscreen and in picture in picture alike
        final ctr = bili;
        final CommonIntroController? intro = ctr.isUgc
            ? (Get.isRegistered<UgcIntroController>(tag: tag)
                  ? Get.find<UgcIntroController>(tag: tag)
                  : null)
            : (Get.isRegistered<PgcIntroController>(tag: tag)
                  ? Get.find<PgcIntroController>(tag: tag)
                  : null);
        final button = widget((w) => w is PLVideoPlayer)?.widget;
        if (intro == null ||
            button is! PLVideoPlayer ||
            button.showEpisodes == null) {
          none('no player or intro');
        } else if (ctr.isFileSource) {
          // the button does nothing offline (its TODO)
          none('file source');
        } else {
          final showEpisodes = button.showEpisodes!;
          final videoDetail = intro.videoDetail.value;
          final isSeason = videoDetail.ugcSeason != null;
          final isPart =
              videoDetail.pages != null && videoDetail.pages!.length > 1;
          final isPgc = !ctr.isUgc;
          if (ctr.isPlayAll && !isPart) {
            showEpisodes();
          } else {
            int? index;
            final currentCid = player.cid!;
            final bvid = player.bvid;
            List<ugc.BaseEpisodeItem> episodes = [];
            if (isSeason) {
              final sections = videoDetail.ugcSeason!.sections!;
              for (var i = 0; i < sections.length; i++) {
                final list = sections[i].episodes!;
                for (final item in list) {
                  if (item.cid == currentCid) {
                    index = i;
                    episodes = list;
                    break;
                  }
                }
              }
            } else if (isPart) {
              episodes = videoDetail.pages!;
            } else if (isPgc) {
              episodes = (intro as PgcIntroController).pgcItem.episodes!;
            }
            if (!isSeason && !isPart && !isPgc) {
              none('no collection, parts or episodes');
            } else {
              showEpisodes(
                index,
                isSeason ? videoDetail.ugcSeason! : null,
                isSeason ? null : episodes,
                bvid,
                IdUtils.bv2av(bvid),
                isSeason && isPart ? ctr.seasonCid ?? currentCid : currentCid,
              );
            }
          }
        }
      case 'ai':
        final intro = Get.isRegistered<UgcIntroController>(tag: tag)
            ? Get.find<UgcIntroController>(tag: tag)
            : null;
        if (widget((w) => w is UgcIntroPanel)?.widget
            case UgcIntroPanel(:final showAiBottomSheet) when intro != null) {
          intro.aiConclusionResult ??= AiConclusionResult(
            summary: 'self-test summary',
            outline: const [],
          );
          showAiBottomSheet();
        } else {
          none('no UgcIntroPanel');
        }
      case 'settings':
        // the header's 更多设置: built while the controls show
        var button = widget(
          (w) => w is IconButton && w.tooltip == '更多设置',
        );
        if (button == null) {
          player.showControls.value = true;
          await Future.delayed(const Duration(milliseconds: 600));
          button = widget((w) => w is IconButton && w.tooltip == '更多设置');
        }
        if ((button?.widget as IconButton?)?.onPressed case final press?) {
          press();
        } else {
          none('no 更多设置');
        }
      case 'viewpoints':
        if (widget((w) => w is PLVideoPlayer)?.widget
            case PLVideoPlayer(
              :final showViewPoints?,
            )
            when bili.viewPointList.isNotEmpty) {
          showViewPoints();
        } else {
          none('no view points');
        }
      case 'medialist':
        if (bili.mediaList.isEmpty) {
          none('mediaList empty');
        } else {
          bili.showMediaListPanel(page.element);
        }
      case 'post':
        bili.onBlock(page.element);
      case 'notes':
        bili.showNoteList(page.element);
      case 'member':
        final mid = Get.isRegistered<UgcIntroController>(tag: tag)
            ? Get.find<UgcIntroController>(tag: tag)
                  .videoDetail
                  .value
                  .owner
                  ?.mid
            : null;
        if (widget((w) => w is UgcIntroPanel)?.widget
            case UgcIntroPanel(
              :final onShowMemberPage,
            )
            when mid != null) {
          onShowMemberPage(mid);
        } else {
          none('no UgcIntroPanel or owner');
        }
      case 'pgcdetail':
        if (widget((w) => w is PgcIntroPage)?.widget
            case PgcIntroPage(
              :final showIntroDetail,
            )
            when Get.isRegistered<PgcIntroController>(tag: tag)) {
          final intro = Get.find<PgcIntroController>(tag: tag);
          showIntroDetail(intro.pgcItem, intro.videoTags.value);
        } else {
          none('no PgcIntroPage');
        }
      case 'reply' when kind == 'yt':
        // the first thread row's own tap (yt_comment_pane.dart _thread: the
        // InkWell that opens the thread, the one with the long-press menu)
        final pane = widget((w) => w is YtCommentPane);
        if (WpRead.firstUnder(
              pane,
              (w) => w is InkWell && w.onLongPress != null && w.onTap != null,
            )?.widget
            case InkWell(:final onTap?)) {
          onTap();
        } else {
          none('no comment thread');
        }
      case 'reply':
        // the first comment with a reply opener, as a tap on its 共 N 条回复
        if (widget(
              (w) => w is ReplyItemGrpc && w.replyReply != null,
            )?.widget
            case ReplyItemGrpc(:final replyReply?, :final replyItem)) {
          replyReply(replyItem, null);
        } else {
          none('no comment');
        }
      default:
        stop(
          'popup takes episodes, viewpoints, medialist, post, notes, '
          'member, pgcdetail, ai, settings or reply, not "$what"',
        );
    }
    events['popup:$what'] = opened;
    if (opened is! String) return;
    await Future.delayed(const Duration(milliseconds: 1200));
    if (await WpRead.settled(() => true) == null) {
      stop('popup:$what: the window never settled');
    }
  }

  /// `closesheet`: the sheet the page has open closed as a back does: a
  /// global one (the PublishRoute above the page) popped, the page's own
  /// (a local history entry of its route) removed by the navigator's pop.
  Future<void> _closeSheet() async {
    final page = WpRead.find(tag!).page ?? stop('closesheet: the page is gone');
    final stack = Ctl.routes.stack;
    final top = stack.lastOrNull;
    if (top is PublishRoute ||
        (identical(top, page.route) && page.route.willHandlePopInternally)) {
      Get.key.currentState?.pop();
      events['closesheet'] = top is PublishRoute ? 'global' : 'page';
    } else {
      skip('closesheet', 'no sheet open');
      events['closesheet'] = 'none';
      return;
    }
    await Future.delayed(const Duration(milliseconds: 900));
    if (await WpRead.settled(() => true) == null) {
      stop('closesheet: the window never settled');
    }
  }

  int? _opensMark;

  /// Waits for the fullscreen flag to be [target] with fsProcessing false,
  /// then reads [label] once settled (§6.2 「完成」). On Android also the
  /// window's orientation [orient] (unless `any`), at most 5 s after the
  /// flag: the rotation can land after resetScreenRotation has returned
  /// and fsProcessing cleared (PC 4955-4970); not there = not measured.
  Future<void> _fsDone(bool target, String label, [String? orient]) async {
    final clock = Stopwatch()..start();
    while (player.isFullScreen.value != target || player.fsProcessing) {
      if (clock.elapsed > const Duration(seconds: 10)) {
        stop('fullscreen $target: the flag never settled');
      }
      await Future.delayed(const Duration(milliseconds: 20));
    }
    events['${label}Ms'] = clock.elapsedMilliseconds;
    if (!Platform.isAndroid) {
      await read(label);
      return;
    }
    final flagMs = _clock.elapsedMilliseconds;
    int? orientMs;
    if (orient != 'any') {
      final wait = Stopwatch()..start();
      while (_orientation() != orient) {
        if (wait.elapsed > const Duration(seconds: 5)) {
          events['${label}Rotation'] = _rotation(flagMs, null);
          stop('$label: the window never turned $orient (5 s)');
        }
        await Future.delayed(const Duration(milliseconds: 20));
      }
      orientMs = _clock.elapsedMilliseconds;
    }
    await read(label);
    events['${label}Rotation'] = _rotation(flagMs, orientMs);
    // and the page's own MediaQuery at the frame the reading was taken
    // (read settles first: the window may turn again in that second)
    if (orient != 'any') {
      final at = _pageOrientation(moments[label]);
      if (at != orient) {
        stop('$label: the page was $at at its reading, not $orient');
      }
    }
  }

  /// The page's orientation as its MediaQuery had it in [reading] (the
  /// reading's `window.logical`, read in the post-frame callback the
  /// settle ends with): what MediaQuery.orientationOf gives the page.
  static String _pageOrientation(Object? reading) => switch (reading) {
    {'window': {'logical': [final num w, final num h]}} =>
      w > h ? 'landscape' : 'portrait',
    _ => 'unknown',
  };

  // ------------------------------------------------------------ expand

  /// `expandplay[:N]` (R5b, M1, T3; design §6.4 R5 「读数的时刻」): paused,
  /// the portrait header collapsed to the bar, then played; the page's
  /// expand animation watched. One attempt counts when the expansion
  /// started below 0.5 (1 − offset / videoHeight) and its first tick at or
  /// above 0.5 that we saw was at most 0.9: in that range a height that
  /// follows `value` and one that follows `value²` differ by more than
  /// 0.05, and the header still changes from frame to frame, so a stale
  /// player height shows. Up to N attempts (3); events.expandStarted is
  /// whether any attempt started an expansion, events.expand the counted
  /// attempt or, with none, `sampled: false` and both checks
  /// `notSampled`. The page's AnimationController is made lazily by the
  /// page (BC `animationController`): it is read only once the page has
  /// made it (`animController`), never made here.
  Future<void> _expandPlay(int attempts) async {
    final ctr = bili;
    final tries = <Map<String, Object?>>[];
    Map<String, Object?>? counted;
    var started = false;
    for (var i = 0; i < attempts && counted == null; i++) {
      await player.seekTo(Duration.zero, isSeek: false);
      await player.pause();
      await Future.delayed(const Duration(milliseconds: 300));
      final outer = _list('nestedOuter');
      if (outer == null) stop('expandplay: no nestedOuter list (not portrait)');
      outer.position.jumpTo(outer.position.maxScrollExtent);
      await Future.delayed(const Duration(milliseconds: 300));
      if (await WpRead.settled(() => true) == null) {
        stop('expandplay: the window never settled');
      }
      final offset = ctr.scrollCtr.hasClients ? ctr.scrollCtr.offset : 0.0;
      final videoHeight = ctr.videoHeight;
      final start = videoHeight > 0 ? 1 - offset / videoHeight : 1.0;
      final t = await _watchExpand(start);
      tries.add(t);
      if (t['started'] == true) started = true;
      if (t['inRange'] == true) counted = t;
    }
    double r3(Object? v) => ((v as num) * 1000).roundToDouble() / 1000;
    events['expandStarted'] = started;
    events['expandAttempts'] = [
      for (final t in tries)
        {
          'start': r3(t['start']!),
          'sampledAt': t['value'] == null ? 'none' : r3(t['value']),
          'inRange': t['inRange'],
        },
    ];
    final c = counted;
    events['expand'] = c == null
        ? {
            'sampled': false,
            'headerFollowsValue': 'notSampled',
            'playerMatchesHeader': 'notSampled',
          }
        : {
            'sampled': true,
            'startBelowHalf': true,
            'value': r3(c['value']),
            'headerHeight': c['headerHeight'],
            'videoHeight': c['videoHeight'],
            'playerMaxHeight': c['playerMaxHeight'],
            'headerFollowsValue': c['headerFollowsValue'],
            'playerMatchesHeader': c['playerMatchesHeader'],
          };
  }

  /// One expansion: played, watched until it has run (1.5 s).
  Future<Map<String, Object?>> _watchExpand(double start) async {
    final ctr = bili;
    final out = <String, Object?>{'start': start, 'started': false};
    AnimationController? anim;
    var on = true;
    var sampled = false;
    void onTick() {
      final a = anim;
      if (!on || sampled || a == null || !ctr.isExpanding || a.value < 0.5) {
        return;
      }
      sampled = true;
      final value = a.value;
      final videoHeight = ctr.videoHeight;
      out['value'] = value;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final extras = WpRead.read(tag!)['extras'];
        Object? header;
        Object? playerMax;
        if (extras case {
          'header': {'maxExtent': final h},
          'playerBox': {'maxHeight': final p},
        }) {
          header = h;
          playerMax = p;
        }
        out
          ..['headerHeight'] = header ?? WpRead.unread('noHeader')
          ..['videoHeight'] = WpRead.half(videoHeight)
          ..['playerMaxHeight'] = playerMax ?? WpRead.unread('noPlayer')
          ..['headerFollowsValue'] = header is double
              ? (header / videoHeight - value).abs() < 0.05
              : WpRead.unread('noHeader')
          ..['playerMatchesHeader'] = header is double && playerMax is double
              ? playerMax == header
              : WpRead.unread('noHeader');
      });
    }

    // every frame: the page's controller once it has made it, and whether
    // it is expanding
    void frame(Duration _) {
      if (!on) return;
      if (anim == null && ctr.animController != null) {
        anim = ctr.animController!..addListener(onTick);
      }
      if (ctr.isExpanding) out['started'] = true;
      WidgetsBinding.instance.addPostFrameCallback(frame);
    }

    WidgetsBinding.instance
      ..addPostFrameCallback(frame)
      ..scheduleFrame();
    try {
      await player.play();
      await Future.delayed(const Duration(milliseconds: 1500));
    } finally {
      on = false;
      anim?.removeListener(onTick);
    }
    final v = out['value'];
    out['inRange'] =
        start < 0.5 && v is double && v >= 0.5 && v <= 0.9 && sampled;
    return out;
  }

  /// Every change of the bilibili page's tab set or index, with the roles
  /// and the season panels built then (R4 「截断与重置的区分」, 同步调用):
  /// polled, so a change undone within 30 ms is not seen.
  void _watchTabs() {
    final ctr = bili;
    final seq = <Object?>[];
    events['tabSeq'] = seq;
    Object? last;
    void poll() {
      final tabs = WpRead.tabsOf(ctr);
      final key = (identityHashCode(tabs), tabs.length, tabs.index);
      if (key == last) return;
      last = key;
      final bars = WpRead.tabBars(tag!);
      seq.add({
        'length': tabs.length,
        'index': tabs.index,
        'roles': bars.isEmpty ? 'none' : bars.first.roles,
        'panels': WpRead.panels(tag!),
      });
    }

    poll();
    final timer = Timer.periodic(
      const Duration(milliseconds: 30),
      (_) => poll(),
    );
    _cleanUps.add(timer.cancel);
  }

  // ------------------------------------------------------------ frames

  static const _frameColumns = [
    'ms',
    'frame',
    'width',
    'height',
    'isFullScreen',
    'fsProcessing',
    'first',
    'threeColumn',
    'split16x9',
    'split9x16',
    'tabs',
    'index',
    'tabAreaOffstage',
  ];
  final _frames = <List<Object?>>[];
  var _framesOn = false;
  var _frameNo = 0;
  static _WpRun? _framesFor;
  static var _framesHooked = false;

  /// The per-frame record of §6.2 「逐帧记录」 (record only: no field table
  /// compares it): cheap scalars each frame; the one walk is up from the
  /// tab area (its GlobalKey's element) for whether it is offstage.
  void _startFrames() {
    _framesOn = true;
    _framesFor = this;
    if (!_framesHooked) {
      _framesHooked = true;
      SchedulerBinding.instance.addPersistentFrameCallback((_) {
        final run = _framesFor;
        if (run != null && run._framesOn) run._frame();
      });
    }
  }

  void _frame() {
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    final ratio = (view?.devicePixelRatio ?? 1) * Pref.uiScale;
    final p = player;
    final branch = SelfTestProbe.branches[tag];
    Object? tabs;
    Object? index;
    Object? offstage;
    if (kind == 'bili' && Get.isRegistered<VideoDetailController>(tag: tag)) {
      final ctr = Get.find<VideoDetailController>(tag: tag);
      final t = WpRead.tabsOf(ctr);
      tabs = t.length;
      index = t.index;
      final area = ctr.childKey.currentContext;
      offstage = area is Element ? WpRead.offstage(area) : null;
    }
    _frames.add([
      _clock.elapsedMilliseconds,
      _frameNo++,
      WpRead.half((view?.physicalSize.width ?? 0) / ratio),
      WpRead.half((view?.physicalSize.height ?? 0) / ratio),
      p.isFullScreen.value,
      p.fsProcessing,
      branch?.first,
      branch?.threeColumn,
      branch?.split16x9,
      branch?.split9x16,
      tabs,
      index,
      offstage,
    ]);
  }
}

/// `push:blank` (self_test.dart `--wp-steps`): a plain page over the watch
/// page, no watch page itself, so the page under it is covered and nothing
/// takes its player (design §6.4 R9 「推一个不夺播放器的页面」, R9a).
class _WpBlankPage extends StatelessWidget {
  const _WpBlankPage();

  @override
  Widget build(BuildContext context) =>
      const ColoredBox(color: Color(0xFF000000), child: SizedBox.expand());
}
