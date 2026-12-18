/**
 * Saldo — API para o Google Planilhas
 *
 * Como usar:
 *  1. Crie uma planilha nova no Google Planilhas.
 *  2. Extensões → Apps Script. Apague o conteúdo e cole este arquivo.
 *  3. Troque o TOKEN abaixo por um texto secreto seu (o mesmo que vai no app).
 *  4. Implantar → Nova implantação → tipo "App da Web".
 *     Executar como: Eu  |  Quem pode acessar: Qualquer pessoa
 *  5. Autorize e copie a URL que termina em /exec. Cole no app (aba Mais).
 *
 * Sempre que alterar este código, faça Implantar → Gerenciar implantações →
 * editar (lápis) → Versão: Nova versão, para a mesma URL passar a usar o código novo.
 */

const TOKEN = 'TROQUE-POR-UM-TEXTO-SECRETO';

// Versão do script (o app avisa se a sua planilha estiver com uma versão antiga).
const VERSAO = 2;

const ESTRUTURA = {
  Transacoes: {
    chave: 'transacoes',
    colunas: ['id', 'data', 'descricao', 'valor', 'tipo', 'categoria', 'conta', 'origem', 'obs', 'mes',
      'banco', 'meio', 'parcela', 'parcelaNum', 'parcelaTotal', 'grupo'],
    datas: ['data'],
    moedas: ['valor'],
    numeros: ['parcelaNum', 'parcelaTotal'],
  },
  Previstos: {
    chave: 'previstos',
    colunas: ['id', 'descricao', 'valor', 'tipo', 'categoria', 'dia', 'recorrente', 'mes', 'mesFim', 'mesesPagos',
      'banco', 'meio', 'parcela', 'parcelaNum', 'parcelaTotal', 'grupo'],
    datas: [],
    moedas: ['valor'],
    numeros: ['dia', 'parcelaNum', 'parcelaTotal'],
  },
  Orcamentos: {
    chave: 'orcamentos',
    colunas: ['categoria', 'limite'],
    datas: [],
    moedas: ['limite'],
    numeros: [],
  },
  Cartoes: {
    chave: 'cartoes',
    colunas: ['banco', 'limite'],
    datas: [],
    moedas: ['limite'],
    numeros: [],
  },
  Metas: {
    chave: 'metas',
    colunas: ['id', 'nome', 'alvo', 'atual', 'prazo'],
    datas: ['prazo'],
    moedas: ['alvo', 'atual'],
    numeros: [],
  },
};

const FORMATO_MOEDA = '"R$" #,##0.00;-"R$" #,##0.00';

function doGet(e) {
  const p = (e && e.parameter) || {};
  if (p.token !== TOKEN) return resposta_({ ok: false, erro: 'Token inválido' });

  if (p.acao === 'pull') {
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const r = { ok: true, versao: VERSAO };
    Object.keys(ESTRUTURA).forEach(function (aba) {
      r[ESTRUTURA[aba].chave] = ler_(ss, aba);
    });
    return resposta_(r);
  }
  return resposta_({ ok: true, versao: VERSAO, mensagem: 'API Saldo ativa' });
}

function doPost(e) {
  let corpo;
  try {
    corpo = JSON.parse(e.postData.contents);
  } catch (err) {
    return resposta_({ ok: false, erro: 'JSON inválido' });
  }
  if (corpo.token !== TOKEN) return resposta_({ ok: false, erro: 'Token inválido' });

  const lock = LockService.getScriptLock();
  lock.waitLock(30000);
  try {
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const gravados = {};
    Object.keys(ESTRUTURA).forEach(function (aba) {
      const dados = corpo[ESTRUTURA[aba].chave];
      if (Array.isArray(dados)) {
        escrever_(ss, aba, dados);
        gravados[ESTRUTURA[aba].chave] = dados.length;
      }
    });
    garantirResumo_(ss);
    return resposta_({ ok: true, gravados: gravados, em: new Date().toISOString() });
  } catch (err) {
    return resposta_({ ok: false, erro: String(err) });
  } finally {
    lock.releaseLock();
  }
}

