import 'dart:convert';

import 'package:flutter/services.dart';

import '../core/data.dart';

const channel = MethodChannel('myownresto/pos');

// Share only requests that are still running. A write separates old reads
// from any subsequent refresh, even when the write fails.
class RequestPool {
  final _active = <String, Future<dynamic>>{};
  void clear() => _active.clear();
  Future<dynamic> read(String key, Future<dynamic> Function() send) {
    final pending = _active[key];
    if (pending != null) return pending;
    late final Future<dynamic> next;
    next = Future.sync(send).whenComplete(() {
      if (identical(next, _active[key])) _active.remove(key);
    });
    return _active[key] = next;
  }
}

// Sort parameter names only. Repeated values stay in their original order.
String readKey(String path) {
  if (!path.contains('?')) return path;
  final uri = Uri.parse(path);
  final params = uri.queryParametersAll;
  return uri
      .replace(
        queryParameters: {
          for (final name in params.keys.toList()..sort()) name: params[name]!,
        },
      )
      .toString();
}

/// A client belongs to a single staff session. Invalidate it on sign-out
/// even if the next login will use the same outlet and staff ID.
final class PosClient {
  PosClient(this.scope, {this.transport = channel});
  final String scope;
  final MethodChannel transport;
  bool _closed = false;
  void close() {
    _closed = true;
    _pool.clear();
  }

  void _checkOpen() {
    if (_closed) throw StateError('Workspace changed');
  }

  Future<dynamic> call(String method, [RowData data = const {}]) async {
    _checkOpen();
    return jsonDecode(
      (await transport.invokeMethod<String>(
        method,
        jsonEncode({...data, 'scope': scope}),
      ))!,
    );
  }

  final _pool = RequestPool();
  Future<dynamic> api(
    String path, {
    String method = 'GET',
    RowData? body,
    String? key,
  }) async {
    _checkOpen();
    try {
      Future<dynamic> send() => call('api', {
        'path': path,
        'method': method,
        if (body != null) 'body': body,
        if (key != null) 'key': key,
      });
      if (method != 'GET' || body != null || key != null) {
        _pool.clear();
        try {
          return await send();
        } finally {
          _pool.clear();
        }
      }
      return await _pool.read(readKey(path), send);
    } finally {
      _checkOpen();
    }
  }
}
