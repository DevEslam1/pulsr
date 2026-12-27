// Focused unit tests for DLNA XML/DIDL-Lite/AVTransport/SSDP/UPnP helpers.
import 'package:flutter_test/flutter_test.dart';
import 'package:pulsr/features/dlna/av_transport.dart';
import 'package:pulsr/features/dlna/ssdp_client.dart';
import 'package:pulsr/features/dlna/upnp_device.dart';
import 'package:pulsr/features/dlna/upnp_entities.dart';

void main() {
  group('decodeXmlEntities', () {
    test('decodes named XML entities', () {
      expect(
        decodeXmlEntities('A &amp; B &lt;C&gt; &quot;D&quot; &apos;E&apos;'),
        'A & B <C> "D" \'E\'',
      );
    });

    test('decodes decimal and hexadecimal numeric character references', () {
      expect(decodeXmlEntities('&#65;&#x42;&#X43;'), 'ABC');
    });

    test('leaves out-of-range, surrogate, and unknown entities intact', () {
      expect(decodeXmlEntities('&#xD800;'), '&#xD800;');
      expect(decodeXmlEntities('&#x110000;'), '&#x110000;');
      expect(decodeXmlEntities('&unknown;'), '&unknown;');
      expect(decodeXmlEntities('no entities here'), 'no entities here');
    });
  });

  group('TransportState', () {
    test('maps wire values case-insensitively with whitespace trimming', () {
      expect(TransportState.fromUpnp(' playing '), TransportState.playing);
      expect(
        TransportState.fromUpnp('paused_playback'),
        TransportState.paused,
      );
      expect(
        TransportState.fromUpnp('PAUSED_RECORDING'),
        TransportState.pausedRecording,
      );
      expect(TransportState.fromUpnp('STOPPED'), TransportState.stopped);
      expect(
        TransportState.fromUpnp('TRANSITIONING'),
        TransportState.transitioning,
      );
      expect(
        TransportState.fromUpnp('NO_MEDIA_PRESENT'),
        TransportState.noMedia,
      );
      expect(TransportState.fromUpnp(null), TransportState.unknown);
      expect(TransportState.fromUpnp('SOMETHING_ELSE'), TransportState.unknown);
    });

    test('isPaused returns true only for paused and pausedRecording', () {
      expect(TransportState.paused.isPaused, isTrue);
      expect(TransportState.pausedRecording.isPaused, isTrue);
      expect(TransportState.playing.isPaused, isFalse);
      expect(TransportState.stopped.isPaused, isFalse);
      expect(TransportState.unknown.isPaused, isFalse);
    });
  });

  group('AvTransportClient pure helpers', () {
    test('soapAction formats quoted AVTransport:1 header value', () {
      expect(
        AvTransportClient.soapAction('Play'),
        '"urn:schemas-upnp-org:service:AVTransport:1#Play"',
      );
    });

    test('buildSetAvTransportUriEnvelope escapes URI and DIDL metadata', () {
      final env = AvTransportClient.buildSetAvTransportUriEnvelope(
        uri: 'http://192.168.1.5:8080/track?a=1&b=2',
        didlMetadata: '<DIDL-Lite><dc:title>Tom & Jerry</dc:title></DIDL-Lite>',
      );
      expect(env, contains('<InstanceID>0</InstanceID>'));
      expect(env, contains('http://192.168.1.5:8080/track?a=1&amp;b=2'));
      expect(env, contains('&lt;DIDL-Lite&gt;'));
      expect(env, contains('Tom &amp; Jerry'));
    });

    test('buildSetNextAvTransportUriEnvelope wraps next URI and metadata', () {
      final env = AvTransportClient.buildSetNextAvTransportUriEnvelope(
        nextUri: 'http://192.168.1.5:8080/next.flac',
        nextDidlMetadata: '<DIDL-Lite/>',
        instanceId: '1',
      );
      expect(env, contains('<u:SetNextAVTransportURI'));
      expect(env, contains('<InstanceID>1</InstanceID>'));
      expect(env,
          contains('<NextURI>http://192.168.1.5:8080/next.flac</NextURI>'));
    });

    test(
        'buildPlayEnvelope, buildPauseEnvelope, buildStopEnvelope, next, previous',
        () {
      expect(AvTransportClient.buildPlayEnvelope(speed: '1'),
          contains('<Speed>1</Speed>'));
      expect(AvTransportClient.buildPauseEnvelope(), contains('<u:Pause'));
      expect(AvTransportClient.buildStopEnvelope(), contains('<u:Stop'));
      expect(AvTransportClient.buildNextEnvelope(), contains('<u:Next'));
      expect(
          AvTransportClient.buildPreviousEnvelope(), contains('<u:Previous'));
    });

    test('buildSeekEnvelope formats target duration as HH:MM:SS', () {
      final env = AvTransportClient.buildSeekEnvelope(
        position: const Duration(hours: 1, minutes: 2, seconds: 5),
      );
      expect(env, contains('<Unit>REL_TIME</Unit>'));
      expect(env, contains('<Target>01:02:05</Target>'));
    });

    test('buildDidlLiteMetadata handles defaults, escaping, size and duration',
        () {
      final didl = AvTransportClient.buildDidlLiteMetadata(
        url: 'http://192.168.1.2:9000/song.mp3?x=1&y=2',
        title: 'A < B & C',
        artist: 'Artist "1"',
        album: "Album '2'",
        size: 1024,
        duration: const Duration(minutes: 3, seconds: 42),
        itemId: '42',
      );
      expect(didl, contains('id="42"'));
      expect(didl, contains('<dc:title>A &lt; B &amp; C</dc:title>'));
      expect(didl, contains('<dc:creator>Artist &quot;1&quot;</dc:creator>'));
      expect(didl, contains('<upnp:artist>Artist &quot;1&quot;</upnp:artist>'));
      expect(didl, contains('<upnp:album>Album &apos;2&apos;</upnp:album>'));
      expect(didl, contains('protocolInfo="http-get:*:audio/mpeg:*"'));
      expect(didl, contains('size="1024"'));
      expect(didl, contains('duration="00:03:42"'));
      expect(didl,
          contains('>http://192.168.1.2:9000/song.mp3?x=1&amp;y=2</res>'));
    });

    test('buildDidlLiteMetadata omits negative size and empty optional tags',
        () {
      final didl = AvTransportClient.buildDidlLiteMetadata(
        url: 'http://192.168.1.2:9000/song.mp3',
        title: '',
        artist: null,
        size: -1,
      );
      expect(didl, isNot(contains('<dc:title>')));
      expect(didl, isNot(contains('<upnp:artist>')));
      expect(didl, isNot(contains('size=')));
    });

    test('formatUpnpDuration clamps negative durations to 00:00:00', () {
      expect(
        AvTransportClient.formatUpnpDuration(const Duration(seconds: -5)),
        '00:00:00',
      );
      expect(
        AvTransportClient.formatUpnpDuration(
          const Duration(hours: 2, minutes: 9, seconds: 4),
        ),
        '02:09:04',
      );
    });

    test(
        'parseUpnpDuration parses H:MM:SS, MM:SS, fractional seconds, rejects invalid',
        () {
      expect(
        AvTransportClient.parseUpnpDuration('1:05:09'),
        const Duration(hours: 1, minutes: 5, seconds: 9),
      );
      expect(
        AvTransportClient.parseUpnpDuration('03:12.456'),
        const Duration(minutes: 3, seconds: 12),
      );
      expect(AvTransportClient.parseUpnpDuration('NOT_IMPLEMENTED'), isNull);
      expect(AvTransportClient.parseUpnpDuration(''), isNull);
      expect(AvTransportClient.parseUpnpDuration(null), isNull);
      expect(AvTransportClient.parseUpnpDuration('-1:00:00'), isNull);
      expect(AvTransportClient.parseUpnpDuration('1:2:3:4'), isNull);
    });

    test('elementText ignores namespace prefixes and decodes entities', () {
      const xml = '<s:Envelope><u:GetPositionInfoResponse>'
          '<RelTime>00:01:23</RelTime>'
          '<dc:title>Rock & Roll</dc:title>'
          '</u:GetPositionInfoResponse></s:Envelope>';
      expect(AvTransportClient.elementText(xml, 'RelTime'), '00:01:23');
      expect(AvTransportClient.elementText(xml, 'title'), 'Rock & Roll');
      expect(AvTransportClient.elementText(xml, 'missing'), isNull);
    });

    test('messageForErrorCode returns clear text for known and unknown codes',
        () {
      expect(AvTransportClient.messageForErrorCode(401), contains('rejected'));
      expect(AvTransportClient.messageForErrorCode(501), contains('support'));
      expect(AvTransportClient.messageForErrorCode(714), contains('seek'));
      expect(AvTransportClient.messageForErrorCode(null), contains('error'));
      expect(AvTransportClient.messageForErrorCode(999), contains('999'));
    });
  });

  group('SsdpClient pure parsing and SSRF guards', () {
    test('parseResponse accepts LF/CRLF and case-insensitive headers', () {
      const raw = 'HTTP/1.1 200 OK\n'
          'location: http://192.168.1.42:49152/desc.xml\n'
          'CACHE-CONTROL: max-age=1800\n'
          'st: urn:schemas-upnp-org:device:MediaRenderer:1\n'
          'USN: uuid:renderer-1::urn:schemas-upnp-org:device:MediaRenderer:1\n'
          'server: Linux/5.0 UPnP/1.1\n\n';
      final parsed =
          SsdpClient.parseResponse(raw, sourceAddress: '192.168.1.42');
      expect(parsed, isNotNull);
      expect(parsed!.location, 'http://192.168.1.42:49152/desc.xml');
      expect(parsed.maxAgeSeconds, 1800);
      expect(parsed.sourceAddress, '192.168.1.42');
    });

    test('parseResponse ignores NOTIFY, M-SEARCH, and public host locations',
        () {
      expect(
        SsdpClient.parseResponse(
          'NOTIFY * HTTP/1.1\r\nLOCATION: http://192.168.1.42/desc.xml\r\n\r\n',
          sourceAddress: '192.168.1.42',
        ),
        isNull,
      );
      expect(
        SsdpClient.parseResponse(
          'HTTP/1.1 200 OK\r\nLOCATION: http://example.com/desc.xml\r\n\r\n',
          sourceAddress: '192.168.1.42',
        ),
        isNull,
      );
    });

    test(
        'isAllowedDescriptionLocation blocks loopback spoofing from LAN source',
        () {
      expect(
        SsdpClient.isAllowedDescriptionLocation(
          Uri.parse('http://127.0.0.1:8080/desc.xml'),
          '192.168.1.42',
        ),
        isFalse,
      );
      expect(
        SsdpClient.isAllowedDescriptionLocation(
          Uri.parse('http://192.168.1.42:8080/desc.xml'),
          '192.168.1.42',
        ),
        isTrue,
      );
      expect(
        SsdpClient.isAllowedDescriptionLocation(
          Uri.parse('ftp://192.168.1.42/desc.xml'),
          '192.168.1.42',
        ),
        isFalse,
      );
    });
  });

  group('UpnpDeviceDescription.parse', () {
    test('parses namespace-prefixed XML with CDATA and relative controlURL',
        () {
      const xml = '''
<r:root xmlns:r="urn:schemas-upnp-org:device-1-0">
  <r:URLBase>http://192.168.1.50:8080/</r:URLBase>
  <r:device>
    <r:deviceType>urn:schemas-upnp-org:device:MediaRenderer:1</r:deviceType>
    <r:friendlyName><![CDATA[Living Room &amp; TV]]></r:friendlyName>
    <r:UDN>uuid:abc-123</r:UDN>
    <r:serviceList>
      <r:service>
        <r:serviceType>urn:schemas-upnp-org:service:AVTransport:1</r:serviceType>
        <r:serviceId>urn:upnp-org:serviceId:AVTransport</r:serviceId>
        <r:controlURL>/upnp/control/avtransport</r:controlURL>
      </r:service>
    </r:serviceList>
  </r:device>
</r:root>
''';
      final desc = UpnpDeviceDescription.parse(
        xml,
        location: Uri.parse('http://192.168.1.50:8080/desc.xml'),
      );
      expect(desc.friendlyName, 'Living Room & TV');
      expect(desc.identity, 'uuid:abc-123');
      expect(desc.isMediaRenderer, isTrue);
      expect(
        desc.avTransportControlUrl.toString(),
        'http://192.168.1.50:8080/upnp/control/avtransport',
      );
    });

    test('throws typed UpnpParseError for empty XML and missing friendlyName',
        () {
      expect(
        () => UpnpDeviceDescription.parse(
          '   ',
          location: Uri.parse('http://192.168.1.50:8080/desc.xml'),
        ),
        throwsA(
          isA<UpnpParseError>()
              .having((e) => e.code, 'code', 'DLNA_EMPTY_DESCRIPTION'),
        ),
      );
      expect(
        () => UpnpDeviceDescription.parse(
          '<root><device/></root>',
          location: Uri.parse('http://192.168.1.50:8080/desc.xml'),
        ),
        throwsA(
          isA<UpnpParseError>()
              .having((e) => e.code, 'code', 'DLNA_FRIENDLY_NAME'),
        ),
      );
    });
  });
}