function aba_(ss, nome) {
  const cols = ESTRUTURA[nome].colunas;
  let sh = ss.getSheetByName(nome);
  if (!sh) sh = ss.insertSheet(nome);
  sh.getRange(1, 1, 1, cols.length).setValues([cols]).setFontWeight('bold').setBackground('#e8f3f1');
  sh.setFrozenRows(1);
  return sh;
}

/** Substitui o conteúdo da aba pelos dados enviados pelo app. */
function escrever_(ss, nome, dados) {
  const est = ESTRUTURA[nome];
  const cols = est.colunas;
  const sh = aba_(ss, nome);

  const ultimaLinha = sh.getLastRow();
  if (ultimaLinha > 1) {
    sh.getRange(2, 1, ultimaLinha - 1, Math.max(cols.length, sh.getLastColumn())).clearContent();
  }
  if (!dados.length) return;

  cols.forEach(function (c, i) {
    const faixa = sh.getRange(2, i + 1, dados.length, 1);
    if (est.datas.indexOf(c) >= 0) faixa.setNumberFormat('dd/mm/yyyy');
    else if (est.moedas.indexOf(c) >= 0) faixa.setNumberFormat(FORMATO_MOEDA);
    else if (est.numeros.indexOf(c) >= 0) faixa.setNumberFormat('0');
    else faixa.setNumberFormat('@'); // texto puro (evita "2026-12" virar data)
  });

  const linhas = dados.map(function (obj) {
    return cols.map(function (c) {
      const v = obj[c];
      if (v === undefined || v === null || v === '') return '';
      if (est.datas.indexOf(c) >= 0) return paraData_(v);
      if (est.moedas.indexOf(c) >= 0 || est.numeros.indexOf(c) >= 0) return Number(v) || 0;
      if (typeof v === 'boolean') return v ? 'sim' : 'nao';
      return String(v);
    });
  });
  sh.getRange(2, 1, linhas.length, cols.length).setValues(linhas);
}

function paraData_(v) {
  const m = String(v).match(/^(\d{4})-(\d{2})-(\d{2})/);
  if (!m) return '';
  return new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]));
}

/** Lê a aba como lista de objetos (para o app baixar). */
function ler_(ss, nome) {
  const sh = ss.getSheetByName(nome);
  if (!sh || sh.getLastRow() < 2) return [];
  const valores = sh.getRange(1, 1, sh.getLastRow(), sh.getLastColumn()).getValues();
  const cab = valores.shift().map(String);
  const tz = Session.getScriptTimeZone();
  return valores
    .filter(function (l) { return l.some(function (c) { return c !== ''; }); })
    .map(function (l) {
      const o = {};
      cab.forEach(function (c, i) {
        let v = l[i];
        if (v instanceof Date) v = Utilities.formatDate(v, tz, 'yyyy-MM-dd');
        o[c] = v;
      });
      return o;
    });
}

/** Cria a aba Resumo com tabelas automáticas (só na primeira vez). */
function garantirResumo_(ss) {
  if (ss.getSheetByName('Resumo')) return;
  const sh = ss.insertSheet('Resumo', 0);
  sh.getRange('A1').setValue('Entradas e saídas por mês').setFontWeight('bold');
  sh.getRange('A2').setFormula(
    '=IFERROR(QUERY(Transacoes!A1:J,"select J, sum(D) where J <> \'\' and F <> \'Pagamento de fatura\' group by J pivot E order by J desc label J \'Mês\'",1),"Sem dados ainda")'
  );
  sh.getRange('F1').setValue('Gastos por categoria em cada mês').setFontWeight('bold');
  sh.getRange('F2').setFormula(
    '=IFERROR(QUERY(Transacoes!A1:J,"select F, sum(D) where E = \'saida\' and F <> \'Pagamento de fatura\' group by F pivot J label F \'Categoria\'",1),"Sem dados ainda")'
  );
  sh.getRange('B:D').setNumberFormat(FORMATO_MOEDA);
  sh.getRange('G:Z').setNumberFormat(FORMATO_MOEDA);
  sh.setColumnWidth(6, 180);
}

function resposta_(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj)).setMimeType(ContentService.MimeType.JSON);
}
