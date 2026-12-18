# Saldo — app Flutter

**Saldo** é um app de organização financeira pessoal para Android e iPhone, com:

- **Importação de extratos** OFX (1.x e 2.x/XML), XML e CSV — testado com os layouts de **Nubank** (conta e cartão), **Itaú**, **Santander** e **Inter**. Detecta o banco, evita duplicados ao importar o mesmo período de novo e deixa você revisar antes de salvar.
- **Categorização automática** por palavras-chave (iFood → Alimentação, Posto → Transporte, Netflix → Assinaturas…). Ao corrigir uma categoria, marque *"Lembrar para lançamentos parecidos"* e o app cria a regra sozinho.
- **Resumo do mês**: saldo, entradas × saídas, gráfico de pizza por categoria e barras dos últimos 6 meses.
- **Previsto do mês**: cadastre todas as entradas e saídas esperadas (salário, aluguel, faculdade, contas), com opção de repetir todo mês. Marque como pago/recebido e veja quanto ainda falta e a projeção de fim de mês.
- **Orçamento por categoria** com alerta a partir de 80% e **metas de economia** com cálculo de quanto guardar por mês.
- **Lançamento manual** (gastos em dinheiro etc.).
- **Google Planilhas**: sincronização automática para uma planilha sua (abas Transacoes, Previstos, Orcamentos, Metas e Resumo com tabelas prontas) e opção de baixar os dados de volta (troca de celular).

Os dados ficam salvos no próprio celular; a planilha é o backup/visualização.

---

## Identidade visual

Conceito **fintech minimalista**: fundo off-white, cards brancos com borda discreta e sombra muito suave, verde escuro como cor de confiança e muito espaço em branco.

| Token | Cor | Uso |
|---|---|---|
| Fundo | `#F7F9F7` | fundo das telas |
| Primária | `#176B50` | marca, cartão de saldo, botões, receitas |
| Primária clara | `#DDF2E6` | destaques positivos, seleção, ícones de menu |
| Texto | `#18231E` | textos e valores de despesa |
| Texto secundário | `#5B6862` | rótulos, legendas, barras de despesa nos gráficos |
| Borda | `#E5EBE7` | contorno de cards e campos |
| Alerta | `#B4533F` | só para saldo negativo, limite estourado e excluir |

- **Tipografia:** Inter (embutida no app, em `assets/fonts/`), com valores em algarismos tabulares e centavos menores.
- **Ícones:** Lucide (fonte reduzida aos ícones usados, `lib/tema/icones.dart`).
- **Logotipo:** "saldo" em Inter Bold minúsculo + um ponto verde — o *ponto de equilíbrio* (`SaldoLogo`). O ícone do app usa o mesmo "s." sobre o verde da marca.
- **Design system:** `lib/tema/saldo_tema.dart` (cores, tema dos componentes) e `lib/telas/comum.dart` (SaldoCard, Valor, MesSeletor, BarraProgresso, BotaoIcone, IconeCategoria…).

## Banco, tipo de transação, parcelas e cartões

- **Banco e tipo:** ao importar, o app lê o banco (OFX, nome do arquivo ou cabeçalho do CSV) e o tipo de cada linha: *Itaú Crédito, Itaú Pix, Itaú Débito*, Boleto, TED/DOC, Dinheiro. Na prévia da importação você pode trocar o banco do arquivo, marcar "é fatura de cartão" e tocar no tipo de qualquer linha.
- **Parcelas:** descrições como `Parcela 3/10`, `3 de 10` ou `LOJA 03/10` (em compras no crédito) viram compras parceladas. As parcelas que faltam são criadas em **Previsto** nos meses seguintes. Ao importar a fatura do mês seguinte, a parcela prevista é substituída pela real.
- **Cartões:** na tela **Início**, cada banco com compras no crédito ganha um cartão com a cor do banco. Toque nele (ou em "+ Cartão") para definir o limite. *Usado = compras no crédito do mês + parcelas futuras já identificadas.*
- **Planilha:** o `apps_script/Code.gs` mudou (novas colunas e aba `Cartoes`). Cole o código novo e publique uma **nova versão** da implantação.

## 1. Rodar o app

