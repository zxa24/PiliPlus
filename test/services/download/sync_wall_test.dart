// LibrePili: a risk-control wall as a sync sees it (feature-logs/
// download-sync design §6, AC12): the HTTP status a failed gRPC request is
// kept with (GrpcReq), bilibili's codes for a wall. Stand-ins only: a real
// wall cannot be called up on purpose.
import 'package:PiliPlus/grpc/grpc_req.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/services/download/download_sync.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the HTTP status of a failed request is its code; none otherwise', () {
    expect(GrpcReq.httpErrorCode(412), 412);
    expect(GrpcReq.httpErrorCode(500), 500);
    // no answer at all (the request wrapper's -1), an OK one, none
    expect(GrpcReq.httpErrorCode(-1), isNull);
    expect(GrpcReq.httpErrorCode(200), isNull);
    expect(GrpcReq.httpErrorCode(null), isNull);
  });

  test('a wall: 412, -352, -412; nothing else', () {
    expect([412, -352, -412].every(DownloadSync.isWall), isTrue);
    expect([null, 0, -400, -404, 500].any(DownloadSync.isWall), isFalse);
  });

  test('SyncWall.check throws for a wall only', () {
    expect(
      () => SyncWall.check(const Error('风控', code: -352)),
      throwsA(isA<SyncWall>()),
    );
    expect(
      () => SyncWall.check(const Error('Precondition Failed', code: 412)),
      throwsA(isA<SyncWall>()),
    );
    SyncWall.check(const Error('啥都木有', code: -404));
    SyncWall.check(const Success(1));
  });
}
