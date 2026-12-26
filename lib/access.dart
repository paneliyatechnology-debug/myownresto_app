part of 'main.dart';

extension Access on StationState {
  Future<void> recheck() async {
    if (displayOnly ||
        !mounted ||
        checking ||
        (nextCheck?.isAfter(DateTime.now()) ?? false) ||
        !signed ||
        busy ||
        syncing ||
        state['online'] != true ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed)
      return;
    final session = _client;
    checking = true;
    try {
      final latest = await call('access');
      if (!mounted || _client != session) return;
      nextCheck = DateTime.now().add(const Duration(seconds: 30));
      final changed = !const DeepCollectionEquality().equals(
        user,
        latest['user'],
      );
      if (changed || latest['locked'] != state['locked']) {
        apply({...state, ...latest as RowData});
        if ((locked && !ownerBilling(user, page)) || !mayOpen(user, page)) {
          Navigator.of(context).popUntil((route) => route.isFirst);
          open(locked ? 'Settings' : landing, reset: true);
        }
      }
    } catch (e) {
      if (e is PlatformException && e.code == '401' && _client == session)
        failed(e);
    } finally {
      checking = false;
    }
  }
}