Pré-requisito: [Flutter](https://docs.flutter.dev/get-started/install) instalado (`flutter doctor` sem erros) e um celular Android com depuração USB ou um emulador.

```bash
cd financas_app

# gera as pastas android/ e ios/ (não sobrescreve lib/ nem pubspec.yaml)
flutter create . --org com.nauber --project-name financas_app --platforms android,ios

flutter pub get
flutter test        # roda os testes do importador com os arquivos de exemplos/
flutter run         # instala e abre no celular/emulador
```

### Permissão de internet (Android, versão release)

Abra `android/app/src/main/AndroidManifest.xml` e adicione, logo acima de `<application`:

```xml
<uses-permission android:name="android.permission.INTERNET"/>
```

(No modo debug já funciona sem isso, mas o APK final precisa.)

### Gerar o APK para instalar

```bash
flutter build apk --release
```

Antes, gere o ícone com `dart run flutter_launcher_icons`. O arquivo fica em `build/app/outputs/flutter-apk/app-release.apk` — mande para o celular e instale.

---

## 2. Conectar ao Google Planilhas

1. Crie uma planilha nova em [sheets.google.com](https://sheets.google.com).
2. Menu **Extensões → Apps Script**.
3. Apague o que estiver lá e cole o conteúdo de `apps_script/Code.gs`.
4. Na linha `const TOKEN = '...'`, coloque um texto secreto seu (ex.: `minha-senha-financas-2026`). Salve.
5. **Implantar → Nova implantação** → engrenagem → **App da Web**.
   - Executar como: **Eu**
   - Quem pode acessar: **Qualquer pessoa**
6. Clique em Implantar, autorize com sua conta Google (em "app não verificado", clique em *Avançado → Acessar*; o script é seu).
7. Copie a **URL do app da Web** (termina em `/exec`).
8. No app: aba **Mais → Google Planilhas**, cole a URL e o mesmo token, toque em **Salvar e testar**.

Pronto: a cada alteração o app envia tudo para a planilha (alguns segundos depois). Na aba **Resumo** da planilha aparecem tabelas por mês e por categoria.

> **Segurança:** quem tiver a URL **e** o token consegue ler e escrever na planilha. Não compartilhe os dois juntos. Se precisar, troque o token no script (e faça uma *nova versão* da implantação) e no app.

> **Alterou o Code.gs?** Vá em *Implantar → Gerenciar implantações → lápis → Versão: Nova versão*. Assim a URL continua a mesma.

---

## 3. Como exportar o extrato em cada banco

Os menus mudam com frequência; procure por **"Exportar extrato"**, **"OFX"** ou **"Money/Quicken"**:

| Banco | Onde costuma ficar | Formato recomendado |
|---|---|---|
| Nubank | App → conta ou cartão → extrato/fatura → exportar (geralmente chega por e-mail) | OFX ou CSV |
| Itaú | Internet banking (computador) → Extrato → Salvar em outros formatos | OFX |
| Santander | Internet banking → Conta corrente → Extrato → Exportar | OFX |
| Inter | App/Internet banking → Extrato → Exportar | OFX ou CSV |

Depois é só abrir o app → **Lançamentos → ícone de upload** (ou **Mais → Importar extrato**) e escolher o arquivo. Pode importar o mesmo período mais de uma vez: o app reconhece o que já existe.

**Fatura do cartão:** o pagamento da fatura vai para a categoria *Pagamento de fatura*, que **não entra nos totais** — assim as compras do cartão não são contadas duas vezes (na compra e no pagamento).

---

## 4. Estrutura do código

```
lib/
  main.dart                    navegação (5 abas) e tema
  estado.dart                  dados, cálculos, salvamento e sincronização
  modelos.dart                 Transacao, Previsto, Meta, Categoria, Regra (+ regras padrão)
  servicos/
    importador.dart            leitura de OFX / XML / CSV
    categorizador.dart         categorização por palavra-chave
    planilha_sync.dart         chamadas ao Apps Script
  telas/
    resumo_tela.dart           saldo, previsto, alertas, gráficos
    lancamentos_tela.dart      lista com busca e filtros
    transacao_form.dart        criar/editar lançamento (e aprender regra)
    importar.dart              escolher arquivo e revisar antes de importar
    previsto_tela.dart         entradas/saídas previstas do mês
    metas_tela.dart            orçamento por categoria e metas
    mais_tela.dart             planilha, regras e categorias
  util/formatos.dart           moeda, datas, parse de valores
  tema/saldo_tema.dart         design system (cores e componentes)
  tema/icones.dart             ícones Lucide
apps_script/Code.gs            API da planilha
exemplos/                      extratos de exemplo para testar
test/importador_test.dart      testes do importador
```

Ideias para evoluir: login com Google (OAuth) no lugar do token, notificações de contas a vencer, divisão de despesas compartilhadas, widget na tela inicial.
