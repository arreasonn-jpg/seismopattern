import 'package:flutter/material.dart';

/// SeismoPattern Uygulama Teması
/// Koyu bilimsel dashboard tasarımı - deprem izleme uygulaması için optimize edilmiş
class AppTheme {
  // Ana renk paleti - Koyu tema
  static const Color _primaryDark = Color(0xFF0D1117);
  static const Color _surfaceDark = Color(0xFF161B22);
  static const Color _surfaceVariant = Color(0xFF21262D);
  static const Color _borderColor = Color(0xFF30363D);
  static const Color _textPrimary = Color(0xFFF0F6FC);
  static const Color _textSecondary = Color(0xFF8B949E);
  static const Color _textMuted = Color(0xFF484F58);

  // Semantik renkler - Risk seviyeleri için
  static const Color _criticalRed = Color(0xFFF85149);
  static const Color _highOrange = Color(0xFFF0883E);
  static const Color _mediumYellow = Color(0xFFE3B341);
  static const Color _lowAmber = Color(0xFFD29922);
  static const Color _minimalGreen = Color(0xFF3FB950);
  static const Color _infoBlue = Color(0xFF58A6FF);
  static const Color _purple = Color(0xFFA371F7);

  // Gradyan renkler
  static const LinearGradient _primaryGradient = LinearGradient(
    colors: [Color(0xFF1F6FEB), Color(0xFF388BF8)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient _criticalGradient = LinearGradient(
    colors: [Color(0xFFF85149), Color(0xFFFF7B72)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient _surfaceGradient = LinearGradient(
    colors: [Color(0xFF161B22), Color(0xFF21262D)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Koyu tema (varsayılan)
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFF58A6FF),
        onPrimary: Color(0xFF0D1117),
        primaryContainer: Color(0xFF1F6FEB),
        onPrimaryContainer: Color(0xFFF0F6FC),
        secondary: Color(0xFFA371F7),
        onSecondary: Color(0xFF0D1117),
        secondaryContainer: Color(0xFF6E40C9),
        onSecondaryContainer: Color(0xFFF0F6FC),
        tertiary: Color(0xFF3FB950),
        onTertiary: Color(0xFF0D1117),
        tertiaryContainer: Color(0xFF238636),
        onTertiaryContainer: Color(0xFFF0F6FC),
        error: Color(0xFFF85149),
        onError: Color(0xFF0D1117),
        errorContainer: Color(0xFFDA3633),
        onErrorContainer: Color(0xFFF0F6FC),
        surface: _surfaceDark,
        onSurface: _textPrimary,
        surfaceContainerHighest: _surfaceVariant,
        onSurfaceVariant: _textSecondary,
        outline: _borderColor,
        outlineVariant: Color(0xFF21262D),
        shadow: Color(0xFF000000),
        scrim: Color(0xFF000000),
        inverseSurface: Color(0xFFF0F6FC),
        onInverseSurface: Color(0xFF0D1117),
        inversePrimary: Color(0xFF1F6FEB),
      ),

      // Scaffold
      scaffoldBackgroundColor: _primaryDark,

      // AppBar
      appBarTheme: AppBarTheme(
        backgroundColor: _surfaceDark,
        foregroundColor: _textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: _titleLarge.copyWith(
          fontWeight: FontWeight.w600,
          color: _textPrimary,
        ),
        iconTheme: const IconThemeData(color: _textPrimary),
        actionsIconTheme: const IconThemeData(color: _textPrimary),
      ),

      // Card
      cardTheme: CardThemeData(
        color: _surfaceDark,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: _borderColor, width: 1),
        ),
        margin: const EdgeInsets.all(8),
      ),

      // ElevatedButton
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1F6FEB),
          foregroundColor: _textPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: _labelLarge.copyWith(fontWeight: FontWeight.w600),
        ).copyWith(
          overlayColor: WidgetStateProperty.resolveWith<Color?>(
            (states) {
              if (states.contains(WidgetState.pressed)) {
                return const Color(0xFF388BF8).withValues(alpha: 0.2);
              }
              if (states.contains(WidgetState.hovered)) {
                return const Color(0xFF388BF8).withValues(alpha: 0.1);
              }
              return null;
            },
          ),
        ),
      ),

      // OutlinedButton
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: _textPrimary,
          side: const BorderSide(color: _borderColor, width: 1),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: _labelLarge.copyWith(fontWeight: FontWeight.w500),
        ).copyWith(
          overlayColor: WidgetStateProperty.resolveWith<Color?>(
            (states) {
              if (states.contains(WidgetState.pressed)) {
                return _textPrimary.withValues(alpha: 0.1);
              }
              if (states.contains(WidgetState.hovered)) {
                return _textPrimary.withValues(alpha: 0.05);
              }
              return null;
            },
          ),
        ),
      ),

      // TextButton
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: const Color(0xFF58A6FF),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: _labelLarge.copyWith(fontWeight: FontWeight.w500),
        ).copyWith(
          overlayColor: WidgetStateProperty.resolveWith<Color?>(
            (states) {
              if (states.contains(WidgetState.pressed)) {
                return const Color(0xFF58A6FF).withValues(alpha: 0.2);
              }
              if (states.contains(WidgetState.hovered)) {
                return const Color(0xFF58A6FF).withValues(alpha: 0.1);
              }
              return null;
            },
          ),
        ),
      ),

      // InputDecoration
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _surfaceVariant,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: _borderColor, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: _borderColor, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF58A6FF), width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: _criticalRed, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: _criticalRed, width: 2),
        ),
        labelStyle: _bodyMedium.copyWith(color: _textSecondary),
        hintStyle: _bodyMedium.copyWith(color: _textMuted),
        floatingLabelStyle: _bodyMedium.copyWith(color: Color(0xFF58A6FF)),
        prefixIconColor: _textSecondary,
        suffixIconColor: _textSecondary,
      ),

      // TabBar
      tabBarTheme: TabBarThemeData(
        labelColor: _textPrimary,
        unselectedLabelColor: _textSecondary,
        indicatorColor: const Color(0xFF58A6FF),
        indicatorSize: TabBarIndicatorSize.label,
        labelStyle: _labelLarge.copyWith(fontWeight: FontWeight.w600),
        unselectedLabelStyle: _labelLarge.copyWith(fontWeight: FontWeight.w400),
        dividerColor: _borderColor,
        overlayColor: WidgetStateProperty.resolveWith<Color?>(
          (states) {
            if (states.contains(WidgetState.pressed)) {
              return _textPrimary.withValues(alpha: 0.1);
            }
            if (states.contains(WidgetState.hovered)) {
              return _textPrimary.withValues(alpha: 0.05);
            }
            return null;
          },
        ),
      ),

      // NavigationBar
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: _surfaceDark,
        surfaceTintColor: Colors.transparent,
        indicatorColor: _surfaceVariant,
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>(
          (states) {
            if (states.contains(WidgetState.selected)) {
              return _labelSmall.copyWith(
                fontWeight: FontWeight.w600,
                color: _textPrimary,
              );
            }
            return _labelSmall.copyWith(
              fontWeight: FontWeight.w400,
              color: _textSecondary,
            );
          },
        ),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>(
          (states) {
            if (states.contains(WidgetState.selected)) {
              return const IconThemeData(color: Color(0xFF58A6FF), size: 24);
            }
            return const IconThemeData(color: _textSecondary, size: 24);
          },
        ),
        height: 64,
      ),

      // BottomNavigationBar (eski widget'lar için)
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: _surfaceDark,
        selectedItemColor: const Color(0xFF58A6FF),
        unselectedItemColor: _textSecondary,
        selectedLabelStyle: _labelSmall.copyWith(fontWeight: FontWeight.w600),
        unselectedLabelStyle: _labelSmall.copyWith(fontWeight: FontWeight.w400),
        type: BottomNavigationBarType.fixed,
        elevation: 8,
      ),

      // Divider
      dividerTheme: DividerThemeData(
        color: _borderColor,
        thickness: 1,
        space: 1,
      ),

      // Chip
      chipTheme: ChipThemeData(
        backgroundColor: _surfaceVariant,
        disabledColor: _surfaceVariant.withValues(alpha: 0.5),
        selectedColor: const Color(0xFF1F6FEB).withValues(alpha: 0.3),
        secondarySelectedColor: _criticalRed.withValues(alpha: 0.3),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        labelStyle: _labelMedium.copyWith(color: _textPrimary),
        secondaryLabelStyle: _labelMedium.copyWith(color: _textPrimary),
        brightness: Brightness.dark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: _borderColor, width: 1),
        ),
        side: const BorderSide(color: _borderColor, width: 1),
      ),

      // Dialog
      dialogTheme: DialogThemeData(
        backgroundColor: _surfaceDark,
        surfaceTintColor: Colors.transparent,
        elevation: 24,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: _borderColor, width: 1),
        ),
        titleTextStyle: _titleLarge.copyWith(
          fontWeight: FontWeight.w600,
          color: _textPrimary,
        ),
        contentTextStyle: _bodyMedium.copyWith(color: _textSecondary),
      ),

      // BottomSheet
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: _surfaceDark,
        surfaceTintColor: Colors.transparent,
        elevation: 24,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          side: BorderSide(color: _borderColor, width: 1),
        ),
        modalBackgroundColor: _surfaceDark,
        dragHandleColor: _textMuted,
        showDragHandle: true,
      ),

      // SnackBar
      snackBarTheme: SnackBarThemeData(
        backgroundColor: _surfaceVariant,
        contentTextStyle: _bodyMedium.copyWith(color: _textPrimary),
        actionTextColor: const Color(0xFF58A6FF),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: _borderColor, width: 1),
        ),
        elevation: 8,
      ),

      // Tooltip
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: _surfaceVariant,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _borderColor, width: 1),
        ),
        textStyle: _labelMedium.copyWith(color: _textPrimary),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        preferBelow: true,
        verticalOffset: 8,
      ),

      // ProgressIndicator
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: Color(0xFF58A6FF),
        linearTrackColor: _surfaceVariant,
        circularTrackColor: _surfaceVariant,
      ),

      // Slider
      sliderTheme: SliderThemeData(
        activeTrackColor: const Color(0xFF58A6FF),
        inactiveTrackColor: _surfaceVariant,
        thumbColor: const Color(0xFF58A6FF),
        overlayColor: const Color(0xFF58A6FF).withValues(alpha: 0.2),
        valueIndicatorColor: const Color(0xFF58A6FF),
        valueIndicatorTextStyle: _labelSmall.copyWith(color: _textPrimary),
        trackHeight: 4,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
      ),

      // Switch
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color?>(
          (states) {
            if (states.contains(WidgetState.selected)) {
              return const Color(0xFF58A6FF);
            }
            return _textMuted;
          },
        ),
        trackColor: WidgetStateProperty.resolveWith<Color?>(
          (states) {
            if (states.contains(WidgetState.selected)) {
              return const Color(0xFF58A6FF).withValues(alpha: 0.5);
            }
            return _borderColor;
          },
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith<Color?>(
          (states) {
            if (states.contains(WidgetState.selected)) {
              return const Color(0xFF58A6FF);
            }
            return _borderColor;
          },
        ),
      ),

      // Checkbox
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color?>(
          (states) {
            if (states.contains(WidgetState.selected)) {
              return const Color(0xFF58A6FF);
            }
            return Colors.transparent;
          },
        ),
        checkColor: WidgetStateProperty.all(_textPrimary),
        side: const BorderSide(color: _borderColor, width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),

      // Radio
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color?>(
          (states) {
            if (states.contains(WidgetState.selected)) {
              return const Color(0xFF58A6FF);
            }
            return _textMuted;
          },
        ),
      ),

      // FloatingActionButton
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: const Color(0xFF1F6FEB),
        foregroundColor: _textPrimary,
        elevation: 4,
        focusElevation: 6,
        hoverElevation: 6,
        highlightElevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),

      // ListTile
      listTileTheme: ListTileThemeData(
        tileColor: Colors.transparent,
        selectedTileColor: _surfaceVariant,
        iconColor: _textSecondary,
        textColor: _textPrimary,
        titleTextStyle: _titleMedium.copyWith(fontWeight: FontWeight.w500),
        subtitleTextStyle: _bodyMedium.copyWith(color: _textSecondary),
        leadingAndTrailingTextStyle: _bodyMedium.copyWith(color: _textSecondary),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        horizontalTitleGap: 16,
        minLeadingWidth: 40,
      ),

      // ExpansionTile
      expansionTileTheme: ExpansionTileThemeData(
        backgroundColor: _surfaceDark,
        collapsedBackgroundColor: _surfaceDark,
        textColor: _textPrimary,
        collapsedTextColor: _textPrimary,
        iconColor: _textSecondary,
        collapsedIconColor: _textSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: _borderColor, width: 1),
        ),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: _borderColor, width: 1),
        ),
      ),

      // TextSelection
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: const Color(0xFF58A6FF),
        selectionColor: const Color(0xFF58A6FF).withValues(alpha: 0.3),
        selectionHandleColor: const Color(0xFF58A6FF),
      ),

      // Scrollbar
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(_textMuted),
        trackColor: WidgetStateProperty.all(Colors.transparent),
        thickness: WidgetStateProperty.all(6),
        radius: const Radius.circular(3),
        crossAxisMargin: 4,
        mainAxisMargin: 4,
      ),

      // Typography
      textTheme: _textTheme,
      primaryTextTheme: _textTheme,
    );
  }

  /// Açık tema (gelecekte kullanılabilir)
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
    );
  }

  // ==========================================
  // Public Getters - Renkler
  // ==========================================

  static Color get criticalRed => _criticalRed;
  static Color get highOrange => _highOrange;
  static Color get mediumAmber => _mediumYellow;
  static Color get attentionAmber => _lowAmber;
  static Color get lowGreen => _minimalGreen;
  static Color get infoBlue => _infoBlue;
  static Color get infoCyan => const Color(0xFF39C5CF);
  static Color get accentPurple => _purple;
  static Color get primaryBlue => const Color(0xFF58A6FF);
  static Color get errorRed => _criticalRed;
  static Color get warningAmber => _lowAmber;
  static Color get successGreen => _minimalGreen;

  static Color get surfaceDark => _surfaceDark;
  static Color get surfaceLight => const Color(0xFFF6F8FA);
  static Color get borderDark => _borderColor;
  static Color get borderLight => const Color(0xFFD0D7DE);

  /// Büyüklük değerine göre renk döndürür
  static Color getMagnitudeColor(double magnitude) {
    if (magnitude >= 7.0) return _criticalRed;
    if (magnitude >= 6.0) return _highOrange;
    if (magnitude >= 5.0) return _mediumYellow;
    if (magnitude >= 4.0) return _lowAmber;
    if (magnitude >= 3.0) return _infoBlue;
    return _minimalGreen;
  }

  static LinearGradient get primaryGradient => _primaryGradient;
  static LinearGradient get criticalGradient => _criticalGradient;
  static LinearGradient get surfaceGradient => _surfaceGradient;

  // ==========================================
  // Public Getters - Spacing
  // ==========================================

  static double get spaceXXS => 2;
  static double get spaceXS => 4;
  static double get spaceSM => 8;
  static double get spaceMD => 16;
  static double get spaceLG => 24;
  static double get spaceXL => 32;
  static double get spaceXXL => 48;

  // ==========================================
  // Public Getters - Border Radius
  // ==========================================

  static double get radiusXS => 4;
  static double get radiusSM => 8;
  static double get radiusMD => 12;
  static double get radiusLG => 16;
  static double get radiusXL => 24;
  static double get radiusRound => 9999;

  // ==========================================
  // Public Getters - Animation Durations
  // ==========================================

  static Duration get durationFast => const Duration(milliseconds: 150);
  static Duration get durationNormal => const Duration(milliseconds: 300);
  static Duration get durationSlow => const Duration(milliseconds: 500);

  // ==========================================
  // Public Getters - Accessibility
  // ==========================================

  static bool get respectReducedMotion => false; // TODO: Implement MediaQuery check

  // ==========================================
  // Yardımcı Metotlar - Risk Renkleri (String tabanlı - geriye uyumluluk için)
  // ==========================================

  /// Risk seviyesine göre renk döndürür
  static Color riskColor(String riskLevel) {
    switch (riskLevel.toUpperCase()) {
      case 'KRITIK':
        return _criticalRed;
      case 'YÜKSEK':
      case 'YUKSEK':
        return _highOrange;
      case 'ORTA':
        return _mediumYellow;
      case 'DİKKAT':
      case 'DIKKAT':
        return _lowAmber;
      case 'DÜŞÜK':
      case 'DUSUK':
        return _minimalGreen;
      default:
        return _textSecondary;
    }
  }

  /// Risk seviyesine göre gradyan döndürür
  static LinearGradient riskGradient(String riskLevel) {
    switch (riskLevel.toUpperCase()) {
      case 'KRITIK':
        return _criticalGradient;
      case 'YÜKSEK':
      case 'YUKSEK':
        return const LinearGradient(
          colors: [Color(0xFFF0883E), Color(0xFFFFA657)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'ORTA':
        return const LinearGradient(
          colors: [Color(0xFFE3B341), Color(0xFFFFDF5D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'DİKKAT':
      case 'DIKKAT':
        return const LinearGradient(
          colors: [Color(0xFFD29922), Color(0xFFFFE57A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'DÜŞÜK':
      case 'DUSUK':
        return const LinearGradient(
          colors: [Color(0xFF3FB950), Color(0xFF56D364)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      default:
        return _surfaceGradient;
    }
  }

  /// Risk seviyesi için arka plan rengi (hafif)
  static Color riskBackgroundColor(String riskLevel) {
    switch (riskLevel.toUpperCase()) {
      case 'KRITIK':
        return _criticalRed.withValues(alpha: 0.15);
      case 'YÜKSEK':
      case 'YUKSEK':
        return _highOrange.withValues(alpha: 0.15);
      case 'ORTA':
        return _mediumYellow.withValues(alpha: 0.15);
      case 'DİKKAT':
      case 'DIKKAT':
        return _lowAmber.withValues(alpha: 0.15);
      case 'DÜŞÜK':
      case 'DUSUK':
        return _minimalGreen.withValues(alpha: 0.15);
      default:
        return _surfaceVariant;
    }
  }

  /// Risk seviyesi için kenarlık rengi
  static Color riskBorderColor(String riskLevel) {
    switch (riskLevel.toUpperCase()) {
      case 'KRITIK':
        return _criticalRed.withValues(alpha: 0.5);
      case 'YÜKSEK':
      case 'YUKSEK':
        return _highOrange.withValues(alpha: 0.5);
      case 'ORTA':
        return _mediumYellow.withValues(alpha: 0.5);
      case 'DİKKAT':
      case 'DIKKAT':
        return _lowAmber.withValues(alpha: 0.5);
      case 'DÜŞÜK':
      case 'DUSUK':
        return _minimalGreen.withValues(alpha: 0.5);
      default:
        return _borderColor;
    }
  }

  // ==========================================
  // Tipografi
  // ==========================================

  static const TextStyle _displayLarge = TextStyle(
    fontSize: 57,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.25,
    height: 1.12,
  );

  static const TextStyle _displayMedium = TextStyle(
    fontSize: 45,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    height: 1.16,
  );

  static const TextStyle _displaySmall = TextStyle(
    fontSize: 36,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    height: 1.22,
  );

  static const TextStyle _headlineLarge = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    height: 1.25,
  );

  static const TextStyle _headlineMedium = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    height: 1.29,
  );

  static const TextStyle _headlineSmall = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    height: 1.33,
  );

  static const TextStyle _titleLarge = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    height: 1.27,
  );

  static const TextStyle _titleMedium = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.15,
    height: 1.50,
  );

  static const TextStyle _titleSmall = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.1,
    height: 1.43,
  );

  static const TextStyle _bodyLarge = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.5,
    height: 1.50,
  );

  static const TextStyle _bodyMedium = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.25,
    height: 1.43,
  );

  static const TextStyle _bodySmall = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.4,
    height: 1.33,
  );

  static const TextStyle _labelLarge = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.1,
    height: 1.43,
  );

  static const TextStyle _labelMedium = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.5,
    height: 1.33,
  );

  static const TextStyle _labelSmall = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.5,
    height: 1.45,
  );

  static const TextTheme _textTheme = TextTheme(
    displayLarge: _displayLarge,
    displayMedium: _displayMedium,
    displaySmall: _displaySmall,
    headlineLarge: _headlineLarge,
    headlineMedium: _headlineMedium,
    headlineSmall: _headlineSmall,
    titleLarge: _titleLarge,
    titleMedium: _titleMedium,
    titleSmall: _titleSmall,
    bodyLarge: _bodyLarge,
    bodyMedium: _bodyMedium,
    bodySmall: _bodySmall,
    labelLarge: _labelLarge,
    labelMedium: _labelMedium,
    labelSmall: _labelSmall,
  );

  // ==========================================
  // Animasyon Süreleri
  // ==========================================

  static const Duration _fastDuration = Duration(milliseconds: 150);
  static const Duration _mediumDuration = Duration(milliseconds: 300);
  static const Duration _slowDuration = Duration(milliseconds: 500);

  static Duration get fastDuration => _fastDuration;
  static Duration get mediumDuration => _mediumDuration;
  static Duration get slowDuration => _slowDuration;

  // ==========================================
  // Gölge Stilleri
  // ==========================================

  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.3),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.1),
          blurRadius: 2,
          offset: const Offset(0, 1),
        ),
      ];

  static List<BoxShadow> get elevatedShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.4),
          blurRadius: 16,
          offset: const Offset(0, 4),
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.15),
          blurRadius: 4,
          offset: const Offset(0, 2),
        ),
      ];

  static List<BoxShadow> get modalShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.5),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.2),
          blurRadius: 8,
          offset: const Offset(0, 4),
        ),
      ];

  // ==========================================
  // Kenarlık Radiosu
  // ==========================================

  static const double radiusSmall = 8;
  static const double radiusMedium = 12;
  static const double radiusLarge = 16;
  static const double radiusXLarge = 24;
  static const double radiusRound = 9999;

  // ==========================================
  // Boşluk (Spacing)
  // ==========================================

  static const double spaceXS = 4;
  static const double spaceSM = 8;
  static const double spaceMD = 16;
  static const double spaceLG = 24;
  static const double spaceXL = 32;
  static const double spaceXXL = 48;

  // ==========================================
  // İkon Boyutları
  // ==========================================

  static const double iconXS = 16;
  static const double iconSM = 20;
  static const double iconMD = 24;
  static const double iconLG = 32;
  static const double iconXL = 48;
}

