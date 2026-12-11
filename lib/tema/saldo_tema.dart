import 'package:flutter/material.dart';

/// Tokens de cor da identidade Saldo.
abstract final class SaldoCores {
  static const fundo = Color(0xFFF7F9F7);
  static const superficie = Color(0xFFFFFFFF);
  static const primaria = Color(0xFF176B50);
  static const primariaEscura = Color(0xFF0F4A37);
  static const primariaClara = Color(0xFFDDF2E6);
  static const texto = Color(0xFF18231E);
  static const textoSecundario = Color(0xFF5B6862);
  static const textoTerciario = Color(0xFF8C9791);
  static const borda = Color(0xFFE5EBE7);
  static const bordaForte = Color(0xFFD3DCD6);
  static const trilho = Color(0xFFEEF3EF);

  /// Usado com parcimônia: saldo negativo, orçamento estourado, excluir.
  static const alerta = Color(0xFFB4533F);
  static const alertaClaro = Color(0xFFF7E6E1);
  static const atencao = Color(0xFFB7791F);
  static const atencaoClaro = Color(0xFFFBF0DC);

  /// Barras de despesa nos gráficos (grafite suave).
  static const graficoDespesa = Color(0xFF5B6862);
}

abstract final class SaldoRaios {
  static const card = 20.0;
  static const campo = 14.0;
  static const botao = 14.0;
  static const pilula = 999.0;
}

/// Sombra muito suave para cards.
const sombraCard = [
  BoxShadow(color: Color(0x0818231E), blurRadius: 24, offset: Offset(0, 8)),
  BoxShadow(color: Color(0x0518231E), blurRadius: 2, offset: Offset(0, 1)),
];

const _fonte = 'Inter';

TextTheme _textos() {
  const c = SaldoCores.texto;
  const s = SaldoCores.textoSecundario;
  return const TextTheme(
    displaySmall: TextStyle(fontSize: 36, fontWeight: FontWeight.w700, letterSpacing: -1.2, color: c, height: 1.1),
    headlineMedium: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -0.8, color: c),
    headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: c),
    titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: -0.4, color: c),
    titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c),
    titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: -0.1, color: c),
    bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: c, height: 1.4),
    bodyMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w400, color: c, height: 1.4),
    bodySmall: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w400, color: s, height: 1.35),
    labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0),
    labelMedium: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: s),
    labelSmall: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.6, color: s),
  ).apply(fontFamily: _fonte);
}

