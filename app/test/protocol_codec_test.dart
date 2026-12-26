import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/network/protocol_codec.dart';

const codec = ProtocolCodec();

Uint8List bytes(List<int> values) => Uint8List.fromList(values);

/// Decodes the given chunks and returns the frame bodies as JSON.
Future<List<dynamic>> decodeAll(List<Uint8List> chunks) async {
  final frames = await codec.decode(Stream.fromIterable(chunks)).toList();
  return frames.map((body) => jsonDecode(utf8.decode(body))).toList();
}

void main() {
  group('encodeJson', () {
    test('puts the body length first, big-endian', () {
      final frame = codec.encodeJson({'a': 1}); // body: {"a":1} = 7 bytes
      expect(frame.sublist(0, 4), [0, 0, 0, 7]);
      expect(utf8.decode(frame.sublist(4)), '{"a":1}');
    });

    test('the length counts bytes, not characters', () {
      // Each Hebrew letter is 2 bytes in UTF-8.
      final frame = codec.encodeJson({'name': 'שלום'});
      final body = frame.sublist(4);
      final length = ByteData.sublistView(frame).getUint32(0);
      expect(length, body.length);
      expect(length, greaterThan('{"name":"שלום"}'.length));
    });

    test('refuses a message over the limit', () {
      const small = ProtocolCodec(maxJsonSize: 10);
      expect(
        () => small.encodeJson({'text': 'more than ten bytes'}),
        throwsA(isA<ProtocolException>()),
      );
    });
  });

  group('decode', () {
    test('one frame arriving in 3 chunks', () async {
      final frame = codec.encodeJson({'action': 'LOGIN'});
      // Cut inside the length prefix and inside the body.
      final chunks = [
        frame.sublist(0, 2),
        frame.sublist(2, 9),
        frame.sublist(9),
      ];
      expect(await decodeAll(chunks), [
        {'action': 'LOGIN'},
      ]);
    });

    test('2 frames arriving in 1 chunk', () async {
      final chunk = bytes([
        ...codec.encodeJson({'n': 1}),
        ...codec.encodeJson({'n': 2}),
      ]);
      expect(await decodeAll([chunk]), [
        {'n': 1},
        {'n': 2},
      ]);
    });

    test('the end of one frame and the start of the next in 1 chunk', () async {
      final a = codec.encodeJson({'n': 1});
      final b = codec.encodeJson({'n': 2});
      final chunks = [
        a.sublist(0, 5),
        bytes([...a.sublist(5), ...b.sublist(0, 3)]),
        b.sublist(3),
      ];
      expect(await decodeAll(chunks), [
        {'n': 1},
        {'n': 2},
      ]);
    });

    test('a frame bigger than the limit is an error', () async {
      // Claims 65,537 bytes: one over the limit.
      final chunk = bytes([0x00, 0x01, 0x00, 0x01]);
      expect(
        codec.decode(Stream.value(chunk)).toList(),
        throwsA(isA<ProtocolException>()),
      );
    });

    test('a frame cut off by a closed connection is dropped', () async {
      final frame = codec.encodeJson({'n': 1});
      expect(await decodeAll([frame.sublist(0, frame.length - 1)]), isEmpty);
    });
  });
}
