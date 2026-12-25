part of 'main.dart';

extension StationRequests on StationState {
  Future<void> load(String name, {bool poll = false}) async {
    if (!mayOpen(user, name) ||
        page != name ||
        (locked && !ownerBilling(user, name)))
      return;
    final ticket = ++generation;
    final session = _client;
    bool stale() =>
        !mounted ||
        ticket != generation ||
        session != _client ||
        page != name ||
        !mayOpen(user, name) ||
        (locked && !ownerBilling(user, name));
    loading = true;
    try {
      final result = name == 'Sync'
          ? rows(await call('history'))
          : await RecordsRepository(api: session.api, call: session.call).fetch(
              name,
              user: user,
              state: state,
              fullHistory: fullHistory,
              stale: stale,
            );
      if (stale()) return;
      if (poll &&
          error.isEmpty &&
          const DeepCollectionEquality().equals(records, result)) {
        quietPolls = (quietPolls + 1).clamp(0, 2);
        return;
      }
      quietPolls = 0;
      change(() {
        if (name == 'Menu' && billing) state['menu'] = result;
        if (name == 'Tables') state['tables'] = result;
        records = result;
        error = '';
      });
    } catch (e) {
      if (!stale()) {
        if (poll) quietPolls = (quietPolls + 1).clamp(0, 2);
        failed(e);
      }
    } finally {
      if (ticket == generation) loading = false;
    }
  }

  Future<void> mutate(
    String path,
    RowData payload, {
    String method = 'POST',
    String? key,
  }) => guard(() async {
    if (!mayOpen(user, page) || (locked && !ownerBilling(user, page))) return;
    final result = await api(path, method: method, body: payload, key: key);
    if (!mounted) return;
    if (path.startsWith('menu/items/') &&
        path.endsWith('/availability') &&
        result is RowData &&
        result['id'] != null &&
        result['isAvailable'] is bool) {
      _applyAvailability({
        result['id'] as String,
      }, result['isAvailable'] as bool);
    } else if (path == 'menu/items/bulk' &&
        const {'enable', 'disable'}.contains(payload['action'])) {
      _applyAvailability(
        Set<String>.from(payload['itemIds']),
        payload['action'] == 'enable',
      );
    } else if (path.startsWith('menu/')) {
      await refreshCatalog();
    } else {
      await load(page);
    }
    toast('Saved');
    if (path == 'menu/items' &&
        result is Map &&
        result['item'] is Map &&
        mounted &&
        page == 'Menu' &&
        mayOpen(user, 'Recipes')) {
      await reviewDishRecipe(RowData.from(result['item']));
    }
  });

  void _applyAvailability(Set<String> ids, bool enabled) {
    List<RowData> update(List<RowData> menu) => [
      for (final item in menu)
        if (ids.contains(item['id']))
          {...item, 'isAvailable': enabled}
        else
          item,
    ];
    change(() {
      if (billing) state['menu'] = update(rows(state['menu']));
      if (page == 'Menu' && records != null) records = update(currentRows);
    });
  }

  // Refresh the cached catalogue and the editor from one response.
  Future<void> refreshCatalog() async {
    if (!billing || page != 'Menu') {
      await load(page);
      return;
    }
    final ticket = ++generation, session = _client;
    dynamic menu;
    try {
      menu = await call('catalog');
    } finally {
      if (ticket == generation) loading = false;
    }
    if (!mounted || _client != session) return;
    change(() {
      state['menu'] = menu;
      if (ticket == generation) {
        records = rows(menu);
        loading = false;
      }
    });
  }

  /// Loads the current outlet's business type (`dine_in`, `shop`, `cafe`, etc.)
  /// once per session when `saas/access` does not include `outletType`.
  Future<void> loadOutletType() async {
    if (outletTypeLoaded || !signed || state['online'] == false) return;
    outletTypeLoaded = true;
    final session = _client;
    final outletId = user['outletId'];
    try {
      final list = rows(await session.api('outlets'));
      if (!mounted || session != _client) return;
      final current = list.firstWhereOrNull((o) => o['id'] == outletId);
      final type = current?['outletType']?.toString();
      final overrides = current?['settingsOverrides'] is RowData
          ? current!['settingsOverrides'] as RowData
          : null;
      if (type == null || type.isEmpty) return;
      change(() {
        outletTypeOverride = type;
        outletSettingsOverride = overrides;
        if (cart.isEmpty && !business.modes.contains(mode)) {
          setService(defaultMode);
        } else if (cart.isEmpty && type == 'cloud_kitchen') {
          setService(defaultMode);
        }
      });
    } catch (_) {
      // Keep default restaurant profile when outlets endpoint is unavailable.
    }
  }
}
