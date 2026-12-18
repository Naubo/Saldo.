import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../estado.dart';
import '../servicos/bancos.dart';
import '../tema/icones.dart';
import '../tema/saldo_tema.dart';
import '../util/formatos.dart';

/// Receitas e destaques positivos.
const corEntrada = SaldoCores.primaria;

/// Alertas (saldo negativo, limite estourado, excluir). Despesas comuns usam o grafite.
const corSaida = SaldoCores.alerta;

const _tabular = [FontFeature.tabularFigures()];

// ------------------------------------------------------------------ marca

/// Logotipo tipográfico: "saldo" + ponto de equilíbrio.
class SaldoLogo extends StatelessWidget {
  final double tamanho;
  final Color cor;
  final Color corPonto;
  const SaldoLogo({
    super.key,
    this.tamanho = 26,
    this.cor = SaldoCores.texto,
    this.corPonto = SaldoCores.primaria,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Saldo',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            'saldo',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: tamanho,
              fontWeight: FontWeight.w700,
              letterSpacing: -tamanho * 0.05,
              height: 1,
              color: cor,
            ),
          ),
          Padding(
            padding: EdgeInsets.only(left: tamanho * 0.08, bottom: tamanho * 0.1),
            child: Container(
              width: tamanho * 0.22,
              height: tamanho * 0.22,
              decoration: BoxDecoration(color: corPonto, shape: BoxShape.circle),
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ superfícies

/// Card branco, borda discreta, cantos arredondados e sombra muito suave.
class SaldoCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;
  final Color cor;
  final bool borda;
  final bool sombra;

  const SaldoCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.margin = const EdgeInsets.only(bottom: 12),
    this.onTap,
    this.cor = SaldoCores.superficie,
    this.borda = true,
    this.sombra = true,
  });

  @override
  Widget build(BuildContext context) {
    final raio = BorderRadius.circular(SaldoRaios.card);
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(borderRadius: raio, boxShadow: sombra ? sombraCard : null),
        child: Material(
          color: cor,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: raio,
            side: borda ? const BorderSide(color: SaldoCores.borda) : BorderSide.none,
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Valor monetário com hierarquia tipográfica: "R$" e centavos menores.
class Valor extends StatelessWidget {
  final double valor;
  final double tamanho;
  final Color? cor;
  final FontWeight peso;

  /// Mostra "+" em valores positivos.
  final bool sinal;

  const Valor(
    this.valor, {
    super.key,
    this.tamanho = 16,
    this.cor,
    this.peso = FontWeight.w600,
    this.sinal = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = cor ?? DefaultTextStyle.of(context).style.color ?? SaldoCores.texto;
    final numero = fmtNumero(valor.abs());
    final inteiro = numero.substring(0, numero.length - 3);
    final centavos = numero.substring(numero.length - 3);
    final prefixo = valor < 0 ? '−' : (sinal && valor > 0 ? '+' : '');
    final grande = tamanho >= 24;
    final base = TextStyle(
      fontFamily: 'Inter',
      color: c,
      fontWeight: peso,
      fontFeatures: _tabular,
      letterSpacing: grande ? -tamanho * 0.035 : -0.2,
      height: 1.1,
    );
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: '$prefixo${grande ? '' : r'R$ '}', style: base.copyWith(fontSize: tamanho)),
        if (grande)
          TextSpan(
            text: r'R$ ',
            style: base.copyWith(fontSize: tamanho * 0.45, fontWeight: FontWeight.w500, letterSpacing: 0),
          ),
        TextSpan(text: inteiro, style: base.copyWith(fontSize: tamanho)),
        TextSpan(text: centavos, style: base.copyWith(fontSize: grande ? tamanho * 0.55 : tamanho)),
      ]),
      maxLines: 1,
      semanticsLabel: fmtMoeda(valor),
    );
  }
}

