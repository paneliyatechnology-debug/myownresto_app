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
  final Widget? image;
  final VoidCallback increment, decrement, pin;
  final bool pinned, veg;
  @override
  Widget build(BuildContext context) {
    final selected = count > 0;
    final scheme = Theme.of(context).colorScheme;
    final accent = scheme.primary;
    final dietColor = veg ? jade : rust;
    final controls = Row(
      children: [
        Container(
          margin: const EdgeInsets.only(left: 11),
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: dietColor, width: 1.4),
          ),
          child: Icon(
            Icons.circle,
            color: dietColor,
            size: 8,
            semanticLabel: veg ? 'Vegetarian' : 'Check dietary type',
          ),
        ),
        const Spacer(),
        IconButton(
          tooltip: pinned ? 'Remove favourite' : 'Favourite',
          onPressed: pin,
          icon: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: image == null
                  ? Colors.transparent
                  : Colors.black.withAlpha(140),
            ),
            child: Icon(
              pinned ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              size: 18,
              color: pinned
                  ? const Color(0xffe85c45)
                  : image != null
                  ? Colors.white
                  : scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
    Widget step(bool plus) => IconButton(
      tooltip: plus ? 'Add one' : 'Remove one',
      style: IconButton.styleFrom(
        minimumSize: const Size.square(36),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: plus ? increment : decrement,
      icon: Icon(
        plus ? Icons.add_rounded : Icons.remove_rounded,
        size: 20,
        color: selected ? scheme.onPrimary : accent,
      ),
    );
    return Material(
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(
          color: selected ? accent : scheme.outlineVariant,
          width: selected ? 1.6 : 0.8,
        ),
      ),
      child: InkWell(
        onTap: increment,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (image != null)
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    image!,
                    Align(alignment: Alignment.topCenter, child: controls),
                  ],
                ),
              )
            else
              controls,
            Padding(
              padding: EdgeInsets.fromLTRB(11, image != null ? 8 : 0, 10, 0),
              child: Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 14,
                  height: 1.16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.3,
                ),
              ),
            ),
            if (image == null) const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(11, 4, 7, 7),
              child: Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        amount,
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 3),
                  Flexible(
                    flex: selected ? 2 : 1,
                    fit: FlexFit.tight,
                    child: FittedBox(
                      alignment: Alignment.centerRight,
                      fit: BoxFit.scaleDown,
                      child: AnimatedContainer(
                        duration: motion(context, 155),
                        decoration: BoxDecoration(
                          color: selected ? accent : scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (selected) ...[
                              step(false),
                              Text(
                                '$count',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: scheme.onPrimary,
                                ),
                              ),
                            ],
                            step(true),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
