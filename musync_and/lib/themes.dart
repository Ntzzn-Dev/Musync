import 'package:flutter/material.dart';

// Cores compartilhadas: mesma função nos temas claro e escuro.
final brandAccent = Color.fromARGB(255, 243, 160, 34);
final brandInactiveTrackColor = Color.fromARGB(77, 243, 160, 34);
final brandInteractionOverlay = Color.fromARGB(51, 243, 160, 34);
final errorColor = Colors.red;
final successColor = Colors.green;
final sharedWhiteText = Colors.white;
final sharedTransparent = Colors.transparent;
final sharedInputHint = Colors.grey;
final sharedToggleLabel = Colors.grey.shade300;
final disabledText = Color.fromARGB(255, 179, 151, 109);

// Cores usadas pelo tema claro.
final lightSurface = Color.fromARGB(255, 242, 242, 242);
final lightCardSurface = Color.fromARGB(255, 255, 255, 255);
final lightPrimaryText = Color.fromARGB(255, 0, 0, 0);
final lightOnBrandAccent = Color.fromARGB(255, 0, 0, 0);
final lightSecondaryText = Color.fromARGB(255, 104, 104, 104);
final lightInputLabel = Color.fromARGB(255, 73, 69, 79);
final lightDisabledSurface = Color.fromARGB(255, 214, 214, 214);
final lightInputFill = Color.fromARGB(128, 228, 228, 228);
final lightInputBorder = Colors.grey.shade400;
final lightShadowColor = Color.fromARGB(255, 0, 0, 0);

// Cores usadas pelo tema escuro.
final darkSurface = Color.fromARGB(255, 38, 38, 39);
final darkCardSurface = Color.fromARGB(255, 31, 31, 33);
final darkOverlaySurface = Color.fromARGB(255, 23, 23, 24);
final darkNavigationSurface = Color.fromARGB(255, 13, 13, 14);
final darkShadowColor = Color.fromARGB(255, 8, 8, 10);
final darkPrimaryText = Color.fromARGB(255, 214, 214, 214);
final darkSecondaryText = Color.fromARGB(255, 160, 160, 160);
final darkBodyPrimaryText = Color.fromARGB(255, 238, 238, 238);
final darkBodySecondaryText = Color.fromARGB(255, 224, 224, 224);
final darkOnBrandAccent = Color.fromARGB(255, 38, 38, 39);
final darkInputLabel = Color.fromARGB(255, 242, 242, 242);
final darkDisabledSurface = Color.fromARGB(255, 83, 83, 83);
final darkInputFill = Color.fromARGB(128, 60, 60, 60);
final darkInputBorder = Color.fromARGB(255, 38, 38, 39);