ThemeData saldoTema() {
  final cs = ColorScheme.fromSeed(seedColor: SaldoCores.primaria).copyWith(
    primary: SaldoCores.primaria,
    onPrimary: Colors.white,
    primaryContainer: SaldoCores.primariaClara,
    onPrimaryContainer: SaldoCores.primariaEscura,
    secondary: SaldoCores.primaria,
    secondaryContainer: SaldoCores.primariaClara,
    onSecondaryContainer: SaldoCores.primariaEscura,
    tertiaryContainer: SaldoCores.atencaoClaro,
    onTertiaryContainer: SaldoCores.texto,
    error: SaldoCores.alerta,
    errorContainer: SaldoCores.alertaClaro,
    onErrorContainer: SaldoCores.texto,
    surface: SaldoCores.fundo,
    onSurface: SaldoCores.texto,
    onSurfaceVariant: SaldoCores.textoSecundario,
    outline: SaldoCores.textoTerciario,
    outlineVariant: SaldoCores.borda,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Colors.white,
    surfaceContainer: Colors.white,
    surfaceContainerHigh: Colors.white,
    surfaceContainerHighest: SaldoCores.trilho,
    surfaceTint: Colors.transparent,
  );

  final textos = _textos();
  final raioCampo = BorderRadius.circular(SaldoRaios.campo);
  final raioBotao = RoundedRectangleBorder(borderRadius: BorderRadius.circular(SaldoRaios.botao));
  const rotuloBotao = TextStyle(fontFamily: _fonte, fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.1);

  return ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    fontFamily: _fonte,
    textTheme: textos,
    scaffoldBackgroundColor: SaldoCores.fundo,
    splashFactory: InkRipple.splashFactory,
    visualDensity: VisualDensity.standard,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: ZoomPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
    appBarTheme: AppBarTheme(
      backgroundColor: SaldoCores.fundo,
      foregroundColor: SaldoCores.texto,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 20,
      titleTextStyle: textos.titleLarge,
    ),
    cardTheme: CardThemeData(
      color: SaldoCores.superficie,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SaldoRaios.card),
        side: const BorderSide(color: SaldoCores.borda),
      ),
    ),
    dividerTheme: const DividerThemeData(color: SaldoCores.borda, thickness: 1, space: 1),
    listTileTheme: ListTileThemeData(
      iconColor: SaldoCores.textoSecundario,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      titleTextStyle: textos.bodyLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w500),
      subtitleTextStyle: textos.bodySmall,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: SaldoCores.superficie,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 68,
      indicatorColor: SaldoCores.primariaClara,
      indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontFamily: _fonte,
            fontSize: 11.5,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? SaldoCores.primaria : SaldoCores.textoSecundario,
          )),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            size: 22,
            color: s.contains(WidgetState.selected) ? SaldoCores.primaria : SaldoCores.textoSecundario,
          )),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: SaldoCores.superficie,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      labelStyle: const TextStyle(color: SaldoCores.textoSecundario, fontWeight: FontWeight.w500),
      floatingLabelStyle: const TextStyle(color: SaldoCores.primaria, fontWeight: FontWeight.w600),
      hintStyle: const TextStyle(color: SaldoCores.textoTerciario),
      helperStyle: const TextStyle(color: SaldoCores.textoTerciario, fontSize: 12),
      prefixIconColor: SaldoCores.textoTerciario,
      suffixIconColor: SaldoCores.textoTerciario,
      border: OutlineInputBorder(borderRadius: raioCampo, borderSide: const BorderSide(color: SaldoCores.borda)),
      enabledBorder: OutlineInputBorder(borderRadius: raioCampo, borderSide: const BorderSide(color: SaldoCores.borda)),
      focusedBorder: OutlineInputBorder(
          borderRadius: raioCampo, borderSide: const BorderSide(color: SaldoCores.primaria, width: 1.5)),
      errorBorder: OutlineInputBorder(borderRadius: raioCampo, borderSide: const BorderSide(color: SaldoCores.alerta)),
      focusedErrorBorder: OutlineInputBorder(
          borderRadius: raioCampo, borderSide: const BorderSide(color: SaldoCores.alerta, width: 1.5)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(0, 52)),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 20)),
        shape: WidgetStatePropertyAll(raioBotao),
        textStyle: const WidgetStatePropertyAll(rotuloBotao),
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.disabled)) return SaldoCores.trilho;
          if (s.contains(WidgetState.pressed)) return SaldoCores.primariaEscura;
          return SaldoCores.primaria;
        }),
        foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled) ? SaldoCores.textoTerciario : Colors.white),
        overlayColor: const WidgetStatePropertyAll(Color(0x14FFFFFF)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
        shape: WidgetStatePropertyAll(raioBotao),
        textStyle: const WidgetStatePropertyAll(rotuloBotao),
        backgroundColor: const WidgetStatePropertyAll(SaldoCores.superficie),
        foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled) ? SaldoCores.textoTerciario : SaldoCores.texto),
        side: WidgetStateProperty.resolveWith((s) => BorderSide(
            color: s.contains(WidgetState.pressed) ? SaldoCores.bordaForte : SaldoCores.borda)),
        overlayColor: const WidgetStatePropertyAll(Color(0x0A176B50)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        foregroundColor: const WidgetStatePropertyAll(SaldoCores.primaria),
        textStyle: const WidgetStatePropertyAll(
            TextStyle(fontFamily: _fonte, fontSize: 14, fontWeight: FontWeight.w600)),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
        overlayColor: const WidgetStatePropertyAll(Color(0x10176B50)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        foregroundColor: const WidgetStatePropertyAll(SaldoCores.texto),
        overlayColor: const WidgetStatePropertyAll(Color(0x0D18231E)),
        iconSize: const WidgetStatePropertyAll(20),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: SaldoCores.primaria,
      foregroundColor: Colors.white,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      extendedTextStyle: rotuloBotao,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: SaldoCores.superficie,
      selectedColor: SaldoCores.primariaClara,
      side: const BorderSide(color: SaldoCores.borda),
      shape: const StadiumBorder(),
      showCheckmark: false,
      labelStyle: const TextStyle(
          fontFamily: _fonte, fontSize: 13, fontWeight: FontWeight.w500, color: SaldoCores.texto),
      secondaryLabelStyle: const TextStyle(
          fontFamily: _fonte, fontSize: 13, fontWeight: FontWeight.w600, color: SaldoCores.primariaEscura),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(0, 46)),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
        side: const WidgetStatePropertyAll(BorderSide(color: SaldoCores.borda)),
        textStyle: const WidgetStatePropertyAll(
            TextStyle(fontFamily: _fonte, fontSize: 14, fontWeight: FontWeight.w600)),
        backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? SaldoCores.primariaClara : SaldoCores.superficie),
        foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? SaldoCores.primariaEscura : SaldoCores.textoSecundario),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      side: const BorderSide(color: SaldoCores.bordaForte, width: 1.5),
      fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? SaldoCores.primaria : Colors.transparent),
      checkColor: const WidgetStatePropertyAll(Colors.white),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? SaldoCores.primaria : SaldoCores.bordaForte),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: SaldoCores.primaria,
      linearTrackColor: SaldoCores.trilho,
      circularTrackColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: SaldoCores.superficie,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: textos.titleLarge,
      contentTextStyle: textos.bodyMedium?.copyWith(color: SaldoCores.textoSecundario),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: SaldoCores.superficie,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      dragHandleColor: SaldoCores.bordaForte,
      dragHandleSize: Size(36, 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: SaldoCores.texto,
      elevation: 0,
      contentTextStyle: const TextStyle(fontFamily: _fonte, color: Colors.white, fontSize: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: SaldoCores.superficie,
      surfaceTintColor: Colors.transparent,
      elevation: 2,
      shadowColor: const Color(0x2018231E),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14), side: const BorderSide(color: SaldoCores.borda)),
      textStyle: textos.bodyMedium,
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: SaldoCores.superficie,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: SaldoCores.texto, borderRadius: BorderRadius.circular(8)),
      textStyle: const TextStyle(fontFamily: _fonte, color: Colors.white, fontSize: 12),
    ),
  );
}
