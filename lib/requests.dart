part of 'main.dart';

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

extension StationRequests on StationState {
  Future<dynamic> api(
    String path, {
    String method = 'GET',
    RowData? body,
    String? key,
  }) async {
    final before = scope;
    Future<dynamic> send() => call('api', {
      'path': path,
      'method': method,
      if (body != null) 'body': body,
      if (key != null) 'key': key,
    });
    if (method != 'GET' || body != null || key != null) {
      pool.clear();
      try {
        return await send();
      } finally {
        pool.clear();
      }
    }
    final response = await pool.read('$before/$path', send);
    if (!mounted || before != scope) throw StateError('Workspace changed');
    return response;
  }

  // Refresh the cached catalogue and the editor from one response.
  Future<void> refreshCatalog() async {
    if (!billing || page != 'Menu') {
      await load(page);
      return;
    }
    final ticket = ++generation, before = scope;
    dynamic menu;
    try {
      menu = await call('catalog');
    } finally {
      if (ticket == generation) loading = false;
    }
    if (!mounted || scope != before) return;
    change(() {
      state['menu'] = menu;
      if (ticket == generation) {
        records = menu;
        loading = false;
      }
    });
  }
}
