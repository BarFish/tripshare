import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/network/api_client.dart';
import 'package:tripshare/network/protocol_codec.dart';
import 'package:uuid/uuid.dart';

// Run from app/: the real certificates are in ../certs (made in setup).
final caCert = File('../certs/ca.crt').readAsBytesSync();
final otherCaCert = File('test/fixtures/other_ca.crt').readAsBytesSync();

typedef Json = Map<String, dynamic>;
typedef Reply = void Function(Json response);

const codec = ProtocolCodec();

/// A TLS 1.3 test server on 127.0.0.1 that calls [onRequest] for every
/// request frame. It answers only when [onRequest] calls reply.
class TestServer {
  final void Function(Json request, Reply reply, SecureSocket client) onRequest;
  final List<Json> requests = [];
  late final SecureServerSocket _server;
  int connections = 0;

  TestServer(this.onRequest);

  int get port => _server.port;

  Future<void> start() async {
    final context = SecurityContext()
      ..useCertificateChain('../certs/server.crt')
      ..usePrivateKey('../certs/server.key')
      ..minimumTlsProtocolVersion = TlsProtocolVersion.tls1_3;
    _server = await SecureServerSocket.bind('127.0.0.1', 0, context);
    _server.listen((client) {
      connections++;
      codec.decode(client).listen((body) {
        final request = jsonDecode(utf8.decode(body)) as Json;
        requests.add(request);
        onRequest(
          request,
          (response) => client.add(codec.encodeJson(response)),
          client,
        );
      }, onError: (_) {});
    }, onError: (_) {});
  }

  Future<void> stop() => _server.close();
}

Json ok(Json request, Json data) => {
  'version': 1,
  'request_id': request['request_id'],
  'status': 'SUCCESS',
  'data': data,
};

Json error(Object? requestId, int code, String name, String message) => {
  'version': 1,
  'request_id': requestId,
  'status': 'ERROR',
  'error': {'code': code, 'name': name, 'message': message},
};

ApiClient clientFor(
  TestServer server, {
  List<int>? ca,
  Duration timeout = const Duration(seconds: 5),
}) => ApiClient(
  host: '127.0.0.1',
  port: server.port,
  caCert: ca ?? caCert,
  requestTimeout: timeout,
);

void main() {
  late TestServer server;
  late ApiClient client;

  Future<void> startServer(
    void Function(Json request, Reply reply, SecureSocket client) onRequest, {
    List<int>? ca,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    server = TestServer(onRequest);
    await server.start();
    client = clientFor(server, ca: ca, timeout: timeout);
  }

  tearDown(() async {
    client.close();
    await server.stop();
  });

  test('sends the request envelope and returns data', () async {
    await startServer((request, reply, _) => reply(ok(request, {'n': 1})));

    final data = await client.send('LOGIN', {'email': 'a@b.co'});

    expect(data, {'n': 1});
    final request = server.requests.single;
    expect(request['version'], 1);
    expect(Uuid.isValidUUID(fromString: request['request_id']), isTrue);
    expect(request['action'], 'LOGIN');
    expect(request['payload'], {'email': 'a@b.co'});
    expect(request.containsKey('session_token'), isFalse);
  });

  test('adds the session token once it is set', () async {
    await startServer((request, reply, _) => reply(ok(request, {})));
    client.sessionToken = 'token-123';

    await client.send('GET_MY_PROFILE');

    expect(server.requests.single['session_token'], 'token-123');
    expect(server.requests.single['payload'], <String, dynamic>{});
  });

  test('an ERROR response becomes an ApiException', () async {
    await startServer(
      (request, reply, _) => reply(
        error(
          request['request_id'],
          201,
          'INVALID_CREDENTIALS',
          'Wrong email or password',
        ),
      ),
    );

    expect(
      client.send('LOGIN', {}),
      throwsA(
        isA<ApiException>()
            .having((e) => e.code, 'code', 201)
            .having((e) => e.name, 'name', 'INVALID_CREDENTIALS'),
      ),
    );
  });

  test('answers in a different order reach the right request', () async {
    final waiting = <(Json, Reply)>[];
    await startServer((request, reply, _) {
      waiting.add((request, reply));
      if (waiting.length == 2) {
        // Answer the second request first.
        for (final (req, rep) in waiting.reversed) {
          rep(ok(req, {'action': req['action']}));
        }
      }
    });

    final results = await Future.wait([
      client.send('FIRST'),
      client.send('SECOND'),
    ]);

    expect(results[0], {'action': 'FIRST'});
    expect(results[1], {'action': 'SECOND'});
    expect(server.connections, 1); // both used the same connection
  });

  test('refuses a server whose certificate is not from our CA', () async {
    await startServer(
      (request, reply, _) => reply(ok(request, {})),
      ca: otherCaCert,
    );

    expect(
      client.send('LOGIN', {}),
      throwsA(
        isA<ApiConnectionException>().having(
          (e) => e.message,
          'message',
          'Secure connection failed',
        ),
      ),
    );
  });

  test('no server listening is a connection error', () async {
    await startServer((request, reply, _) {});
    await server.stop(); // the port is now closed

    expect(
      client.send('LOGIN', {}),
      throwsA(
        isA<ApiConnectionException>().having(
          (e) => e.message,
          'message',
          "Can't reach the server",
        ),
      ),
    );
  });

  test(
    'a lost connection fails the request; the next one reconnects',
    () async {
      var first = true;
      await startServer((request, reply, socket) {
        if (first) {
          first = false;
          socket.destroy(); // drop the connection without answering
        } else {
          reply(ok(request, {'again': true}));
        }
      });

      await expectLater(
        client.send('ONE'),
        throwsA(isA<ApiConnectionException>()),
      );
      expect(await client.send('TWO'), {'again': true});
      expect(server.connections, 2);
    },
  );

  test('no answer in time is a connection error', () async {
    await startServer(
      (request, reply, _) {},
      timeout: const Duration(milliseconds: 300),
    );

    expect(
      client.send('LOGIN', {}),
      throwsA(
        isA<ApiConnectionException>().having(
          (e) => e.message,
          'message',
          'The server took too long to answer',
        ),
      ),
    );
  });

  test('an error with no request_id fails the waiting request', () async {
    await startServer(
      (request, reply, _) =>
          reply(error(null, 101, 'INVALID_JSON', 'Invalid JSON')),
    );

    expect(
      client.send('LOGIN', {}),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 101)),
    );
  });
}