ThemeData lighttheme() {
  return ThemeData(
    fontFamily: "Default-Medium",
    useMaterial3: true,
    colorScheme: ColorScheme.light(
      primary: brandAccent,
      onPrimary: lightOnBrandAccent,
      secondary: brandAccent,
      surface: lightCardSurface,
      surfaceContainerLowest: lightInputFill,
      primaryContainer: lightInputFill,
      onSurface: lightPrimaryText,
      onSurfaceVariant: lightSecondaryText,
      error: errorColor,
      tertiary: successColor,
    ),
    scaffoldBackgroundColor: lightSurface,
    appBarTheme: AppBarTheme(
      backgroundColor: lightInputFill,
      foregroundColor: brandAccent,
      surfaceTintColor: lightInputFill,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: darkOverlaySurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      contentTextStyle: TextStyle(
        color: sharedWhiteText,
        fontSize: 16,
        fontFamily: "Default-Medium",
      ),
      elevation: 10,
      behavior: SnackBarBehavior.fixed,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: lightSurface,
        foregroundColor: brandAccent,
      ),
    ),
    cardTheme: CardThemeData(
      color: lightCardSurface,
      surfaceTintColor: sharedTransparent,
    ),
    listTileTheme: ListTileThemeData(textColor: lightPrimaryText),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith<Color?>(
        (states) =>
            states.contains(WidgetState.selected) ? brandAccent : null,
      ),
      trackColor: WidgetStateProperty.resolveWith<Color?>(
        (states) => states.contains(WidgetState.selected)
            ? brandAccent.withValues(alpha: 0.4)
            : null,
      ),
      trackOutlineColor: WidgetStateProperty.all(brandAccent),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: lightSurface,
      textStyle: TextStyle(color: brandAccent, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: brandAccent,
      inactiveTrackColor: brandInactiveTrackColor,
      trackHeight: 4,
      thumbColor: brandAccent,
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 12),
      overlayColor: brandInteractionOverlay,
      overlayShape: RoundSliderOverlayShape(overlayRadius: 24),
      valueIndicatorColor: brandAccent,
      valueIndicatorTextStyle: TextStyle(
        color: sharedWhiteText,
        fontWeight: FontWeight.bold,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: lightSurface,
      titleTextStyle: ThemeData(
        useMaterial3: true,
      ).textTheme.titleLarge!.copyWith(color: lightPrimaryText),
    ),
    toggleButtonsTheme: ToggleButtonsThemeData(
      borderColor: brandAccent.withValues(alpha:0.5),
      selectedBorderColor: brandAccent,
      borderRadius: BorderRadius.circular(12),
      borderWidth: 2,
      color: sharedToggleLabel,
      selectedColor: lightOnBrandAccent,
      fillColor: brandAccent,
      hoverColor: brandAccent.withValues(alpha:0.2),
    ),
    textTheme: ThemeData.dark().textTheme.apply(
      bodyColor: lightPrimaryText,
      displayColor: lightPrimaryText,
    ),
    inputDecorationTheme: InputDecorationTheme(
      labelStyle: TextStyle(
        fontSize: 18,
        color: lightInputLabel,
        fontWeight: FontWeight.w900,
      ),
      floatingLabelStyle: TextStyle(
        color: brandAccent,
        fontSize: 20,
        fontWeight: FontWeight.w900,
      ),
      hintStyle: TextStyle(color: sharedInputHint),
      outlineBorder: BorderSide(color: errorColor),

      filled: true,
      fillColor: lightInputFill,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: lightInputBorder, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: brandAccent, width: 2.0),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: errorColor, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: errorColor, width: 2.0),
      ),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: lightInputFill,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: lightInputBorder, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: brandAccent, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: errorColor, width: 2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: errorColor, width: 2),
        ),
      ),
      textStyle: TextStyle(color: lightPrimaryText, fontSize: 16),
      menuStyle: MenuStyle(
        backgroundColor: WidgetStateProperty.all(
          lightSurface,
        ),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: brandAccent,
        side: BorderSide(color: brandAccent, width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      selectionColor: brandAccent.withAlpha(60),
      cursorColor: lightPrimaryText,
      selectionHandleColor: brandAccent,
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(
          lightSurface,
        ),
        surfaceTintColor: WidgetStatePropertyAll(
          sharedTransparent,
        ),
        shadowColor: WidgetStatePropertyAll(lightShadowColor),
        elevation: WidgetStatePropertyAll(3),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        ),
      ),
    ),
    focusColor: brandAccent,
    highlightColor: brandAccent,
    extensions: <ThemeExtension<dynamic>>[
      CustomColors(
        textForce: lightPrimaryText,
        subtextForce: lightSecondaryText,
        disabledText: disabledText,
        disabledBack: lightDisabledSurface,
        backgroundForce: lightSurface,
      ),
    ],
  );
}