/// Valor grande que troca com um fade suave.
class ValorAnimado extends StatelessWidget {
  final double valor;
  final double tamanho;
  final Color? cor;
  const ValorAnimado(this.valor, {super.key, this.tamanho = 36, this.cor});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.08), end: Offset.zero).animate(anim),
          child: child,
        ),
      ),
      child: FittedBox(
        key: ValueKey(valor.toStringAsFixed(2)),
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Valor(valor, tamanho: tamanho, cor: cor, peso: FontWeight.w700),
      ),
    );
  }
}

// ------------------------------------------------------------------ navegação e títulos

class MesSeletor extends StatelessWidget {
  final bool centralizado;
  const MesSeletor({super.key, this.centralizado = true});

  @override
  Widget build(BuildContext context) {
    final e = context.watch<AppEstado>();
    final pilula = Container(
      height: 40,
      decoration: BoxDecoration(
        color: SaldoCores.superficie,
        borderRadius: BorderRadius.circular(SaldoRaios.pilula),
        border: Border.all(color: SaldoCores.borda),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _BotaoMes(icone: Lucide.chevronLeft, dica: 'Mês anterior', onTap: () => e.mudarMes(-1)),
          SizedBox(
            width: 132,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Text(
                fmtMesAno(e.mes),
                key: ValueKey(e.chave),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: -0.1),
              ),
            ),
          ),
          _BotaoMes(icone: Lucide.chevronRight, dica: 'Próximo mês', onTap: () => e.mudarMes(1)),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Align(alignment: centralizado ? Alignment.center : Alignment.centerLeft, child: pilula),
    );
  }
}

class _BotaoMes extends StatelessWidget {
  final IconData icone;
  final String dica;
  final VoidCallback onTap;
  const _BotaoMes({required this.icone, required this.dica, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: dica,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icone, size: 18, color: SaldoCores.textoSecundario),
        ),
      ),
    );
  }
}

class TituloSecao extends StatelessWidget {
  final String texto;
  final Widget? acao;
  const TituloSecao(this.texto, {super.key, this.acao});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 0, 10),
      child: Row(
        children: [
          Expanded(child: Text(texto, style: Theme.of(context).textTheme.titleMedium)),
          if (acao != null) acao!,
        ],
      ),
    );
  }
}

/// Rótulo pequeno em caixa-alta para agrupar conteúdo.
class Rotulo extends StatelessWidget {
  final String texto;
  final Color? cor;
  const Rotulo(this.texto, {super.key, this.cor});

  @override
  Widget build(BuildContext context) => Text(
        texto.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: cor),
      );
}

class LinhaValor extends StatelessWidget {
  final String rotulo;
  final double valor;
  final Color? cor;
  final bool destaque;
  const LinhaValor(this.rotulo, this.valor, {super.key, this.cor, this.destaque = false});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              rotulo,
              style: destaque
                  ? t.titleSmall
                  : t.bodyMedium?.copyWith(color: SaldoCores.textoSecundario),
            ),
          ),
          Valor(valor, tamanho: destaque ? 16 : 14, cor: cor, peso: destaque ? FontWeight.w700 : FontWeight.w600),
        ],
      ),
    );
  }
}

class Vazio extends StatelessWidget {
  final IconData icone;
  final String texto;
  const Vazio(this.icone, this.texto, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 28),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: SaldoCores.primariaClara, borderRadius: BorderRadius.circular(18)),
            child: Icon(icone, size: 24, color: SaldoCores.primaria),
          ),
          const SizedBox(height: 16),
          Text(
            texto,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: SaldoCores.textoSecundario),
          ),
        ],
      ),
    );
  }
}

/// Barra de progresso fina que anima ao mudar.
class BarraProgresso extends StatelessWidget {
  final double valor;
  final Color cor;
  final double altura;
  const BarraProgresso(this.valor, {super.key, this.cor = SaldoCores.primaria, this.altura = 6});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: valor.clamp(0.0, 1.0).toDouble()),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => ClipRRect(
        borderRadius: BorderRadius.circular(altura),
        child: LinearProgressIndicator(
          value: v,
          minHeight: altura,
          color: cor,
          backgroundColor: SaldoCores.trilho,
        ),
      ),
    );
  }
}

