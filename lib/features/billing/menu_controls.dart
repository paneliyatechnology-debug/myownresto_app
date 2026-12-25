part of '../../main.dart';

class _BillBar extends StatelessWidget {
  const _BillBar({
    required this.count,
    required this.amount,
    required this.onTap,
  });
  final int count, amount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xff073e31),
    borderRadius: BorderRadius.circular(18),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        child: Row(
          children: [
            const Icon(Icons.shopping_bag_outlined, size: 23, color: apricot),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$count ${count == 1 ? 'item' : 'items'}',
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.white70,
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      money(amount),
                      style: const TextStyle(
                        fontSize: 18,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              fit: FlexFit.tight,
              child: Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: apricot,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Review bill',
                          style: TextStyle(
                            color: night,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        SizedBox(width: 8),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 18,
                          color: night,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _MenuFilters extends StatelessWidget {
  const _MenuFilters({
    required this.options,
    required this.current,
    required this.count,
    required this.total,
    required this.onChange,
  });
  final Iterable<String> options;
  final String current;
  final int count, total;
  final ValueChanged<String> onChange;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 50,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final key in options)
            Semantics(
              selected: key == current,
              button: true,
              child: InkWell(
                onTap: () => onChange(key),
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(
                  duration: motion(context, 160),
                  alignment: Alignment.center,
                  margin: const EdgeInsets.only(right: 16, bottom: 6, top: 4),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        width: 2.5,
                        color: key == current
                            ? colors.primary
                            : Colors.transparent,
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (key == 'Favourites')
                        Icon(
                          Icons.favorite_border_rounded,
                          size: 17,
                          color: colors.primary,
                        ),
                      Text(
                        key.replaceFirst('• ', ''),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: key == current
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: key == current
                              ? colors.primary
                              : colors.onSurfaceVariant,
                        ),
                      ),
                      if (key == 'All dishes' || key == 'In bill')
                        Container(
                          margin: const EdgeInsets.only(left: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: key == current
                                ? colors.primary
                                : colors.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${key == 'In bill' ? count : total}',
                            style: TextStyle(
                              color: key == current
                                  ? colors.onPrimary
                                  : colors.onSurfaceVariant,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