ThemeData darktheme() {
  return ThemeData(
    fontFamily: "Default-Medium",
    useMaterial3: true,
    colorScheme: ColorScheme.dark(
      primary: brandAccent,
      onPrimary: darkOnBrandAccent,
      secondary: brandAccent,
      surface: darkSurface,
      surfaceContainerLowest: darkNavigationSurface,
      primaryContainer: darkOverlaySurface,
      onSurface: darkPrimaryText,
      onSurfaceVariant: darkSecondaryText,
      error: errorColor,
      tertiary: successColor,
    ),
    scaffoldBackgroundColor: darkOverlaySurface,
    appBarTheme: AppBarTheme(
      backgroundColor: darkNavigationSurface,
      foregroundColor: brandAccent,
      surfaceTintColor: darkOverlaySurface,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: darkOverlaySurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      contentTextStyle: TextStyle(
        color: sharedWhiteText,
        fontSize: 16,
        fontFamily: "Default-Thin",
      ),
      elevation: 10,
      behavior: SnackBarBehavior.fixed,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: darkSurface,
        foregroundColor: brandAccent,
      ),
    ),
    cardTheme: CardThemeData(
      color: darkCardSurface,
      surfaceTintColor: sharedTransparent,
    ),
    listTileTheme: ListTileThemeData(
      textColor: darkPrimaryText,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith<Color?>(
        (states) =>
            states.contains(WidgetState.selected) ? brandAccent : null,
      ),
      trackColor: WidgetStateProperty.resolveWith<Color?>(
        (states) => states.contains(WidgetState.selected)
            ? brandAccent.withValues(alpha: 0.4)
            : darkSurface,
      ),
      trackOutlineColor: WidgetStateProperty.all(brandAccent),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: darkOverlaySurface,
      textStyle: TextStyle(color: brandAccent, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: brandAccent,
      inactiveTrackColor: brandInactiveTrackColor,
      trackHeight: 4,
      thumbColor: brandAccent,
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 12),
      overlayColor: brandInteractionOverlay,
      overlayShape: RoundSliderOverlayShape(overlayRadius: 24),
      valueIndicatorColor: brandAccent,
      valueIndicatorTextStyle: TextStyle(
        color: darkOnBrandAccent,
        fontWeight: FontWeight.bold,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: darkSurface,
      titleTextStyle: ThemeData(
        useMaterial3: true,
      ).textTheme.titleLarge!.copyWith(color: sharedWhiteText),
    ),
    toggleButtonsTheme: ToggleButtonsThemeData(
      borderColor: brandAccent.withValues(alpha: 0.5),
      selectedBorderColor: brandAccent,
      borderRadius: BorderRadius.circular(12),
      borderWidth: 2,
      color: sharedToggleLabel,
      selectedColor: darkOnBrandAccent,
      fillColor: brandAccent,
      hoverColor: brandAccent.withValues(alpha:0.2),
    ),
    textTheme: TextTheme(
      titleMedium: TextStyle(color: sharedWhiteText),
      bodyLarge: TextStyle(color: darkBodyPrimaryText),
      bodyMedium: TextStyle(color: darkBodySecondaryText),
    ),
    inputDecorationTheme: InputDecorationTheme(
      labelStyle: TextStyle(
        fontSize: 18,
        color: darkInputLabel,
        fontWeight: FontWeight.w900,
      ),
      floatingLabelStyle: TextStyle(
        color: brandAccent,
        fontSize: 20,
        fontWeight: FontWeight.w900,
      ),
      hintStyle: TextStyle(color: sharedInputHint),
      outlineBorder: BorderSide(color: errorColor),

      filled: true,
      fillColor: darkInputFill,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: darkInputBorder, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: brandAccent, width: 2.0),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: errorColor, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: errorColor, width: 2.0),
      ),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkInputFill,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: darkInputBorder, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: brandAccent, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: errorColor, width: 2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: errorColor, width: 2),
        ),
      ),
      textStyle: TextStyle(color: darkPrimaryText, fontSize: 16),
      menuStyle: MenuStyle(
        backgroundColor: WidgetStateProperty.all(darkOverlaySurface),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: brandAccent,
        side: BorderSide(color: brandAccent, width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      selectionColor: brandAccent.withAlpha(60),
      cursorColor: darkPrimaryText,
      selectionHandleColor: brandAccent,
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(darkOverlaySurface),
        surfaceTintColor: WidgetStatePropertyAll(sharedTransparent),
        shadowColor: WidgetStatePropertyAll(darkShadowColor),
        elevation: WidgetStatePropertyAll(8),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    ),
    focusColor: brandAccent,
    highlightColor: brandAccent,
    extensions: <ThemeExtension<dynamic>>[
      CustomColors(
        textForce: darkPrimaryText,
        subtextForce: darkSecondaryText,
        disabledText: disabledText,
        disabledBack: darkDisabledSurface,
        backgroundForce: darkSurface,
      ),
    ],
  );
}

@immutable
class CustomColors extends ThemeExtension<CustomColors> {
  final Color textForce;
  final Color subtextForce;
  final Color disabledText;
  final Color disabledBack;
  final Color backgroundForce;

  const CustomColors({
    required this.textForce,
    required this.subtextForce,
    required this.disabledText,
    required this.disabledBack,
    required this.backgroundForce,
  });

  @override
  CustomColors copyWith({
    Color? textForce,
    Color? subtextForce,
    Color? disabledText,
    Color? disabledBack,
    Color? backgroundForce,
  }) {
    return CustomColors(
      textForce: textForce ?? this.textForce,
      subtextForce: subtextForce ?? this.subtextForce,
      disabledText: disabledText ?? this.disabledText,
      disabledBack: disabledBack ?? this.disabledBack,
      backgroundForce: backgroundForce ?? this.backgroundForce,
    );
  }

  @override
  CustomColors lerp(ThemeExtension<CustomColors>? other, double t) {
    if (other is! CustomColors) return this;
    return CustomColors(
      textForce: Color.lerp(textForce, other.textForce, t)!,
      subtextForce: Color.lerp(subtextForce, other.subtextForce, t)!,
      disabledText: Color.lerp(disabledText, other.disabledText, t)!,
      disabledBack: Color.lerp(disabledBack, other.disabledBack, t)!,
      backgroundForce: Color.lerp(backgroundForce, other.backgroundForce, t)!,
    );
  }
}
