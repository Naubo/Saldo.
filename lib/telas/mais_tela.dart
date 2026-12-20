import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../estado.dart';
import '../modelos.dart';
import '../servicos/planilha_sync.dart';
import '../util/formatos.dart';
import '../tema/icones.dart';
import '../tema/saldo_tema.dart';
import 'comum.dart';
import 'exportar.dart';
import 'importar.dart';

class MaisTela extends StatefulWidget {
  const MaisTela({super.key});

  @override
  State<MaisTela> createState() => _MaisTelaState();
}

class _MaisTelaState extends State<MaisTela> {
  late final TextEditingController _url;
  late final TextEditingController _token;
  bool _auto = true;
  bool _ocultarToken = true;

  @override
  void initState() {
    super.initState();
    final e = context.read<AppEstado>();
    _url = TextEditingController(text: e.planilhaUrl);
    _token = TextEditingController(text: e.planilhaToken);
    _auto = e.syncAutomatica;
  }

  @override
  void dispose() {
    _url.dispose();
    _token.dispose();
    super.dispose();
  }

  String _limpar(Object err) => err.toString().replaceFirst('Exception: ', '');

  Future<void> _salvarETestar() async {
    final e = context.read<AppEstado>();
    final url = _url.text.trim();
    if (url.isNotEmpty && !url.startsWith('https://script.google.com/')) {
      avisar(context, 'A URL deve começar com https://script.google.com/ e terminar em /exec');
      return;
    }
    e.configurarPlanilha(url: url, token: _token.text, automatica: _auto);
    if (url.isEmpty) {
      avisar(context, 'Integração com a planilha desativada.');
      return;
    }
    try {
      final r = await PlanilhaSync.testar(url, _token.text.trim());
      final versao = (r['versao'] is num) ? (r['versao'] as num).toInt() : 1;
      if (mounted) {
        avisar(
          context,
          versao < 2
              ? 'Conectado, mas o Code.gs está desatualizado. Cole o novo código e publique uma nova versão (banco, tipo, parcelas e cartões).'
              : 'Conectado à planilha! ✅',
        );
      }
    } catch (err) {
      if (mounted) avisar(context, 'Não conectou: ${_limpar(err)}');
    }
  }

  Future<void> _enviar() async {
    try {
      final msg = await context.read<AppEstado>().sincronizar();
      if (mounted) avisar(context, msg);
    } catch (err) {
      if (mounted) avisar(context, 'Falha: ${_limpar(err)}');
    }
  }

  Future<void> _baixar() async {
    final ok = await confirmar(
      context,
      'Baixar da planilha?',
      'Os lançamentos, previstos, orçamentos e metas deste celular serão SUBSTITUÍDOS pelo que está na planilha.',
      ok: 'Baixar',
    );
    if (!ok || !mounted) return;
    try {
      final msg = await context.read<AppEstado>().baixarDaPlanilha();
      if (mounted) avisar(context, msg);
    } catch (err) {
      if (mounted) avisar(context, 'Falha: ${_limpar(err)}');
    }
  }