/// Botão redondo discreto (ícone dentro de um círculo com borda).
class BotaoIcone extends StatelessWidget {
  final IconData icone;
  final String dica;
  final VoidCallback? onTap;
  final Widget? filho;
  const BotaoIcone({super.key, required this.icone, required this.dica, this.onTap, this.filho});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: dica,
      child: Material(
        color: SaldoCores.superficie,
        shape: const CircleBorder(side: BorderSide(color: SaldoCores.borda)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Center(child: filho ?? Icon(icone, size: 19, color: SaldoCores.texto)),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ categorias

IconData iconeCategoria(String nome) {
  switch (normalizar(nome)) {
    case 'alimentacao':
      return Lucide.utensils;
    case 'mercado':
      return Lucide.shoppingCart;
    case 'transporte':
      return Lucide.car;
    case 'moradia':
      return Lucide.house;
    case 'contas e servicos':
      return Lucide.fileText;
    case 'saude':
      return Lucide.heartPulse;
    case 'educacao':
      return Lucide.graduationCap;
    case 'lazer':
      return Lucide.partyPopper;
    case 'compras':
      return Lucide.shoppingBag;
    case 'assinaturas':
      return Lucide.tv;
    case 'impostos e taxas':
      return Lucide.landmark;
    case 'salario':
      return Lucide.briefcase;
    case 'outras receitas':
      return Lucide.coins;
    case 'transferencias':
      return Lucide.arrowLeftRight;
    case 'investimentos':
      return Lucide.trendingUp;
    case 'pagamento de fatura':
      return Lucide.creditCard;
    default:
      return Lucide.tag;
  }
}

class IconeCategoria extends StatelessWidget {
  final String categoria;
  final double tamanho;
  const IconeCategoria(this.categoria, {super.key, this.tamanho = 40});

  @override
  Widget build(BuildContext context) {
    final cor = context.read<AppEstado>().corCategoria(categoria);
    return Container(
      width: tamanho,
      height: tamanho,
      decoration: BoxDecoration(
        color: cor.withAlpha(28),
        borderRadius: BorderRadius.circular(tamanho * 0.32),
      ),
      child: Icon(iconeCategoria(categoria), color: cor, size: tamanho * 0.48),
    );
  }
}

// ------------------------------------------------------------------ diálogos

void avisar(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

Future<bool> confirmar(BuildContext context, String titulo, String msg, {String ok = 'Confirmar'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(titulo),
      content: Text(msg),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          style: TextButton.styleFrom(foregroundColor: SaldoCores.textoSecundario),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Pede um valor em reais. Retorna null se cancelar.
Future<double?> pedirValor(BuildContext context, String titulo, {double? inicial, String? ajuda}) async {
  final ctrl = TextEditingController(text: inicial == null ? '' : fmtNumero(inicial));
  final resultado = await showDialog<double>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(titulo),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, fontFeatures: _tabular),
        decoration: InputDecoration(prefixText: r'R$ ', helperText: ajuda),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          style: TextButton.styleFrom(foregroundColor: SaldoCores.textoSecundario),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, parseValor(ctrl.text)?.abs()),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          child: const Text('Confirmar'),
        ),
      ],
    ),
  );
  return resultado;
}

