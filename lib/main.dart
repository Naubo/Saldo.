import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'estado.dart';
import 'tema/icones.dart';
import 'tema/saldo_tema.dart';
import 'telas/lancamentos_tela.dart';
import 'telas/mais_tela.dart';
import 'telas/metas_tela.dart';
import 'telas/previsto_tela.dart';
import 'telas/resumo_tela.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = 'pt_BR';
  await initializeDateFormatting('pt_BR');
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: SaldoCores.superficie,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));
  final estado = AppEstado();
  await estado.carregar();
  runApp(ChangeNotifierProvider.value(value: estado, child: const SaldoApp()));
}

class SaldoApp extends StatelessWidget {
  const SaldoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Saldo',
      debugShowCheckedModeBanner: false,
      theme: saldoTema(),
      themeMode: ThemeMode.light,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const CasaTela(),
    );
  }
}

class CasaTela extends StatefulWidget {
  const CasaTela({super.key});

  @override
  State<CasaTela> createState() => _CasaTelaState();
}

class _CasaTelaState extends State<CasaTela> {
  int _aba = 0;

  static const _telas = [
    ResumoTela(),
    LancamentosTela(),
    PrevistoTela(),
    MetasTela(),
    MaisTela(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _aba, children: _telas),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: SaldoCores.borda)),
        ),
        child: NavigationBar(
          selectedIndex: _aba,
          animationDuration: const Duration(milliseconds: 300),
          onDestinationSelected: (i) {
            if (i != _aba) HapticFeedback.selectionClick();
            setState(() => _aba = i);
          },
          destinations: const [
            NavigationDestination(icon: Icon(Lucide.house), label: 'Início'),
            NavigationDestination(icon: Icon(Lucide.receiptText), label: 'Extrato'),
            NavigationDestination(icon: Icon(Lucide.calendarClock), label: 'Previsto'),
            NavigationDestination(icon: Icon(Lucide.target), label: 'Metas'),
            NavigationDestination(icon: Icon(Lucide.ellipsis), label: 'Mais'),
          ],
        ),
      ),
    );
  }
}