  void _ajuda() {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Conectar ao Google Planilhas'),
        content: const SingleChildScrollView(
          child: Text(
            '1. Crie uma planilha nova no Google Planilhas.\n'
            '2. Menu Extensões → Apps Script.\n'
            '3. Apague o conteúdo e cole o arquivo Code.gs que veio com o app.\n'
            '4. Na linha TOKEN, troque pelo texto secreto que quiser.\n'
            '5. Clique em Implantar → Nova implantação → tipo "App da Web".\n'
            '6. Executar como: Eu. Quem pode acessar: Qualquer pessoa.\n'
            '7. Autorize o acesso e copie a URL que termina em /exec.\n'
            '8. Cole a URL e o mesmo token aqui e toque em "Salvar e testar".\n\n'
            'A planilha ganha as abas Transacoes, Previstos, Orcamentos, Metas e Resumo.',
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Entendi'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = context.watch<AppEstado>();
    final conectado = e.planilhaUrl.isNotEmpty;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 104),
        children: [
          const CabecalhoTela('Mais', subtitulo: 'Importação, planilha e organização'),
          const TituloSecao('Extratos'),
          SaldoCard(padding: const EdgeInsets.all(4), 
            child: ListTile(
              leading: const IconeMenu(Lucide.upload),
              title: const Text('Importar extrato'),
              subtitle: const Text('OFX, XML ou CSV — Nubank, Santander, Itaú, Inter e outros'),
              trailing: const Icon(Lucide.chevronRight, size: 18),
              onTap: () => importarArquivo(context),
            ),
          ),
          const TituloSecao('Relatórios'),
          SaldoCard(
            padding: const EdgeInsets.all(4),
            child: ListTile(
              leading: const IconeMenu(Lucide.fileText),
              title: const Text('Exportar relatório em PDF'),
              subtitle: const Text('Escolha os meses · resumo, gráficos e lançamentos'),
              trailing: const Icon(Lucide.chevronRight, size: 18),
              onTap: () => abrirExportacao(context),
            ),
          ),
          TituloSecao('Google Planilhas',
              acao: IconButton(icon: const Icon(Lucide.circleHelp), tooltip: 'Como configurar', onPressed: _ajuda)),
          SaldoCard(padding: const EdgeInsets.all(4), 
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _url,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'URL do App da Web',
                      hintText: 'https://script.google.com/macros/s/.../exec',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _token,
                    obscureText: _ocultarToken,
                    decoration: InputDecoration(
                      labelText: 'Token (o mesmo do Code.gs)',
                      suffixIcon: IconButton(
                        icon: Icon(_ocultarToken ? Lucide.eye : Lucide.eyeOff),
                        onPressed: () => setState(() => _ocultarToken = !_ocultarToken),
                      ),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Sincronizar automaticamente'),
                    subtitle: const Text('Envia para a planilha sempre que algo mudar'),
                    value: _auto,
                    onChanged: (v) => setState(() => _auto = v),
                  ),
                  FilledButton(onPressed: _salvarETestar, child: const Text('Salvar e testar')),
                  if (conectado) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: e.sincronizando ? null : _enviar,
                            icon: const Icon(Lucide.cloudUpload),
                            label: const Text('Enviar agora'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: e.sincronizando ? null : _baixar,
                            icon: const Icon(Lucide.cloudDownload),
                            label: const Text('Baixar'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (e.sincronizando) const LinearProgressIndicator(),
                    if (e.erroSync != null)
                      Text('Último erro: ${e.erroSync}', style: const TextStyle(color: corSaida, fontSize: 12))
                    else if (e.ultimaSync != null)
                      Text(
                        'Última sincronização: ${fmtData(e.ultimaSync!)} às '
                        '${e.ultimaSync!.hour.toString().padLeft(2, '0')}:${e.ultimaSync!.minute.toString().padLeft(2, '0')}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ],
              ),
            ),
          ),
          const TituloSecao('Organização'),
          SaldoCard(padding: const EdgeInsets.all(4), 
            child: Column(
              children: [
                ListTile(
                  leading: const IconeMenu(Lucide.tag),
                  title: const Text('Categorias e regras'),
                  subtitle: Text('${e.regras.length} regras de categorização automática'),
                  trailing: const Icon(Lucide.chevronRight, size: 18),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RegrasTela())),
                ),
                ListTile(
                  leading: const IconeMenu(Lucide.wandSparkles),
                  title: const Text('Reaplicar regras'),
                  subtitle: const Text('Recategoriza o que ficou em "Outros"'),
                  onTap: () {
                    final n = e.reaplicarRegras();
                    avisar(context, n == 0 ? 'Nada para recategorizar.' : '$n lançamento(s) recategorizado(s).');
                  },
                ),
                ListTile(
                  leading: const IconeMenu(Lucide.trash2, alerta: true),
                  title: const Text('Apagar todos os dados'),
                  subtitle: const Text('Remove lançamentos, previstos, orçamentos e metas deste celular'),
                  onTap: () async {
                    final ok = await confirmar(context, 'Apagar tudo?',
                        'Os dados deste celular serão apagados. A planilha não é alterada.', ok: 'Apagar');
                    if (ok) e.apagarTudo();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '${e.transacoes.length} lançamentos salvos neste celular',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      )),
    );
  }
}

class RegrasTela extends StatelessWidget {
  const RegrasTela({super.key});

  Future<void> _novaRegra(BuildContext context) async {
    final e = context.read<AppEstado>();
    final palavra = TextEditingController();
    String categoria = 'Outros';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: const Text('Nova regra'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: palavra,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Se a descrição tiver...',
                  hintText: 'ex.: drogasil',
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: IconeCategoria(categoria),
                title: const Text('...vai para a categoria'),
                subtitle: Text(categoria),
                onTap: () async {
                  final cat = await showModalBottomSheet<String>(
                    context: c,
                    showDragHandle: true,
                    builder: (b) => SafeArea(
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final x in e.categorias)
                            ListTile(
                              leading: IconeCategoria(x.nome),
                              title: Text(x.nome),
                              onTap: () => Navigator.pop(b, x.nome),
                            ),
                        ],
                      ),
                    ),
                  );
                  if (cat != null) setD(() => categoria = cat);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Criar')),
          ],
        ),
      ),
    );
    if (ok == true && palavra.text.trim().isNotEmpty) {
      final n = e.aprenderRegra(palavra.text, categoria);
      if (context.mounted) avisar(context, 'Regra criada. $n lançamento(s) atualizado(s).');
    }
  }

  Future<void> _novaCategoria(BuildContext context) async {
    final e = context.read<AppEstado>();
    final nome = TextEditingController();
    var tipo = TipoCategoria.saida;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: const Text('Nova categoria'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nome,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Nome', hintText: 'ex.: Pets'),
              ),
              const SizedBox(height: 12),
              SegmentedButton<TipoCategoria>(
                segments: const [
                  ButtonSegment(value: TipoCategoria.saida, label: Text('Gasto')),
                  ButtonSegment(value: TipoCategoria.entrada, label: Text('Receita')),
                  ButtonSegment(value: TipoCategoria.ambos, label: Text('Ambos')),
                ],
                selected: {tipo},
                onSelectionChanged: (s) => setD(() => tipo = s.first),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Criar')),
          ],
        ),
      ),
    );
    if (ok == true) e.adicionarCategoria(nome.text, tipo);
  }

  @override
  Widget build(BuildContext context) {
    final e = context.watch<AppEstado>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Categorias e regras'),
        actions: [
          PopupMenuButton<int>(
            onSelected: (v) async {
              if (v == 1) _novaCategoria(context);
              if (v == 2) {
                final ok = await confirmar(context, 'Restaurar regras padrão?',
                    'Suas regras personalizadas serão substituídas pelas regras originais.');
                if (ok) e.restaurarRegrasPadrao();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 1, child: Text('Nova categoria')),
              PopupMenuItem(value: 2, child: Text('Restaurar regras padrão')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _novaRegra(context),
        icon: const Icon(Lucide.plus),
        label: const Text('Regra'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'As regras são testadas de cima para baixo; a primeira que encontrar a palavra na descrição define a categoria. '
              'Deslize para o lado para apagar.',
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in e.categorias)
                  Chip(
                    avatar: Icon(iconeCategoria(c.nome), size: 16, color: Color(c.cor)),
                    label: Text(c.nome, style: const TextStyle(fontSize: 12)),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ),
          const Divider(height: 24),
          for (final r in e.regras)
            Dismissible(
              key: ObjectKey(r),
              direction: DismissDirection.endToStart,
              background: Container(
                color: corSaida,
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                child: const Icon(Lucide.trash2, color: Colors.white),
              ),
              onDismissed: (_) => e.removerRegra(r),
              child: ListTile(
                dense: true,
                leading: Icon(iconeCategoria(r.categoria), color: e.corCategoria(r.categoria)),
                title: Text('"${r.palavra}"'),
                trailing: Text(r.categoria),
              ),
            ),
        ],
      ),
    );
  }
}
