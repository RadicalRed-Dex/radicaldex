import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Colors and theme of the app (dark theme, Nunito font).
class CustomThemeData {
  /// The app theme.
  static final ThemeData data = _data();

  /// Grey used for muted text on light surfaces.
  static const Color greyColor = Color(0xff595959);

  /// Border of tiles and cards on dark surfaces.
  static const Color tileBorderColor = Color(0xff3b3b3b);

  /// Background of selected segmented controls.
  static const Color selectedControlColor = Color(0xff4b4b4b);

  /// Light grey used for secondary text on dark surfaces.
  static const Color darkWhiteColor = Color(0xffababab);

  /// Main text color on dark surfaces.
  static const Color whiteColor = Color(0xffd3d3d3);

  /// App background color.
  static const Color blackColor = Color(0xff212121);

  /// Background one step lighter than [blackColor].
  static const Color blackColorShade1 = Color(0xff2c2c2c);

  /// Background two steps lighter than [blackColor].
  static const Color blackColorShade2 = Color(0xff353535);

  /// Background three steps lighter than [blackColor].
  static const Color blackColorShade3 = Color(0xff3e3e3e);

  /// Outline of controls.
  static const Color controlOutlineColor = Color(0xff767676);

  /// Accent color of progression (level cap) markers.
  static const Color progressionColor = Color(0xffB56F70);

  /// Text color of progression markers.
  static const Color progressionTextColor = Color(0xffCF9192);

  /// Badge color of common encounters.
  static const Color encounterGreen = Color(0xff67B878);

  /// Badge color of frequent encounters.
  static const Color encounterLightGreen = Color(0xffA5C466);

  /// Badge color of uncommon encounters.
  static const Color encounterYellow = Color(0xffE0CB58);

  /// Badge color of rare encounters.
  static const Color encounterOrange = Color(0xffDB9451);

  /// Red used for warnings and status effects.
  static const Color encounterRed = Color(0xffC66B68);

  /// Badge color of very rare encounters.
  static const Color encounterRateRed = Color(0xffCA706D);

  /// Returns black or white, whichever contrasts most with [background].
  ///
  /// The two contrast ratios against pure black and white cross at L = 0.179.
  static Color foregroundOnTint(Color background) =>
      background.computeLuminance() >= 0.179 ? Colors.black : Colors.white;

  /// [theme] with light text and controls on the dark background, for
  /// the settings and the save page.
  static ThemeData darkControls(ThemeData theme) => theme.copyWith(
    colorScheme: theme.colorScheme.copyWith(
      brightness: Brightness.dark,
      surface: blackColor,
      onSurface: whiteColor,
      onSurfaceVariant: darkWhiteColor,
      primary: whiteColor,
      onPrimary: blackColor,
      secondaryContainer: selectedControlColor,
      onSecondaryContainer: whiteColor,
      surfaceContainerHighest: blackColorShade3,
      outline: darkWhiteColor,
    ),
    textTheme: theme.textTheme.apply(
      bodyColor: whiteColor,
      displayColor: whiteColor,
    ),
    iconTheme: theme.iconTheme.copyWith(color: whiteColor),
    disabledColor: greyColor,
    canvasColor: blackColorShade2,
    cardTheme: theme.cardTheme.copyWith(color: blackColorShade2),
    chipTheme: theme.chipTheme.copyWith(
      backgroundColor: blackColorShade2,
      selectedColor: selectedControlColor,
      checkmarkColor: whiteColor,
      side: BorderSide(color: blackColorShade3),
      labelStyle: TextStyle(color: whiteColor),
    ),
  );

  static ThemeData _data() {
    const String fontFamily = 'Nunito';

    return ThemeData(
      fontFamily: fontFamily,
      splashFactory: NoSplash.splashFactory,
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStateProperty.resolveWith<Color?>(
            (states) => blackColor,
          ),
          padding: WidgetStateProperty.resolveWith<EdgeInsets?>(
            (states) => EdgeInsets.zero,
          ),
          shape: WidgetStateProperty.resolveWith<OutlinedBorder?>(
            (states) => RoundedRectangleBorder(
              borderRadius: BorderRadius.only(bottomLeft: Radius.circular(2)),
            ),
          ),
          elevation: WidgetStateProperty.resolveWith<double?>((states) => 6),
        ),
      ),
      menuButtonTheme: MenuButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith<Color?>(
            (states) =>
                states.contains(WidgetState.disabled) ? null : whiteColor,
          ),
        ),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: blackColor,
        shape: Border(),
      ),
      appBarTheme: AppBarTheme(
        scrolledUnderElevation: 0,
        backgroundColor: blackColor,

        iconTheme: IconThemeData(color: darkWhiteColor),
        titleTextStyle: TextStyle(
          color: whiteColor,
          fontSize: 20,
          fontFamily: fontFamily,
        ),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
      ),
      scaffoldBackgroundColor: blackColor,
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          ...const PageTransitionsTheme().builders,
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(
            fallbackColor: blackColor,
          ),
        },
      ),
      navigationBarTheme: NavigationBarThemeData(
        shadowColor: Colors.black,
        elevation: 2,
        indicatorColor: Colors.transparent,
        labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: greyColor,
        splashColor: whiteColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: CustomThemeData.blackColorShade3,
      ),
    );
  }
}
