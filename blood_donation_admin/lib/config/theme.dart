import 'package:flutter/material.dart';

/// Design C+ (DESIGN.md), app conventions: white cards with hairline edges and
/// 24 px corners, pill buttons, one coloured hero card per screen, crimson for
/// urgent blood. One family with the web console: the admin app uses its ink, the
/// donor app the same components in its own wine-red brand.
/// Admin app: the web console's ink look (the same staff use both).
/// Only the token values differ between the two apps' copies of this file.
class AppTheme {
  // ── C+ tokens ──
  static const Color ink = Color(0xFF111113);
  static const Color inkSecondary = Color(0xFF3F3F46);
  static const Color muted = Color(0xFF6B6B73);
  static const Color ground = Color(0xFFF7F7F5);
  static const Color card = Color(0xFFFFFFFF);
  static const Color sunken = Color(0xFFF1F1EF);
  static const Color hairline = Color(0x12111113); // 7 %
  static const Color hairlineStrong = Color(0x1F111113); // 12 %
  static const Color crimson = Color(0xFFC8173A);
  static const Color crimsonSoft = Color(0xFFFBF3F4);
  static const Color night = Color(0xFF111113);
  static const Color nightHairline = Color(0x17FFFFFF); // 9 %
  static const Color nightMuted = Color(0xFFA1A1A8);
  static const Color nightRose = Color(0xFFFF6B85);
  // Brand: the main action, active tab, selection, avatars.
  static const Color brand = Color(0xFF111113);
  static const Color brandPressed = Color(0xFF111113);
  static const Color brandSoft = Color(0xFFF1F1EF);
  // Hero card: a gradient from night to nightEnd with a soft glow.
  static const Color nightEnd = Color(0xFF1C1C1F);
  static const Color heroAccent = Color(0xFFFF6B85);
  static const Color heroGlow = Color(0x29FF6B85);
  static const Color ok = Color(0xFF16794A);
  static const Color wait = Color(0xFFA35A00);
  static const Color info = Color(0xFF2F5BD3);
  static const Color okOnNight = Color(0xFF5EDB97);
  static const Color waitOnNight = Color(0xFFF5B25C);
  static const Color infoOnNight = Color(0xFF8FB0FF);
  // Pale tints, only for calendar days and similar backgrounds.
  static const Color okSoft = Color(0xFFEEF6F1);
  static const Color waitSoft = Color(0xFFFBF4EA);

  // ── Older names, kept so every screen maps onto C+ ──
  /// The main action colour is the app's brand colour.
  static const Color primary = brand;
  static const Color primaryDark = brandPressed;
  static const Color accent = wait;
  static const Color surface = card;
  static const Color textPrimary = ink;
  static const Color textSecondary = muted;
  static const Color error = crimson;
  static const Color emergency = crimson;

  static const String fontFamily = 'Geist';

  static const double radiusCard = 24;
  static const double radiusInput = 16;
  static const double buttonHeight = 52;

