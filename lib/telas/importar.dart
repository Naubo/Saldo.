import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../estado.dart';
import '../servicos/importador.dart';
import '../util/formatos.dart';
import '../tema/icones.dart';
import '../tema/saldo_tema.dart';
import 'comum.dart';

Future<void> importarArquivo(BuildContext context) async {
  final e = context.read<AppEstado>();
  final res = await FilePicker.platform.pickFiles(type: FileType.any, withData: true);
  if (res == null || res.files.isEmpty) return;
  final f = res.files.single;
  Uint8List? bytes = f.bytes;
  if (bytes == null && f.path != null) bytes = await File(f.path!).readAsBytes();
  if (!context.mounted) return;
  if (bytes == null) {
    avisar(context, 'Não consegui abrir o arquivo.');
    return;
  }
  try {
    final r = Importador.ler(f.name, bytes, e.regras);
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PreviaImportacaoTela(resultado: r)));
  } catch (err) {
    if (context.mounted) {
      avisar(context, 'Não consegui ler "${f.name}": ${err.toString().replaceFirst('FormatException: ', '')}');
    }
  }
}

class PreviaImportacaoTela extends StatefulWidget {
  final ResultadoImportacao resultado;
  const PreviaImportacaoTela({super.key, required this.resultado});

  @override
  State<PreviaImportacaoTela> createState() => _PreviaImportacaoTelaState();
}

class _PreviaImportacaoTelaState extends State<PreviaImportacaoTela> {
  late List<bool> _duplicado;
  late List<bool> _marcado;

  @override
  void initState() {
    super.initState();
    final lista = widget.resultado.transacoes..sort((a, b) => b.data.compareTo(a.data));
    _duplicado = context.read<AppEstado>().marcarDuplicados(lista);
    _marcado = _duplicado.map((d) => !d).toList();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.resultado;
    final lista = r.transacoes;
    final qtd = _marcado.where((m) => m).length;
    final dups = _duplicado.where((d) => d).length;
    var ent = 0.0, sai = 0.0;
    for (var i = 0; i < lista.length; i++) {
      if (!_marcado[i]) continue;
      if (lista[i].entrada) {
        ent += lista[i].valor;
      } else {
        sai -= lista[i].valor;
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Revisar importação')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            onPressed: qtd == 0
                ? null
                : () {
                    final escolhidas = [for (var i = 0; i < lista.length; i++) if (_marcado[i]) lista[i]];
                    final n = context.read<AppEstado>().adicionarImportados(escolhidas);
                    Navigator.pop(context);
                    avisar(context, '$n lançamento(s) importado(s).');
                  },
            icon: const Icon(Lucide.circleCheck),
            label: Text('Importar $qtd lançamento(s)'),
          ),
        ),
      ),
      body: ListView.builder(
        itemCount: lista.length + 1,
        itemBuilder: (c, i) {
          if (i == 0) {
            return SaldoCard(padding: const EdgeInsets.all(4), 
              margin: const EdgeInsets.all(16),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.conta, style: Theme.of(context).textTheme.titleLarge),
                    Text('Arquivo ${r.formato}'
                        '${r.inicio != null ? ' · ${fmtData(r.inicio!)} a ${fmtData(r.fim!)}' : ''}'),
                    const SizedBox(height: 8),
                    Text('${lista.length} movimentações encontradas'),
                    if (dups > 0) Text('$dups já estavam no app (desmarcadas)'),
                    if (r.ignoradas > 0) Text('${r.ignoradas} linha(s) sem data/valor ignoradas'),
                    const Divider(),
                    LinhaValor('Entradas selecionadas', ent, cor: corEntrada),
                    LinhaValor('Saídas selecionadas', sai),
                    const SizedBox(height: 4),
                    Text(
                      'Toque na categoria para corrigir antes de importar.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            );
          }
          final k = i - 1;
          final t = lista[k];
          return CheckboxListTile(
            value: _marcado[k],
            onChanged: (v) => setState(() => _marcado[k] = v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(t.descricao, maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: Row(
              children: [
                Text(fmtData(t.data)),
                const SizedBox(width: 8),
                Flexible(
                  child: ActionChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(t.categoria, overflow: TextOverflow.ellipsis),
                    onPressed: () async {
                      final cat = await escolherCategoria(context, entrada: t.entrada, atual: t.categoria);
                      if (cat != null) setState(() => t.categoria = cat);
                    },
                  ),
                ),
                if (_duplicado[k])
                  const Padding(
                    padding: EdgeInsets.only(left: 6),
                    child: Icon(Lucide.copy, size: 16, color: SaldoCores.textoTerciario),
                  ),
              ],
            ),
            secondary: Text(
              fmtMoeda(t.valor),
              style: TextStyle(fontWeight: FontWeight.w600, color: t.entrada ? corEntrada : SaldoCores.texto),
            ),
          );
        },
      ),
    );
  }
}