/// Lista de categorias para escolher.
Future<String?> escolherCategoria(BuildContext context, {required bool entrada, String? atual}) {
  final e = context.read<AppEstado>();
  final cats = e.categoriasPara(entrada, incluir: atual);
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.75),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text('Categoria', style: Theme.of(c).textTheme.titleLarge),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                children: [
                  for (final cat in cats)
                    ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      selected: cat == atual,
                      selectedTileColor: SaldoCores.primariaClara.withAlpha(120),
                      leading: IconeCategoria(cat, tamanho: 36),
                      title: Text(cat, style: const TextStyle(color: SaldoCores.texto)),
                      trailing: cat == atual ? const Icon(Lucide.check, size: 18, color: SaldoCores.primaria) : null,
                      onTap: () => Navigator.pop(c, cat),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Cabeçalho de tela com título grande (usado no lugar da AppBar padrão).
class CabecalhoTela extends StatelessWidget {
  final String titulo;
  final String? subtitulo;
  final List<Widget> acoes;
  const CabecalhoTela(this.titulo, {super.key, this.subtitulo, this.acoes = const []});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 0, 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: Theme.of(context).textTheme.headlineSmall),
                if (subtitulo != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitulo!, style: Theme.of(context).textTheme.bodySmall),
                ],
              ],
            ),
          ),
          for (final a in acoes) Padding(padding: const EdgeInsets.only(left: 8), child: a),
        ],
      ),
    );
  }
}

/// Ícone de item de menu em um quadrado suave.
class IconeMenu extends StatelessWidget {
  final IconData icone;
  final bool alerta;
  const IconeMenu(this.icone, {super.key, this.alerta = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: alerta ? SaldoCores.alertaClaro : SaldoCores.primariaClara,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icone, size: 19, color: alerta ? SaldoCores.alerta : SaldoCores.primaria),
    );
  }
}

// ------------------------------------------------------------------ banco e tipo

/// Selo quadrado com as iniciais do banco, na cor da marca.
class SeloBanco extends StatelessWidget {
  final String banco;
  final double tamanho;
  const SeloBanco(this.banco, {super.key, this.tamanho = 36});

  @override
  Widget build(BuildContext context) {
    final cor = corBanco(banco);
    return Container(
      width: tamanho,
      height: tamanho,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(tamanho * 0.32),
      ),
      child: Text(
        iniciaisBanco(banco),
        style: TextStyle(fontSize: tamanho * 0.33, fontWeight: FontWeight.w700, color: cor, letterSpacing: 0.2),
      ),
    );
  }
}

/// Escolha de banco + tipo (Itaú · Crédito / Pix / Débito...).
class SeletorConta extends StatelessWidget {
  final String banco;
  final String meio;
  final ValueChanged<String> aoMudarBanco;
  final ValueChanged<String>? aoMudarMeio; // null = não mostra os tipos
  const SeletorConta({
    super.key,
    required this.banco,
    required this.meio,
    required this.aoMudarBanco,
    this.aoMudarMeio,
  });

  Future<void> _outro(BuildContext context) async {
    final ctrl = TextEditingController();
    final nome = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Outro banco'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Nome do banco'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, ctrl.text.trim()), child: const Text('Usar')),
        ],
      ),
    );
    if (nome != null && nome.isNotEmpty) aoMudarBanco(nome);
  }

  @override
  Widget build(BuildContext context) {
    final bancos = context.read<AppEstado>().bancosUsados();
    if (banco.isNotEmpty && !bancos.contains(banco)) bancos.insert(0, banco);
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Banco', style: t.labelMedium),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final b in bancos)
              ChoiceChip(
                selected: b == banco,
                label: Text(b),
                avatar: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: corBanco(b), shape: BoxShape.circle),
                ),
                showCheckmark: false,
                onSelected: (_) => aoMudarBanco(b),
              ),
            ActionChip(label: const Text('Outro…'), onPressed: () => _outro(context)),
          ],
        ),
        if (aoMudarMeio != null) ...[
          const SizedBox(height: 14),
          Text('Tipo de transação', style: t.labelMedium),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final m in meios)
                ChoiceChip(
                  selected: m == meio,
                  label: Text(m),
                  showCheckmark: false,
                  onSelected: (_) => aoMudarMeio!(m),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
