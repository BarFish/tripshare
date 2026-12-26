import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:uuid/uuid.dart';

import '../config.dart';
import 'protocol_codec.dart';

/// The server answered with status ERROR (design §4.7).
/// The app decides what to show by [code], never by [message].
class ApiException implements Exception {
  final int code;
  final String name;
  final String message;

  const ApiException(this.code, this.name, this.message);

  @override
  String toString() => 'ApiException($code $name): $message';
}

/// No answer: the server can't be reached, the connection broke,
/// the TLS check failed, or the answer took too long.
class ApiConnectionException implements Exception {
  final String message;

  const ApiConnectionException(this.message);

  @override
  String toString() => 'ApiConnectionException: $message';
}

/// One TLS 1.3 connection to the API server (design §3.6).
///
/// [send] adds the request envelope, writes one frame and waits for the
/// response with the same request_id. Several requests can wait at once.
class ApiClient {
  static const int protocolVersion = 1;

  final String host;
  final int port;

  /// Our CA certificate (PEM). It is the only certificate the client trusts.
  final List<int> caCert;

  final Duration connectTimeout;
  final Duration requestTimeout;
  final ProtocolCodec _codec;
  final Uuid _uuid = const Uuid();

  /// Set after LOGIN; sent with every request while not null.
  String? sessionToken;

  SecureSocket? _socket;
  Future<SecureSocket>? _connecting;

  /// Requests that wait for an answer, by request_id.
  final Map<String, Completer<Map<String, dynamic>>> _pending = {};

  ApiClient({
    required this.host,
    required this.port,
    required this.caCert,
    this.connectTimeout = const Duration(seconds: 10),
    this.requestTimeout = const Duration(seconds: 15),
    ProtocolCodec codec = const ProtocolCodec(),
  }) : _codec = codec;

  /// A client for the server in [AppConfig], trusting the bundled CA.
  static Future<ApiClient> fromConfig() async {
    final ca = await rootBundle.load(AppConfig.caCertAsset);
    return ApiClient(
      host: AppConfig.serverHost,
      port: AppConfig.serverPort,
      caCert: ca.buffer.asUint8List(ca.offsetInBytes, ca.lengthInBytes),
    );
  }

  /// Opens the connection, or returns the open one.
  /// Two requests that start together share one connection attempt.
  Future<SecureSocket> connect() {
    final socket = _socket;
    if (socket != null) return Future.value(socket);
    return _connecting ??= _openSocket().whenComplete(() => _connecting = null);
  }

  /// Sends one request and returns the response's `data`.
  /// Throws [ApiException] for status ERROR, [ApiConnectionException]
  /// when there is no answer.
  Future<Map<String, dynamic>> send(
    String action, [
    Map<String, dynamic> payload = const {},
  ]) async {
    final socket = await connect();
    final requestId = _uuid.v4();
    final request = <String, dynamic>{
      'version': protocolVersion,
      'request_id': requestId,
      'action': action,
      'session_token': ?sessionToken, // left out while not logged in
      'payload': payload,
    };

    final completer = Completer<Map<String, dynamic>>();
    _pending[requestId] = completer;
    try {
      socket.add(_codec.encodeJson(request));
      return await completer.future.timeout(requestTimeout);
    } on TimeoutException {
      throw const ApiConnectionException('The server took too long to answer');
    } finally {
      _pending.remove(requestId);
    }
  }

  /// Closes the connection. Waiting requests fail.
  void close() {
    final socket = _socket;
    _socket = null;
    socket?.destroy();
    _failAll(const ApiConnectionException('Connection closed'));
  }

  SecurityContext _securityContext() {
    // withTrustedRoots: false = ignore the phone's built-in CAs.
    final context = SecurityContext(withTrustedRoots: false);
    context.setTrustedCertificatesBytes(caCert);
    context.minimumTlsProtocolVersion = TlsProtocolVersion.tls1_3;
    return context;
  }

  Future<SecureSocket> _openSocket() async {
    final SecureSocket socket;
    try {
      // Also checks that the certificate is for [host] (10.0.2.2 etc.).
      socket = await SecureSocket.connect(
        host,
        port,
        context: _securityContext(),
        timeout: connectTimeout,
      );
    } on TlsException {
      throw const ApiConnectionException('Secure connection failed');
    } on SocketException {
      throw const ApiConnectionException("Can't reach the server");
    } on TimeoutException {
      throw const ApiConnectionException("Can't reach the server");
    }

    _socket = socket;
    socket.done.ignore(); // write errors also end the stream below
    _codec
        .decode(socket)
        .listen(
          _onFrame,
          onError: (Object _) => _lost(socket),
          onDone: () => _lost(socket),
          cancelOnError: true,
        );
    return socket;
  }

  void _onFrame(Uint8List body) {
    final Object? response;
    try {
      response = jsonDecode(utf8.decode(body));
    } on FormatException {
      _failAll(const ApiConnectionException('Bad response from the server'));
      return;
    }
    if (response is! Map<String, dynamic>) {
      _failAll(const ApiConnectionException('Bad response from the server'));
      return;
    }

    final requestId = response['request_id'];
    if (requestId is! String) {
      // The server could not read a request (e.g. 101, 104), so it can't
      // say which one. Fail them all.
      _failAll(
        _errorFrom(response) ??
            const ApiConnectionException('Bad response from the server'),
      );
      return;
    }

    final completer = _pending.remove(requestId);
    if (completer == null) return; // late answer, the request timed out

    final data = response['data'];
    if (response['status'] == 'SUCCESS' && data is Map<String, dynamic>) {
      completer.complete(data);
    } else {
      completer.completeError(
        _errorFrom(response) ??
            const ApiConnectionException('Bad response from the server'),
      );
    }
  }

  /// The [ApiException] in an ERROR response, or null if it isn't one.
  static ApiException? _errorFrom(Map<String, dynamic> response) {
    final error = response['error'];
    if (response['status'] != 'ERROR' || error is! Map<String, dynamic>) {
      return null;
    }
    final code = error['code'];
    final name = error['name'];
    final message = error['message'];
    if (code is! int || name is! String || message is! String) return null;
    return ApiException(code, name, message);
  }

  /// The connection ended (closed by the server, network error, bad frame).
  /// The next [send] opens a new one.
  void _lost(SecureSocket socket) {
    if (identical(_socket, socket)) _socket = null;
    socket.destroy();
    _failAll(const ApiConnectionException('Connection to the server was lost'));
  }

  void _failAll(Object error) {
    final waiting = _pending.values.toList();
    _pending.clear();
    for (final completer in waiting) {
      if (!completer.isCompleted) completer.completeError(error);
    }
  }
}
