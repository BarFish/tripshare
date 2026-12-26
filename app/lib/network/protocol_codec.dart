import 'dart:convert';
import 'dart:typed_data';

/// The bytes did not follow our message format (for example, a frame that
/// claims to be bigger than the limit).
class ProtocolException implements Exception {
  final String message;
  const ProtocolException(this.message);

  @override
  String toString() => 'ProtocolException: $message';
}

/// Encodes and decodes frames (design §3.6, §4.2):
/// a 4-byte big-endian length, then that many bytes of UTF-8 JSON.
class ProtocolCodec {
  static const int lengthPrefixSize = 4;

  /// The same limit as the server: 64 KiB of JSON per frame.
  final int maxJsonSize;

  const ProtocolCodec({this.maxJsonSize = 65536});

  /// Builds one frame from a JSON object.
  Uint8List encodeJson(Map<String, dynamic> message) {
    final body = utf8.encode(jsonEncode(message));
    if (body.length > maxJsonSize) {
      throw ProtocolException('Message too large: ${body.length} bytes');
    }

    final frame = Uint8List(lengthPrefixSize + body.length);
    ByteData.sublistView(frame).setUint32(0, body.length, Endian.big);
    frame.setRange(lengthPrefixSize, frame.length, body);
    return frame;
  }

  /// Turns a stream of TCP chunks into a stream of frame bodies.
  ///
  /// TCP has no message borders: one frame can arrive in several chunks,
  /// and one chunk can hold several frames. Bytes are kept in [buffer]
  /// until a whole frame is there.
  Stream<Uint8List> decode(Stream<Uint8List> chunks) async* {
    var buffer = Uint8List(0);

    await for (final chunk in chunks) {
      buffer = _join(buffer, chunk);

      // A chunk may complete more than one frame, so loop.
      while (buffer.length >= lengthPrefixSize) {
        final length =
            ByteData.sublistView(buffer).getUint32(0, Endian.big);

        // Check the length before waiting for the body, so a bad server
        // can't make us collect gigabytes.
        if (length > maxJsonSize) {
          throw ProtocolException('Frame too large: $length bytes');
        }

        final end = lengthPrefixSize + length;
        if (buffer.length < end) break; // the rest hasn't arrived yet

        yield buffer.sublist(lengthPrefixSize, end); // a copy
        buffer = buffer.sublist(end); // keep what's left for the next frame
      }
    }
    // The stream ended. Leftover bytes are a cut-off frame from a closed
    // connection; they are dropped, like the server does.
  }

  static Uint8List _join(Uint8List a, Uint8List b) {
    if (a.isEmpty) return b;
    final joined = Uint8List(a.length + b.length);
    joined.setRange(0, a.length, a);
    joined.setRange(a.length, joined.length, b);
    return joined;
  }
}
