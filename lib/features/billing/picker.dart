part of '../../main.dart';

// Device preferences only. Scope includes tenant, outlet and staff member.
class DishPins extends AsyncNotifier<Set<String>> {
  DishPins(this.scope);
  final String scope;
  String get key => 'pinned-dishes:$scope';
  @override
  Future<Set<String>> build() async {
    try {
      return (await SharedPreferencesAsync().getStringList(key) ?? []).toSet();
    } on MissingPluginException {
      return {};
    }
  }

  bool saving = false;
  Future<void> toggle(String id) async {
    if (state.isLoading || saving) return;
    saving = true;
    final previous = state.value ?? <String>{};
    final updated = {...previous};
    if (!updated.add(id)) updated.remove(id);
    state = AsyncData(updated);
    state = await AsyncValue.guard(() async {
      await SharedPreferencesAsync().setStringList(key, updated.toList());
      return updated;
    });
    saving = false;
    if (state.hasError) state = AsyncData(previous);
  }
}

final dishPins = AsyncNotifierProvider.family<DishPins, Set<String>, String>(
  DishPins.new,
);

class ScanDish extends StatefulWidget {
  const ScanDish({super.key});
  @override
  State<ScanDish> createState() => _ScanDishState();
}

class _ScanDishState extends State<ScanDish> {
  bool done = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scan dish barcode')),
    body: MobileScanner(
      errorBuilder: (_, _) => const Center(
        child: Text(
          'Camera unavailable. Go back and type the barcode in Search.',
          textAlign: TextAlign.center,
        ),
      ),
      onDetect: (capture) {
        final value = capture.barcodes.firstOrNull?.rawValue;
        if (done || value == null || value.isEmpty || !mounted) return;
        done = true;
        context.pop(value);
      },
    ),
  );
}

class DishCard extends StatelessWidget {
  const DishCard({
    super.key,
    required this.name,
    required this.amount,
    required this.image,
    required this.count,
    required this.increment,
    required this.decrement,
    required this.pin,
    required this.pinned,
    required this.veg,
  });
  final String name, amount;
  final int count;
  final Widget image;
  final VoidCallback increment, decrement, pin;
  final bool pinned, veg;
  @override
  Widget build(BuildContext context) {
    final active = count > 0;
    return AnimatedContainer(
      duration: motion(context, 120),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: night,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [lift],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          image,
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x55000000),
                  Color(0x11000000),
                  Color(0xdf060d09),
                  Color(0xff060d09),
                ],
                stops: [0, .25, .71, 1],
              ),
            ),
          ),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: increment,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 8, 54),
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 10,
            left: 10,
            child: IgnorePointer(
              child: AnimatedSwitcher(
                duration: motion(context),
                child: Icon(
                  active
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_checked,
                  key: ValueKey(active),
                  semanticLabel: active
                      ? 'Selected'
                      : veg
                      ? 'Vegetarian'
                      : 'Check dietary type',
                  color: active
                      ? mint
                      : veg
                      ? const Color(0xffa8ee90)
                      : apricot,
                  size: active ? 24 : 17,
                  shadows: const [Shadow(blurRadius: 6)],
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: IconButton(
              tooltip: pinned ? 'Remove favourite' : 'Favourite',
              onPressed: pin,
              icon: Icon(
                pinned ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: pinned ? apricot : Colors.white,
                shadows: const [Shadow(blurRadius: 8)],
              ),
            ),
          ),
          Positioned(
            left: 10,
            right: 5,
            bottom: 3,
            child: Row(
              children: [
                Expanded(
                  child: IgnorePointer(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        amount,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ),
                if (active)
                  IconButton(
                    tooltip: 'Remove one',
                    onPressed: decrement,
                    icon: const Icon(Icons.remove_rounded, color: Colors.white),
                  ),
                if (active)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '$count',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                IconButton(
                  tooltip: 'Add one',
                  onPressed: increment,
                  icon: Container(
                    width: 36,
                    height: 32,
                    decoration: BoxDecoration(
                      color: active ? ink : mint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.add_rounded,
                      color: active ? Colors.white : night,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (active)
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: gold, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
