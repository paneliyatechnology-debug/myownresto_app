part of '../../main.dart';

extension TicketNotification on StationState {
  Future<void> _consumeTicket() async {
    final client = _client;
    try {
      final tap = await client.call('consumeTicket');
      final id = tap is RowData ? tap['id'] : null;
      if (!mounted ||
          client != _client ||
          !signed ||
          locked ||
          id is! String ||
          !RegExp(r'^[a-fA-F0-9]{8}(-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}$')
              .hasMatch(id))
        return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => ReadyTicketSheet(client: client, id: id),
      );
    } on PlatformException catch (e) {
      if (mounted && client == _client) failed(e);
    }
  }
}

class ReadyTicketSheet extends StatefulWidget {
  const ReadyTicketSheet({super.key, required this.client, required this.id});
  final PosClient client;
  final String id;
  @override
  State<ReadyTicketSheet> createState() => _ReadyTicketSheetState();
}

class _ReadyTicketSheetState extends State<ReadyTicketSheet> {
  RowData? ticket;
  String? error;
  bool saving = false;
  String get path => 'waiter/tickets/${widget.id}';

  @override
  void initState() {
    super.initState();
    loadTicket();
  }

  Future<void> loadTicket() async {
    try {
      final result = await widget.client.api(path);
      if (result is! RowData || result['id'] != widget.id)
        throw StateError('Ticket unavailable');
      if (mounted) setState(() => ticket = result);
    } catch (e) {
      if (mounted)
        setState(
          () => error = e is PlatformException
              ? e.message ?? 'Ticket unavailable'
              : 'Ticket unavailable',
        );
    }
  }

  Future<void> serve() async {
    if (saving || ticket?['status'] != 'ready') return;
    setState(() => saving = true);
    try {
      final response = await widget.client.api(
        '$path/served',
        method: 'PATCH',
        body: {},
      );
      if (response['id'] != widget.id || response['status'] != 'served')
        throw StateError('Check ticket');
      if (mounted) setState(() => ticket = {...ticket!, 'status': 'served'});
    } catch (_) {
      if (mounted)
        setState(() {
          ticket = null;
          error = 'Could not confirm service. Reload the ticket to check its current status.';
        });
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ticket;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (error != null) ...[
              Text(error!),
              OutlinedButton(
                onPressed: () {
                  setState(() => error = null);
                  loadTicket();
                },
                child: const Text('Reload ticket'),
              ),
            ] else if (t == null)
              const Center(child: CircularProgressIndicator())
            else ...[
              Text(
                '${t["tableCode"] ?? t["tableName"] ?? pretty(t["orderType"])} · ${t["kotNumber"]}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                '${t["orderNumber"]} · ${pretty(t["kitchenStation"])} · ${pretty(t["status"])}',
              ),
              const Divider(height: 28),
              for (final item in rows(t['items']))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: Text('${item["quantity"]} ×'),
                  title: Text(
                    [
                      item['itemName'],
                      item['variantName'],
                    ].whereType<String>().join(' '),
                  ),
                  subtitle: item['notes'] == null ? null : Text(item['notes']),
                ),
              const SizedBox(height: 12),
              if (t['status'] == 'ready')
                FilledButton.icon(
                  onPressed: saving ? null : serve,
                  icon: const Icon(Icons.done_all),
                  label: Text(saving ? 'Saving…' : 'Mark served'),
                )
              else
                Text(
                  t['status'] == 'served'
                      ? 'Already served'
                      : 'This ticket is no longer ready.',
                ),
            ],
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }
}