  /// Card shadow: hairline plus a soft lift, never heavier.
  static const List<BoxShadow> cardShadow = [
    BoxShadow(color: Color(0x08111113), blurRadius: 1, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x0A111113), blurRadius: 16, offset: Offset(0, 4)),
  ];

  /// Floating things: tab bar, sheets, menus.
  static const List<BoxShadow> floatShadow = [
    BoxShadow(color: Color(0x0A111113), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x14111113), blurRadius: 28, offset: Offset(0, 10)),
  ];

  /// A white C+ card: 24 px corners, hairline edge, soft shadow.
  static BoxDecoration cardDecoration({double radius = radiusCard, Color color = card}) => BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: hairline),
        boxShadow: cardShadow,
      );

  static const _tabular = [FontFeature.tabularFigures()];

  static TextTheme get _textTheme => const TextTheme(
        // Display number 46 / 300 (hero date).
        displaySmall: TextStyle(fontSize: 46, fontWeight: FontWeight.w300, height: 1, letterSpacing: -2, color: ink, fontFeatures: _tabular),
        // Figures 40 / 300.
        headlineLarge: TextStyle(fontSize: 40, fontWeight: FontWeight.w300, height: 1, letterSpacing: -1.6, color: ink, fontFeatures: _tabular),
        headlineMedium: TextStyle(fontSize: 28, fontWeight: FontWeight.w500, height: 1.15, letterSpacing: -0.8, color: ink),
        // Screen title 20 / 500.
        headlineSmall: TextStyle(fontSize: 20, fontWeight: FontWeight.w500, height: 1.25, letterSpacing: -0.4, color: ink),
        titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w500, height: 1.25, letterSpacing: -0.4, color: ink),
        // Title 16 / 600 (card titles).
        titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.3, letterSpacing: -0.16, color: ink),
        titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.3, color: ink),
        bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w400, height: 1.55, letterSpacing: -0.08, color: ink),
        bodyMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w400, height: 1.45, color: inkSecondary),
        bodySmall: TextStyle(fontSize: 13, fontWeight: FontWeight.w400, height: 1.35, color: muted),
        // Caption 13 / 500 (labels, chips, form labels).
        labelLarge: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, letterSpacing: -0.1),
        labelMedium: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, height: 1.35, color: inkSecondary),
        labelSmall: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: muted),
      );

  static ThemeData get lightTheme {
    final pill = WidgetStateProperty.all<OutlinedBorder>(const StadiumBorder());
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(radiusInput),
      borderSide: const BorderSide(color: hairlineStrong),
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      colorScheme: const ColorScheme.light(
        primary: brand,
        onPrimary: card,
        primaryContainer: brandSoft,
        onPrimaryContainer: brandPressed,
        secondary: crimson,
        onSecondary: card,
        secondaryContainer: crimsonSoft,
        onSecondaryContainer: crimson,
        tertiary: info,
        surface: card,
        onSurface: ink,
        onSurfaceVariant: muted,
        surfaceContainerLowest: card,
        surfaceContainerLow: card,
        surfaceContainer: card,
        surfaceContainerHigh: card,
        surfaceContainerHighest: sunken,
        outline: hairlineStrong,
        outlineVariant: hairline,
        error: crimson,
        onError: card,
        errorContainer: crimsonSoft,
        onErrorContainer: crimson,
        surfaceTint: Colors.transparent,
        shadow: Color(0x1A111113),
      ),
      scaffoldBackgroundColor: ground,
      canvasColor: ground,
      textTheme: _textTheme,
      dividerTheme: const DividerThemeData(color: hairline, thickness: 1, space: 1),
      iconTheme: const IconThemeData(color: ink, size: 22),
      // App bars are the ground colour with ink text; never red.
      appBarTheme: const AppBarTheme(
        backgroundColor: ground,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 18,
        titleTextStyle: TextStyle(fontFamily: fontFamily, fontSize: 20, fontWeight: FontWeight.w500, letterSpacing: -0.4, color: ink),
      ),
      cardTheme: CardThemeData(
        color: card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
          side: const BorderSide(color: hairline),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: inkSecondary,
        contentPadding: EdgeInsets.symmetric(horizontal: 18),
        titleTextStyle: TextStyle(fontFamily: fontFamily, fontSize: 16, fontWeight: FontWeight.w500, color: ink),
        subtitleTextStyle: TextStyle(fontFamily: fontFamily, fontSize: 14, color: muted, height: 1.4),
      ),
      // Brand pill: the main action.
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) ? hairlineStrong : brand),
          foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) ? muted : card),
          overlayColor: WidgetStateProperty.all(const Color(0x14FFFFFF)),
          elevation: WidgetStateProperty.all(0),
          shape: pill,
          minimumSize: WidgetStateProperty.all(const Size(64, buttonHeight)),
          padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 24)),
          textStyle: WidgetStateProperty.all(const TextStyle(fontFamily: fontFamily, fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.1)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) ? hairlineStrong : brand),
          foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) ? muted : card),
          shape: pill,
          minimumSize: WidgetStateProperty.all(const Size(64, buttonHeight)),
          padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 24)),
          textStyle: WidgetStateProperty.all(const TextStyle(fontFamily: fontFamily, fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.1)),
        ),
      ),
      // Ghost: white with a hairline, for secondary actions.
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.all(card),
          foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) ? muted : ink),
          side: WidgetStateProperty.all(const BorderSide(color: hairlineStrong)),
          shape: pill,
          minimumSize: WidgetStateProperty.all(const Size(64, buttonHeight)),
          padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 22)),
          textStyle: WidgetStateProperty.all(const TextStyle(fontFamily: fontFamily, fontSize: 16, fontWeight: FontWeight.w500)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) ? muted : brand),
          shape: pill,
          textStyle: WidgetStateProperty.all(const TextStyle(fontFamily: fontFamily, fontSize: 15, fontWeight: FontWeight.w500)),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: ink)),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: brand,
        foregroundColor: card,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: StadiumBorder(),
        extendedTextStyle: TextStyle(fontFamily: fontFamily, fontSize: 15, fontWeight: FontWeight.w600),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        helperMaxLines: 2,
        errorMaxLines: 2,
        fillColor: card,
        border: inputBorder,
        enabledBorder: inputBorder,
        disabledBorder: inputBorder.copyWith(borderSide: const BorderSide(color: hairline)),
        focusedBorder: inputBorder.copyWith(borderSide: const BorderSide(color: brand, width: 2)),
        errorBorder: inputBorder.copyWith(borderSide: const BorderSide(color: crimson)),
        focusedErrorBorder: inputBorder.copyWith(borderSide: const BorderSide(color: crimson, width: 2)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        labelStyle: const TextStyle(color: muted, fontWeight: FontWeight.w400),
        floatingLabelStyle: const TextStyle(color: brand, fontWeight: FontWeight.w500),
        hintStyle: const TextStyle(color: muted),
        prefixIconColor: muted,
        suffixIconColor: muted,
        errorStyle: const TextStyle(color: crimson, fontSize: 13),
      ),
      chipTheme: const ChipThemeData(
        backgroundColor: card,
        selectedColor: brand,
        secondarySelectedColor: brand,
        disabledColor: sunken,
        labelStyle: TextStyle(fontFamily: fontFamily, fontSize: 13, fontWeight: FontWeight.w500, color: inkSecondary),
        secondaryLabelStyle: TextStyle(fontFamily: fontFamily, fontSize: 13, fontWeight: FontWeight.w500, color: card),
        checkmarkColor: card,
        side: BorderSide(color: hairlineStrong),
        shape: StadiumBorder(),
        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        showCheckmark: false,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? brandSoft : sunken),
          foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? brandPressed : muted),
          side: WidgetStateProperty.all(const BorderSide(color: hairline)),
          shape: WidgetStateProperty.all(RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusInput))),
          textStyle: WidgetStateProperty.all(const TextStyle(fontFamily: fontFamily, fontSize: 15, fontWeight: FontWeight.w500)),
        ),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: brand,
        unselectedLabelColor: muted,
        indicatorColor: brand,
        dividerColor: hairline,
        labelStyle: TextStyle(fontFamily: fontFamily, fontSize: 15, fontWeight: FontWeight.w600),
        unselectedLabelStyle: TextStyle(fontFamily: fontFamily, fontSize: 15, fontWeight: FontWeight.w500),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: brand, linearTrackColor: sunken, circularTrackColor: Colors.transparent),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? card : muted),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? brand : sunken),
        trackOutlineColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? brand : hairlineStrong),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? brand : Colors.transparent),
        checkColor: WidgetStateProperty.all(card),
        side: const BorderSide(color: hairlineStrong, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      radioTheme: RadioThemeData(fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? brand : muted)),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusCard)),
        titleTextStyle: const TextStyle(fontFamily: fontFamily, fontSize: 20, fontWeight: FontWeight.w500, letterSpacing: -0.4, color: ink),
        contentTextStyle: const TextStyle(fontFamily: fontFamily, fontSize: 15, height: 1.5, color: inkSecondary),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: hairlineStrong,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(radiusCard))),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: hairline)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
        contentTextStyle: const TextStyle(fontFamily: fontFamily, fontSize: 14, color: card),
        actionTextColor: brandSoft,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      badgeTheme: const BadgeThemeData(backgroundColor: crimson, textColor: card),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusCard)),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusCard)),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: card,
        selectedItemColor: brand,
        unselectedItemColor: muted,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
    );
  }
}
