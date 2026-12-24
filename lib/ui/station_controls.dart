part of '../main.dart';

extension StationControls on StationState {
  Future<T?> pick<T>(String title, Map<T, String> values) =>
      showModalBottomSheet<T>(
        context: context,
        useSafeArea: true,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(title: heading(title)),
              for (final v in values.entries)
                ListTile(
                  title: Text(v.value),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(c, v.key),
                ),
            ],
          ),
        ),
      );
  Future<bool> confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      ) ??
      false;
  Widget heading(String s) => Text(
    s,
    style: TextStyle(
      fontSize: 17,
      letterSpacing: -.5,
      fontWeight: FontWeight.w700,
      color: accentInk,
    ),
  );
  Widget block(List<Widget> children, {Color color = Colors.white}) =>
      Container(
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color == Colors.white
              ? panel
              : (nightView && color == mint ? darkSurfaceAlt : color),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: lineColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(nightView ? 50 : 12),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: children,
          ),
        ),
      );
  Widget action(
    String label,
    VoidCallback fn, {
    bool light = false,
    bool compact = false,
    IconData? icon,
  }) {
    final style = FilledButton.styleFrom(
      backgroundColor: light
          ? subPanel
          : (nightView ? apricot : ink),
      foregroundColor: light
          ? labelInk
          : (nightView ? night : Colors.white),
      side: light ? BorderSide(color: lineColor) : null,
      minimumSize: Size(compact ? 0 : 44, compact ? 34 : 40),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 14,
        vertical: compact ? 6 : 8,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(compact ? 9 : 10),
      ),
      textStyle: TextStyle(
        fontFamily: 'Manrope',
        fontSize: compact ? 12 : 13,
        fontWeight: FontWeight.w700,
      ),
    );
    final text = Text(
      label,
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 2 : 3),
      child: icon != null
          ? FilledButton.icon(
              style: style,
              onPressed: busy ? null : fn,
              icon: Icon(icon, size: compact ? 15 : 17),
              label: text,
            )
          : FilledButton(style: style, onPressed: busy ? null : fn, child: text),
    );
  }
}
