// test/features/downloads/download_stall_resume_test.dart
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as p;
import 'package:pulsr/core/constants/channels.dart';
import 'package:pulsr/core/di/injection.dart';
import 'package:pulsr/core/errors/failures.dart';
import 'package:pulsr/core/services/yt_download_service.dart';
import 'package:pulsr/core/services/yt_download_transfer_math.dart';
import 'package:pulsr/core/services/ytm_service.dart';
import 'package:pulsr/data/db/app_database.dart';
import 'package:pulsr/data/scanner/media_scanner_service.dart';
import 'package:pulsr/domain/models/ytm_track.dart';
import 'package:pulsr/domain/repositories/music_repository_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockYtmService extends Mock implements YtmService {}

class _MockMediaScanner extends Mock implements MediaScannerService {}

class _MockMusicRepository extends Mock implements IMusicRepository {}

const _downloadChannel = MethodChannel(PulsrChannels.ytDownload);
const _tagChannel = MethodChannel(PulsrChannels.tagEditor);
const _pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

class _FakeHeaders implements HttpHeaders {
  final Map<String, String> values = {};

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name.toLowerCase()] = value.toString();
  }

  @override
  String? value(String name) => values[name.toLowerCase()];

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeResponse extends Stream<List<int>> implements HttpClientResponse {
  _FakeResponse({
    required this.statusCode,
    this.body = const [],
    this.fixedContentLength,
    this.bodyStream,
    Map<String, String> headers = const {},
  }) {
    responseHeaders.values.addAll(headers);
  }

  @override
  final int statusCode;
  final List<int> body;
  final int? fixedContentLength;
  final Stream<List<int>>? bodyStream;
  final _FakeHeaders responseHeaders = _FakeHeaders();

  @override
  int get contentLength => fixedContentLength ?? body.length;

  @override
  HttpHeaders get headers => responseHeaders;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      (bodyStream ?? Stream<List<int>>.value(body)).listen(
        onData,
        onError: onError,
        onDone: onDone,
        cancelOnError: cancelOnError,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeRequest implements HttpClientRequest {
  _FakeRequest(this.uri, this._onClose);

  @override
  final Uri uri;

  @override
  final _FakeHeaders headers = _FakeHeaders();

  final Future<_FakeResponse> Function(_FakeRequest request) _onClose;

  @override
  Future<HttpClientResponse> close() => _onClose(this);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeClient implements HttpClient {
  _FakeClient(this._handler);

  final Future<_FakeResponse> Function(_FakeRequest request) _handler;
  final List<_FakeRequest> requests = [];

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    final request = _FakeRequest(url, _handler);
    requests.add(request);
    return request;
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

List<int> _m4aBody(int size) {
  final bytes = List<int>.filled(size, 0);
  if (size >= 12) {
    bytes[4] = 0x66; // f
    bytes[5] = 0x74; // t
    bytes[6] = 0x79; // y
    bytes[7] = 0x70; // p
    bytes[8] = 0x4D; // M
    bytes[9] = 0x34; // 4
    bytes[10] = 0x41; // A
    bytes[11] = 0x20; // space
  }
  for (var i = 12; i < size; i++) {
    bytes[i] = i & 0xFF;
  }
  return bytes;
}

YtmStream _stream({
  required String videoId,
  required String url,
  String container = 'm4a',
  int bitrateKbps = 128,
  Duration duration = const Duration(minutes: 3),
}) =>
    YtmStream(
      videoId: videoId,
      url: url,
      mimeType: 'audio/mp4',
      container: container,
      bitrateKbps: bitrateKbps,
      duration: duration,
      title: 'Track',
      artist: 'Artist',
      userAgent: 'TestAgent/1.0',
    );

SongsTableData _song(String videoId) => YtmTrack(
      videoId: videoId,
      title: 'Track',
      artist: 'Artist',
      duration: const Duration(minutes: 3),
    ).toSongData();

void _mockChannel(
  MethodChannel channel,
  Future<Object?> Function(MethodCall call)? handler,
) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, handler);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late _MockYtmService ytm;
  late _MockMediaScanner scanner;
  late _MockMusicRepository repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    tempDir = Directory.systemTemp.createTempSync('pulsr_stall_resume_');

    ytm = _MockYtmService();
    when(() => ytm.ensurePoTokenReady()).thenAnswer((_) async => true);
    when(() => ytm.isWifiConnected()).thenAnswer((_) async => true);
    when(() => ytm.invalidatePoToken()).thenAnswer((_) async {});
    when(() => ytm.isBotCoolingDown).thenReturn(false);

    scanner = _MockMediaScanner();
    repo = _MockMusicRepository();
    when(() => repo.reconcileDownloadedSong(
          oldId: any(named: 'oldId'),
          newPath: any(named: 'newPath'),
          fallbackSong: any(named: 'fallbackSong'),
        )).thenAnswer((_) async => const Right<AppFailure, int?>(42));

    _mockChannel(_pathProviderChannel, (call) async => tempDir.path);
    _mockChannel(_downloadChannel, (call) async {
      switch (call.method) {
        case 'getFreeDiskSpace':
          return 500 * 1024 * 1024;
        case 'saveToMusic':
          return p.join(tempDir.path, 'saved.m4a');
        case 'startDownloadForeground':
          return true;
        default:
          return null;
      }
    });
    _mockChannel(_tagChannel, (call) async {
      if (call.method == 'writeTags') return true;
      return null;
    });
    HttpOverrides.global = null;
  });

  tearDown(() async {
    _mockChannel(_pathProviderChannel, null);
    _mockChannel(_downloadChannel, null);
    _mockChannel(_tagChannel, null);
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
    await getIt.reset();
  });

  test(
      'YtDownloadTransferMath defines bounded stall timeout and body-scoped resume stamps',
      () {
    expect(YtDownloadTransferMath.stallTimeout, const Duration(seconds: 45));

    final stamp = YtDownloadService.resumeStampFor(
      videoId: 'vidA',
      container: 'm4a',
      expectedBytes: 120000,
    );
    expect(YtDownloadService.resumeStampMatches(stamp, stamp), isTrue);
    expect(YtDownloadService.resumeStampMatches('$stamp\n', stamp), isTrue);
    expect(YtDownloadService.resumeStampMatches(null, stamp), isFalse);
    expect(
      YtDownloadService.resumeStampMatches(
        YtDownloadService.resumeStampFor(
          videoId: 'vidA',
          container: 'webm',
          expectedBytes: 120000,
        ),
        stamp,
      ),
      isFalse,
    );
  });

  test('resumes stamped partial over real loopback HTTP server with Range 206',
      () async {
    const videoId = 'vidHttpResume01';
    const totalSize = 128 * 1024;
    const partialSize = 70 * 1024;
    final fullBody = _m4aBody(totalSize);
    final observedRanges = <String?>[];

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    server.listen((req) async {
      final rangeHeader = req.headers.value(HttpHeaders.rangeHeader);
      observedRanges.add(rangeHeader);
      if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
        final parts = rangeHeader.substring(6).split('-');
        final start = int.parse(parts[0]);
        final end = parts.length > 1 && parts[1].isNotEmpty
            ? int.parse(parts[1])
            : totalSize - 1;
        final slice = fullBody.sublist(start, end + 1);
        req.response.statusCode = HttpStatus.partialContent;
        req.response.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $start-$end/$totalSize',
        );
        req.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
        req.response.contentLength = slice.length;
        req.response.add(slice);
      } else {
        req.response.statusCode = HttpStatus.ok;
        req.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
        req.response.contentLength = fullBody.length;
        req.response.add(fullBody);
      }
      await req.response.close();
    });

    final url = 'http://127.0.0.1:${server.port}/audio/$videoId.m4a';
    final streamObj = _stream(videoId: videoId, url: url);
    when(() => ytm.resolveStream(
          any(),
          quality: any(named: 'quality'),
          forceRefresh: any(named: 'forceRefresh'),
          preferM4a: any(named: 'preferM4a'),
          title: any(named: 'title'),
          artist: any(named: 'artist'),
        )).thenAnswer((_) async => streamObj);

    final dest = File(p.join(tempDir.path, 'ytdl_$videoId.m4a'));
    final partFile = File('${dest.path}.part');
    final stampFile = File('${dest.path}.part.stamp');
    await partFile.writeAsBytes(fullBody.sublist(0, partialSize));
    await stampFile.writeAsString(
      YtDownloadService.resumeStampFor(
        videoId: videoId,
        container: 'm4a',
        expectedBytes: YtDownloadService.estimateBytes(streamObj),
      ),
    );

    final httpClient = HttpClient();
    addTearDown(() => httpClient.close(force: true));
    final service = YtDownloadService(httpClient, ytm, scanner, repo);

    final result = await service.download(_song(videoId));
    expect(result.isRight(), isTrue);
    expect(observedRanges, contains('bytes=$partialSize-'));
    expect(await partFile.exists(), isFalse);
    expect(await stampFile.exists(), isFalse);
  });

  test(
      're-resolves stream URL on 403 Forbidden and resumes without discarding stamped partial',
      () async {
    const videoId = 'vid403Resume01';
    const totalSize = 128 * 1024;
    const partialSize = 70 * 1024;
    final fullBody = _m4aBody(totalSize);

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    var expiredHits = 0;
    var freshHits = 0;
    server.listen((req) async {
      if (req.uri.path.contains('/expired')) {
        expiredHits++;
        req.response.statusCode = HttpStatus.forbidden;
        await req.response.close();
        return;
      }
      freshHits++;
      final rangeHeader = req.headers.value(HttpHeaders.rangeHeader);
      if (rangeHeader == 'bytes=$partialSize-') {
        final slice = fullBody.sublist(partialSize);
        req.response.statusCode = HttpStatus.partialContent;
        req.response.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $partialSize-${totalSize - 1}/$totalSize',
        );
        req.response.contentLength = slice.length;
        req.response.add(slice);
      } else {
        req.response.statusCode = HttpStatus.ok;
        req.response.contentLength = fullBody.length;
        req.response.add(fullBody);
      }
      await req.response.close();
    });

    final expiredUrl = 'http://127.0.0.1:${server.port}/expired/$videoId.m4a';
    final freshUrl = 'http://127.0.0.1:${server.port}/fresh/$videoId.m4a';
    var resolveCalls = 0;
    when(() => ytm.resolveStream(
          any(),
          quality: any(named: 'quality'),
          forceRefresh: any(named: 'forceRefresh'),
          preferM4a: any(named: 'preferM4a'),
          title: any(named: 'title'),
          artist: any(named: 'artist'),
        )).thenAnswer((invocation) async {
      resolveCalls++;
      final forceRefresh = invocation.namedArguments[#forceRefresh] == true;
      return _stream(
        videoId: videoId,
        url: forceRefresh ? freshUrl : expiredUrl,
      );
    });

    final dest = File(p.join(tempDir.path, 'ytdl_$videoId.m4a'));
    await File('${dest.path}.part')
        .writeAsBytes(fullBody.sublist(0, partialSize));
    await File('${dest.path}.part.stamp').writeAsString(
      YtDownloadService.resumeStampFor(
        videoId: videoId,
        container: 'm4a',
        expectedBytes: totalSize,
      ),
    );

    final httpClient = HttpClient();
    addTearDown(() => httpClient.close(force: true));
    final service = YtDownloadService(httpClient, ytm, scanner, repo);

    final result = await service.download(_song(videoId));
    expect(result.isRight(), isTrue);
    expect(expiredHits, greaterThanOrEqualTo(1));
    expect(freshHits, greaterThanOrEqualTo(1));
    expect(resolveCalls, greaterThanOrEqualTo(2));
  });

  test(
      'preserves partial bytes on mid-stream stall timeout and resumes on next attempt',
      () async {
    const videoId = 'vidStall01';
    const totalSize = 128 * 1024;
    const firstChunkSize = 70 * 1024;
    final fullBody = _m4aBody(totalSize);
    var attempt = 0;

    final fakeClient = _FakeClient((req) async {
      attempt++;
      if (attempt == 1) {
        final controller = StreamController<List<int>>();
        controller.add(fullBody.sublist(0, firstChunkSize));
        controller.addError(TimeoutException('Simulated half-open stall'));
        unawaited(controller.close());
        return _FakeResponse(
          statusCode: HttpStatus.ok,
          fixedContentLength: totalSize,
          bodyStream: controller.stream,
        );
      }
      final range = req.headers.value(HttpHeaders.rangeHeader);
      if (range == 'bytes=$firstChunkSize-') {
        final tail = fullBody.sublist(firstChunkSize);
        return _FakeResponse(
          statusCode: HttpStatus.partialContent,
          body: tail,
          headers: {
            HttpHeaders.contentRangeHeader:
                'bytes $firstChunkSize-${totalSize - 1}/$totalSize',
          },
        );
      }
      return _FakeResponse(
        statusCode: HttpStatus.ok,
        body: fullBody,
      );
    });

    when(() => ytm.resolveStream(
          any(),
          quality: any(named: 'quality'),
          forceRefresh: any(named: 'forceRefresh'),
          preferM4a: any(named: 'preferM4a'),
          title: any(named: 'title'),
          artist: any(named: 'artist'),
        )).thenAnswer((_) async => _stream(
          videoId: videoId,
          url: 'https://example.invalid/$videoId.m4a',
        ));

    final service = YtDownloadService(fakeClient, ytm, scanner, repo);
    final result = await service.download(_song(videoId));

    expect(result.isRight(), isTrue);
    expect(attempt, greaterThanOrEqualTo(2));
  });
}
