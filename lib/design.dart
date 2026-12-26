part of 'main.dart';

const gold = Color(0xffd4af37),
    night = Color(0xff071e17),
    soot = Color(0xff101713);
const lift = BoxShadow(
  color: Color(0x10000000),
  blurRadius: 16,
  offset: Offset(0, 4),
);
Duration motion(BuildContext context, [int ms = 250]) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: ms);
const ink = Color(0xff064b32),
    paper = Color(0xfff2f2f7),
    sidePaper = Color(0xffeceef2),
    apricot = Color(0xfff5d78e),
    surface = Color(0xffffffff),
    mint = Color(0xffddf3d2),
    rust = Color(0xffb3420b),
    jade = Color(0xff287a50),
    muted = Color(0xff636871),
    edge = Color(0xffe3e5ea),
    darkBg = Color(0xff0b1512),
    darkSurface = Color(0xff13221d),
    darkSurfaceAlt = Color(0xff1a2e27),
    darkEdge = Color(0xff254137),
    darkText = Color(0xffeaf2ee),
    darkMuted = Color(0xff9bb3a8);

ThemeData stationTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: ink,
    primary: ink,
    secondary: gold,
    onSecondary: soot,
    primaryContainer: mint,
    onPrimaryContainer: ink,
    secondaryContainer: sidePaper,
    onSecondaryContainer: ink,
    surfaceContainerHighest: sidePaper,
    surface: Colors.white,
    onSurface: ink,
    onSurfaceVariant: muted,
    outlineVariant: edge,
  );
  final base = ThemeData(
    fontFamily: "Manrope",
    useMaterial3: true,
    colorScheme: scheme,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  OutlineInputBorder border(Color c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: c),
  );
  return base.copyWith(
    scaffoldBackgroundColor: paper,
    textTheme: base.textTheme
        .apply(bodyColor: soot, displayColor: soot)
        .copyWith(
          bodyMedium: base.textTheme.bodyMedium?.copyWith(
            fontSize: 13,
            color: soot,
          ),
          bodyLarge: base.textTheme.bodyLarge?.copyWith(
            fontSize: 14,
            color: soot,
          ),
          titleMedium: base.textTheme.titleMedium?.copyWith(
            fontSize: 14,
            color: soot,
          ),
          titleLarge: base.textTheme.titleLarge?.copyWith(
            fontSize: 20,
            color: soot,
          ),
        ),
    expansionTileTheme: const ExpansionTileThemeData(
      shape: Border(),
      collapsedShape: Border(),
      tilePadding: EdgeInsets.symmetric(horizontal: 10),
    ),
    listTileTheme: const ListTileThemeData(
      minTileHeight: 44,
      minVerticalPadding: 4,
      horizontalTitleGap: 10,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: paper,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    navigationBarTheme: NavigationBarThemeData(
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? ink : muted,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      prefixIconColor: jade,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: border(edge),
      enabledBorder: border(edge),
      focusedBorder: border(jade),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: muted,
        selectedBackgroundColor: ink,
        selectedForegroundColor: Colors.white,
        side: const BorderSide(color: edge),
        shape: shape,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ink,
        foregroundColor: Colors.white,
        minimumSize: const Size(44, 38),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: shape,
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        side: const BorderSide(color: edge),
        minimumSize: const Size(44, 38),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: shape,
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size(36, 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        shape: shape,
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
    ),
    dividerTheme: const DividerThemeData(color: edge, space: 16),
    chipTheme: base.chipTheme.copyWith(
      selectedColor: mint,
      side: const BorderSide(color: edge),
    ),
  );
}

ThemeData stationDarkTheme() {
  final scheme = ColorScheme.fromSeed(
    brightness: Brightness.dark,
    seedColor: jade,
    primary: apricot,
    onPrimary: night,
    secondary: jade,
    onSecondary: Colors.white,
    primaryContainer: darkSurfaceAlt,
    onPrimaryContainer: darkText,
    secondaryContainer: darkSurfaceAlt,
    onSecondaryContainer: darkText,
    surfaceContainerHighest: darkSurfaceAlt,
    surface: darkSurface,
    onSurface: darkText,
    onSurfaceVariant: darkMuted,
    outlineVariant: darkEdge,
  );
  final base = ThemeData(
    brightness: Brightness.dark,
    fontFamily: "Manrope",
    useMaterial3: true,
    colorScheme: scheme,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  OutlineInputBorder border(Color c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: c),
  );
  return base.copyWith(
    scaffoldBackgroundColor: darkBg,
    cardColor: darkSurface,
    canvasColor: darkSurface,
    textTheme: base.textTheme
        .apply(bodyColor: darkText, displayColor: darkText)
        .copyWith(
          bodyMedium: base.textTheme.bodyMedium?.copyWith(
            fontSize: 13,
            color: darkText,
          ),
          bodyLarge: base.textTheme.bodyLarge?.copyWith(
            fontSize: 14,
            color: darkText,
          ),
          titleMedium: base.textTheme.titleMedium?.copyWith(
            fontSize: 14,
            color: darkText,
          ),
          titleLarge: base.textTheme.titleLarge?.copyWith(
            fontSize: 20,
            color: darkText,
          ),
        ),
    expansionTileTheme: const ExpansionTileThemeData(
      shape: Border(),
      collapsedShape: Border(),
      iconColor: darkMuted,
      collapsedIconColor: darkMuted,
      textColor: darkText,
      collapsedTextColor: darkText,
      tilePadding: EdgeInsets.symmetric(horizontal: 10),
    ),
    listTileTheme: const ListTileThemeData(
      minTileHeight: 44,
      minVerticalPadding: 4,
      horizontalTitleGap: 10,
      textColor: darkText,
      iconColor: darkMuted,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: darkBg,
      foregroundColor: darkText,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: darkSurface,
      indicatorColor: apricot,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? apricot : darkMuted,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: darkSurface,
      prefixIconColor: apricot,
      hintStyle: const TextStyle(color: darkMuted),
      labelStyle: const TextStyle(color: darkMuted),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: border(darkEdge),
      enabledBorder: border(darkEdge),
      focusedBorder: border(apricot),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: darkSurface,
        foregroundColor: darkMuted,
        selectedBackgroundColor: apricot,
        selectedForegroundColor: night,
        side: const BorderSide(color: darkEdge),
        shape: shape,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: apricot,
        foregroundColor: night,
        minimumSize: const Size(44, 38),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: shape,
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: darkText,
        side: const BorderSide(color: darkEdge),
        minimumSize: const Size(44, 38),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: shape,
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: apricot,
        minimumSize: const Size(36, 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        shape: shape,
        textStyle: base.textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: darkSurface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: darkText,
      ),
      contentTextStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 13.5,
        color: darkMuted,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: darkEdge),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: darkSurface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: darkSurfaceAlt,
      textStyle: const TextStyle(color: darkText, fontFamily: 'Manrope'),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: darkEdge),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: darkSurfaceAlt,
      contentTextStyle: TextStyle(color: darkText, fontFamily: 'Manrope'),
    ),
    dividerTheme: const DividerThemeData(color: darkEdge, space: 16),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: darkSurface,
      selectedColor: apricot,
      labelStyle: const TextStyle(color: darkText),
      side: const BorderSide(color: darkEdge),
    ),
  );
}