/// Risk seviyeleri enum
enum RiskLevel {
  critical,
  high,
  medium,
  attention,
  low,
}

/// Tema genişletmeleri için extension
extension AppThemeExtension on BuildContext {
  AppTheme get appTheme => AppTheme;
  ThemeData get theme => Theme.of(this);
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get textTheme => Theme.of(this).textTheme;

  /// Risk rengi al
  Color riskColor(String level) => AppTheme.riskColor(level);

  /// Risk gradyanı al
  LinearGradient riskGradient(String level) => AppTheme.riskGradient(level);

  /// Risk arka plan rengi al
  Color riskBackgroundColor(String level) => AppTheme.riskBackgroundColor(level);

  /// Risk kenarlık rengi al
  Color riskBorderColor(String level) => AppTheme.riskBorderColor(level);
}

/// RiskLevel extension for helper methods
extension RiskLevelExtension on RiskLevel {
  String get label {
    switch (this) {
      case RiskLevel.critical:
        return 'KRİTİK';
      case RiskLevel.high:
        return 'YÜKSEK';
      case RiskLevel.medium:
        return 'ORTA';
      case RiskLevel.attention:
        return 'DİKKAT';
      case RiskLevel.low:
        return 'DÜŞÜK';
    }
  }

  String get shortLabel {
    switch (this) {
      case RiskLevel.critical:
        return 'K';
      case RiskLevel.high:
        return 'Y';
      case RiskLevel.medium:
        return 'O';
      case RiskLevel.attention:
        return 'D';
      case RiskLevel.low:
        return 'D';
    }
  }

  Color get color {
    switch (this) {
      case RiskLevel.critical:
        return AppTheme.criticalRed;
      case RiskLevel.high:
        return AppTheme.highOrange;
      case RiskLevel.medium:
        return AppTheme.mediumAmber;
      case RiskLevel.attention:
        return AppTheme.attentionAmber;
      case RiskLevel.low:
        return AppTheme.lowGreen;
    }
  }

  double get threshold {
    switch (this) {
      case RiskLevel.critical:
        return 0.75;
      case RiskLevel.high:
        return 0.60;
      case RiskLevel.medium:
        return 0.45;
      case RiskLevel.attention:
        return 0.30;
      case RiskLevel.low:
        return 0.0;
    }
  }
}