class Spotlight extends StatelessWidget {
  final String caption, title, subtitle;
  final IconData icon;
  const Spotlight(
    this.caption,
    this.title,
    this.subtitle, {
    this.icon = Icons.insights_rounded,
    super.key,
  });
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(
      color: ink,
      borderRadius: BorderRadius.circular(22),
    ),
    child: Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: apricot,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(icon, color: ink, size: 28),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                caption.toUpperCase(),
                style: const TextStyle(
                  color: apricot,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              if (subtitle.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    subtitle,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

extension StationDesign on StationState {
  Widget signInScreen() => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= 720 && box.maxHeight >= 330;
      final art = Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/counter.webp', fit: BoxFit.cover),
          Positioned(
            left: 18,
            top: 18,
            child: Container(
              padding: const EdgeInsets.fromLTRB(7, 6, 16, 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(40),
              ),
              child: Row(
                children: [
                  Image.asset('assets/logo.png', width: 33),
                  const SizedBox(width: 8),
                  heading('MyOwnResto'),
                ],
              ),
            ),
          ),
        ],
      );
      final form = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'STAFF ACCESS',
            style: TextStyle(
              color: rust,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Welcome back',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              letterSpacing: -1.3,
              fontSize: 29,
              height: 1.16,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Sign in to your restaurant workspace.',
            style: TextStyle(color: muted),
          ),
          const SizedBox(height: 26),
          TextField(
            controller: phone,
            textInputAction: TextInputAction.next,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.username],
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Email or mobile number',
              helperText: 'Indian mobile numbers work without +91',
              prefixIcon: Icon(Icons.person_outline),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: pin,
            obscureText: !showPin,
            keyboardType: TextInputType.number,
            onSubmitted: (_) => signIn(),
            decoration: InputDecoration(
              suffixIcon: IconButton(
                tooltip: showPin ? 'Hide PIN' : 'Show PIN',
                onPressed: () => change(() => showPin = !showPin),
                icon: Icon(
                  showPin
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ),
              labelText: 'Staff PIN',
              prefixIcon: Icon(Icons.lock_outline),
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(48, 54)),
            onPressed: busy ? null : signIn,
            label: const Text('Sign in'),
            icon: const Icon(Icons.arrow_forward_rounded),
            iconAlignment: IconAlignment.end,
          ),
        ],
      );
      if (wide)
        return Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(32),
                  child: art,
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(36),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 410),
                    child: block([form]),
                  ),
                ),
              ),
            ),
          ],
        );
      final height = (box.maxWidth * .78).clamp(165.0, 360.0);
      return ListView(
        children: [
          Stack(
            children: [
              SizedBox(height: height, child: art),
              Container(
                margin: EdgeInsets.only(top: height - 30),
                padding: const EdgeInsets.fromLTRB(24, 30, 24, 32),
                decoration: BoxDecoration(
                  color: nightView ? darkBg : paper,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(32),
                  ),
                ),
                child: form,
              ),
            ],
          ),
        ],
      );
    },
  );
  Widget setting(IconData icon, String title, VoidCallback tap) {
    final exit = icon == Icons.logout;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: exit
            ? (nightView ? const Color(0xff3f1d1d) : const Color(0xffffe5dd))
            : (nightView ? darkSurfaceAlt : mint),
        child: Icon(
          icon,
          size: 20,
          color: exit
              ? (nightView ? const Color(0xffff8a80) : rust)
              : (nightView ? apricot : ink),
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: exit ? (nightView ? const Color(0xffff8a80) : rust) : labelInk,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      trailing: exit
          ? null
          : Icon(Icons.chevron_right, size: 19, color: captionInk),
      onTap: busy ? null : tap,
    );
  }
}
