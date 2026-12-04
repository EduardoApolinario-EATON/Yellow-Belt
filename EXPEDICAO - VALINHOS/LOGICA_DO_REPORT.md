# Report EXPEDIÇÃO – VALINHOS: como os dados nascem, se combinam e aparecem

> Material de estudo baseado no modelo atual em `PBI_Atualizado/EXPEDICAO - VALINHOS.SemanticModel`.
> Leia na ordem: 1 → 2 → 3 dá a visão geral; 4 a 6 são o "como"; 8 é o guia de problemas.

---

## 1. Para que serve o report

A expedição fatura vários ciclos por dia. Para cada nota fiscal, o report responde três perguntas sem consultar outro sistema:

| Pergunta | Coluna que responde |
|---|---|
| **Pode imprimir/expedir?** | `APTA` (e `MOTIVO`, quando não) |
| **Para qual pasta/pilha vai?** | `PASTA_DESTINO` e `GUIA` |
| **Em que ordem e em qual prisma?** | `ORDEM_CLASSIFICACAO`, `SUB_LOC`, `NOME_ARQUIVO` |

Uma linha da tabela `NotasFiscais` = **uma nota fiscal**.

---

## 2. O caminho do dado (visão macro)

```mermaid
flowchart LR
    subgraph ORACLE["Oracle EBS (P188)"]
        AR[(AR - notas)]
        ONT[(ONT - pedidos)]
        WSH[(WSH - entregas)]
        CLL[(CLL - NF-e/SEFAZ)]
        INV[(INV - itens e locators)]
        MST[(Cadastros: clientes, endereços, tipos)]
    end
    subgraph DF["Dataflows Bronze (workspace 5f0e4cee)"]
        ARC[BRZ_ORACLE_AR_DOC_CUR]
        ONTC[BRZ_ORACLE_ONT_DOC_CUR]
        WSHD[BRZ_ORACLE_WSH_DOC<br/>= WSH_DOC_CUR + HST + ARCH]
        CLLT[BRZ_ORACLE_CLL_TXN]
        INVM[BRZ_ORACLE_INV_MST]
        ARM[BRZ_ORACLE_AR_MST]
        APPL[BRZ_ORACLE_APPLSYS_MST]
    end
    subgraph MODEL["Modelo semântico"]
        NF[[NotasFiscais]]
    end
    SP[(SharePoint<br/>NFS_IMPRESSAS)]
    AR --> ARC --> NF
    ONT --> ONTC --> NF
    WSH --> WSHD --> NF
    CLL --> CLLT --> NF
    INV --> INVM --> NF
    MST --> ARM --> NF
    APPL --> NF
    SP --> NF
    NF --> R[Páginas do report]
```

**Regra de ouro:** a `NotasFiscais` só fica correta se **todos** os dataflows acima estiverem atualizados **antes** do refresh do dataset. Cada fonte entrega um pedaço da nota; se uma estiver atrasada, aquele pedaço vem vazio (ver seção 8).

### 2.1 O que significam CUR, HST, DOC, MST e TXN

| Sufixo | O que guarda | Atualiza |
|---|---|---|
| `_DOC_CUR` | documentos "vivos": recentes/abertos (janela controlada pelo parâmetro `DaysText`) | várias vezes ao dia |
| `_DOC_HST` | documentos fechados antes de hoje (histórico) | 1x ao dia |
| `_DOC` | **junção** de CUR + HST (+ ARCH no WSH). Não lê o Oracle, só combina | depois do CUR |
| `_MST` | cadastros (clientes, tipos, itens, locators) | 1x ao dia |
| `_TXN` | transações dos últimos `DaysText` dias | várias vezes ao dia |

> No `DOC`, um mesmo registro pode aparecer no CUR e no HST ao mesmo tempo (sobreposição). Por isso o modelo remove duplicadas nas tabelas WSH.

---

## 3. Tabelas do modelo e de onde vêm

| Tabela no modelo | Dataflow | Filtro aplicado no modelo | Para que é usada |
|---|---|---|---|
| `RA_CUSTOMER_TRX_ALL` | `BRZ_ORACLE_AR_DOC_CUR` | nenhum | **cabeçalho da nota** (número, data, cliente, delivery, origem) – é a base |
| `RA_CUSTOMER_TRX_LINES_ALL` | `BRZ_ORACLE_AR_DOC_CUR` | nenhum | **linhas da nota**: produtos (`LINE`) e impostos (`TAX`) |
| `OE_ORDER_LINES_ALL` | `BRZ_ORACLE_ONT_DOC_CUR` | nenhum (filtra ORG 1344 na NotasFiscais) | prioridade de embarque e quantidade enviada |
| `WSH_DELIVERY_DETAILS` | `BRZ_ORACLE_WSH_DOC` | ORG `1627`, alterado nos últimos 45 dias, sem duplicadas | locator (prisma) e subinventário de cada item separado |
| `WSH_DELIVERY_ASSIGNMENTS` | `BRZ_ORACLE_WSH_DOC` | últimos 45 dias, sem duplicadas | liga o item separado à entrega |
| `WSH_NEW_DELIVERIES` | `BRZ_ORACLE_WSH_DOC` | ORG `1627`, últimos 45 dias, sem duplicadas | volume da entrega (`VOL`) |
| `CLL_F031_ELECTRONIC_TRX_ALL` | `BRZ_ORACLE_CLL_TXN` | nenhum | **status SEFAZ e chave de acesso** da NF-e |
| `MTL_ITEM_LOCATIONS` | `BRZ_ORACLE_INV_MST` | nenhum | traduz `LOCATOR_ID` → texto `STG.XXX.###` |
| `MTL_SYSTEM_ITEMS_B` | `BRZ_ORACLE_INV_MST` | nenhum | código do item (usado no SUB_LOC de óleo) |
| `RA_BATCH_SOURCES_ALL` | `BRZ_ORACLE_AR_MST` | só `BATCH_SOURCE_ID`, `NAME` | nome da origem da nota (filtro "VALI AFT…") |
| `RA_CUST_TRX_TYPES_ALL` | `BRZ_ORACLE_AR_MST` | nenhum | tipo de transação → **CFOP** |
| `HZ_CUST_ACCOUNTS`, `HZ_PARTIES` | `BRZ_ORACLE_AR_MST` | nenhum | nome do cliente e CNPJ |
| `HZ_CUST_SITE_USES_ALL`, `HZ_CUST_ACCT_SITES_ALL`, `HZ_PARTY_SITES`, `HZ_LOCATIONS` | `BRZ_ORACLE_AR_MST` | nenhum | endereço de entrega → **UF** |
| `AR_VAT_TAX_ALL_B` | `BRZ_ORACLE_AR_MST` | nenhum | códigos de imposto (identifica ICMS-ST) |
| `FND_LOOKUP_VALUES` (lido direto dentro da NotasFiscais) | `BRZ_ORACLE_APPLSYS_MST` | `LOOKUP_TYPE = XXBR8282_GFSS_TAX_ICMS_ST` | lista oficial de códigos ICMS-ST |
| `RA_ADDRESSES_ALL`, `RA_CUSTOMERS` | `BRZ_ORACLE_AR_MST` | – | carregadas, **não usadas** na NotasFiscais |
| `NFS_IMPRESSAS` | SharePoint `Expedio-Valinhos` (lista) | – | chaves já processadas/impressas (coluna `STATUS_CICLO`) |
| `Atualizacao` | gerada no modelo | – | data/hora do último refresh do dataset (Brasília) |
| `MesmaNF_OutroLocator` | gerada no modelo | – | **tabela vazia** (sem uso hoje) |

---

## 4. Como a `NotasFiscais` é montada (passo a passo)

A tabela é uma única consulta Power Query. Os passos, em linguagem simples:

### Passo 1 – Escolher as notas (a "base")
De `RA_CUSTOMER_TRX_ALL`, ficam só as notas que atendem **todas** as condições:

1. `ORG_ID = 1344` (unidade operacional Valinhos)
2. `COMPLETE_FLAG = Y` (nota completa)
3. Origem (`RA_BATCH_SOURCES_ALL.NAME`) = **"VALI AFT VENDA AUTOMATICA"** ou **"VALI AFT VENDA AUTOMATICA OLD"**
4. Tipo de transação ≠ "SI COMPL PRECO C/AR" (exclui complemento de preço)
5. UF de entrega ≠ "EX" (exclui exportação)

> Se uma nota não aparece no report, a primeira pergunta é: ela passa nesses 5 filtros? E ela está no `AR_DOC_CUR` (dentro da janela `DaysText`)?

### Passo 2 – Buscar informações em outras tabelas (joins)

Todos os joins são "à esquerda": **a nota nunca some por falta de dado complementar**, o campo só fica vazio.

| Informação | Como é buscada | Chave de ligação |
|---|---|---|
| Cliente e CNPJ | nota → `HZ_CUST_ACCOUNTS` → `HZ_PARTIES` | `SOLD_TO_CUSTOMER_ID` → `PARTY_ID` |
| CFOP | nota → `RA_CUST_TRX_TYPES_ALL.GLOBAL_ATTRIBUTE3` | `CUST_TRX_TYPE_ID` |
| UF | nota → site de entrega → `HZ_LOCATIONS.STATE` | `SHIP_TO_SITE_USE_ID` |
| Status SEFAZ e chave | nota → `CLL_F031` (registro mais recente por nota) | `CUSTOMER_TRX_ID` |
| ICMS-ST, FCP-ST | soma das linhas `TAX` com os códigos de ICMS-ST / FCP | `CUSTOMER_TRX_ID` |
| Quantidade e valor | soma das linhas `LINE` | `CUSTOMER_TRX_ID` |
| Qtd pedida | soma de `QUANTITY_ORDERED` das linhas `LINE` | `CUSTOMER_TRX_ID` |
| Qtd enviada | linha da nota → `OE_ORDER_LINES_ALL.SHIPPED_QUANTITY` (ORG 1344) | `INTERFACE_LINE_ATTRIBUTE6` = `LINE_ID` |
| Prioridade | linha da nota → `OE_ORDER_LINES_ALL.SHIPMENT_PRIORITY_CODE` (só "UNIDADE PARADA DSH", "EMBREAGENS", "DIRECT SHIPMENT") | `INTERFACE_LINE_ATTRIBUTE6` = `LINE_ID` |
| Locator (prisma) | linha da nota → `WSH_DELIVERY_DETAILS` (com assignment) → `MTL_ITEM_LOCATIONS` | `INTERFACE_LINE_ATTRIBUTE6` = `SOURCE_LINE_ID`; `LOCATOR_ID` + armazém |
| Volume | `CT_REFERENCE` (delivery) → `WSH_NEW_DELIVERIES.GLOBAL_ATTRIBUTE3` | `CT_REFERENCE` = `DELIVERY_ID` |

### Passo 3 – O caminho do locator em detalhe

É o caminho mais longo e o mais sensível (é dele que vem o `SUB_LOC`):

```mermaid
flowchart LR
    L[Linha da nota<br/>RA_CUSTOMER_TRX_LINES_ALL<br/>INTERFACE_LINE_ATTRIBUTE6] -->|= SOURCE_LINE_ID| D[Item separado<br/>WSH_DELIVERY_DETAILS<br/>LOCATOR_ID, SUBINVENTORY, RELEASED_STATUS]
    A[WSH_DELIVERY_ASSIGNMENTS] -->|só detalhes com assignment| D
    D -->|LOCATOR_ID + armazém| M[MTL_ITEM_LOCATIONS<br/>SEGMENT1.SEGMENT2.SEGMENT3]
    M --> T["LOCATOR = 'STG.XXX.###'"]
```

Por nota, o modelo agrupa todos os itens e calcula:
- `LOCATOR` (principal): o menor locator entre os itens **separados** (`RELEASED_STATUS` = Y ou C); se não houver, o menor entre todos.
- `LOC_ALL`: todos os locators distintos, separados por " | ".
- `SUBINV_ALL`, `REL_ALL`: todos os subinventários e status de separação.

> Se `LOC_ALL` estiver vazio, a nota **não encontrou nenhum item separado no WSH**. Isso é sempre um problema de dado/horário no WSH, não de regra.

---

## 5. Dicionário das colunas exibidas (origem e regra)

### 5.1 Colunas que vêm direto da fonte

| Coluna | Origem |
|---|---|
| `NF` | `RA_CUSTOMER_TRX_ALL.TRX_NUMBER` |
| `TRX_DATE` | `RA_CUSTOMER_TRX_ALL.TRX_DATE` |
| `DELIVERY` | `RA_CUSTOMER_TRX_ALL.CT_REFERENCE` |
| `TRANSP` | `RA_CUSTOMER_TRX_ALL.SHIP_VIA` |
| `PARTY_NAME` | `HZ_PARTIES.PARTY_NAME` |
| `UF` | `HZ_LOCATIONS.STATE` do endereço de entrega |
| `CFOP` | `RA_CUST_TRX_TYPES_ALL.GLOBAL_ATTRIBUTE3` |
| `CHAVE_ACESSO` | `CLL_F031_ELECTRONIC_TRX_ALL.ATTRIBUTE2` |
| `QUANTITY`, `EXTENDED_AMOUNT` | soma das linhas de produto da nota |
| `QTD_PEDIDA` | soma de `QUANTITY_ORDERED` das linhas da nota |
| `QTD_ENVIADA` | soma de `OE_ORDER_LINES_ALL.SHIPPED_QUANTITY` |
| `ICMS_ST` | soma das linhas de imposto com código ICMS-ST (vazio vira 0) |
| `FCP_ST` | soma das linhas de imposto com os IDs de FCP-ST (lista fixa no código) |
| `LOCATOR_PRINCIPAL`, `LOC_ALL`, `SUBINV_ALL`, `REL_ALL` | caminho do locator (seção 4, passo 3) |

### 5.2 Colunas calculadas (regras de negócio)

| Coluna | Regra |
|---|---|
| `STATUS_FISCAL` | status CLL `2` → **FINALIZADO**; `4` ou `6` → **CANCELADO**; sem registro no CLL → **SEM_STATUS**; outro → **ERRO** |
| `CHAVE_LEN` | quantidade de caracteres da chave (válida = 44) |
| `CASE_RILA` | `QTD_PEDIDA = QTD_ENVIADA` → **OK**; senão → **VERF_RILA** |
| `CFOP_ST` | ICMS-ST = 0 → **S_ST**; senão **C_ST** |
| `CFOP_COMPLETO` | `CFOP` + " " + `CFOP_ST` |
| `PAGA_GUIA` | UF em AC, AM, AP, RO, RR → **SIM**; UF em AL, DF, GO, MS, TO **e** ICMS-ST ≠ 0 → **SIM**; senão **NAO** |
| `GUIA` | `PAGA_GUIA` = SIM → "PAGA GUIA"; senão "NÃO PAGA" |
| `CNPJ` | `HZ_PARTIES.JGZZ_FISCAL_CODE` só com dígitos |
| **`SUB_LOC`** | ver 5.3 |
| `NOTA_MAE` | se a delivery tem mais de uma NF, as NFs que **não** são a de menor número recebem o número da menor (a "mãe") |
| `VOL` | `WSH_NEW_DELIVERIES.GLOBAL_ATTRIBUTE3`; nas notas filhas vira "0" |
| **`APTA`** | **Sim** se `STATUS_FISCAL` = FINALIZADO **e** `CASE_RILA` = OK **e** `CHAVE_LEN` = 44; senão **Nao** |
| `MOTIVO` | APTA → "OK"; chave ≠ 44 → "CHAVE INVALIDA"; RILA ok e não finalizada → "ERRO NF"; RILA não ok e finalizada → "VERIFICAR DELIVERY"; os dois errados → "ERRO DELIVERY + ERRO NF" |
| `MULTI_LOCATOR` | "Sim" se `LOC_ALL` tem mais de um locator |
| **`PASTA_DESTINO`** | ver 5.4 |
| **`ORDEM_CLASSIFICACAO`** | ver 5.5 |
| `NOME_ARQUIVO` | PAGA GUIA → `PAGA GUIA <L><ordem> - NF <nf>.pdf`; apta → `EXPEDICAO <L><ordem> - NF <nf>.pdf`; não apta → `DFE<chave>.pdf`. `<L>` = A (<10), B (<100), C (<1000), D |
| `DATA_HORA_FAT` | `CREATION_DATE` da nota convertido de UTC-5 para Brasília (UTC-3) |

### 5.3 `SUB_LOC` (o prisma)

```
SUB_LOC = BASE + " " + PRIORIDADE
```

**BASE** – a primeira regra que se aplica:
1. CFOP 5.655 ou 6.655 (óleo) → `OLEO_` + código do item
2. `GLOBAL_ATTRIBUTE19` do cabeçalho preenchido (prisma digitado) → esse valor *(hoje não é usado em Valinhos – sempre vazio)*
3. senão → `LOCATOR` (caminho WSH → `STG.XXX.###`)

**PRIORIDADE** – `SHIPMENT_PRIORITY_CODE` do pedido, se for "UNIDADE PARADA DSH", "EMBREAGENS" ou "DIRECT SHIPMENT".

| O que aparece | Significa |
|---|---|
| `STG.XXX.### DIRECT SHIPMENT` | base e prioridade encontradas |
| `STG.XXX.###` | base encontrada, pedido sem prioridade especial |
| `DIRECT SHIPMENT` (só a prioridade) | **base não encontrada**: o WSH não trouxe o item separado dessa nota |
| vazio | nem base nem prioridade |

### 5.4 `PASTA_DESTINO` (ordem de decisão)

1. `PAGA_GUIA` = SIM → **AGUARDANDO GUIA**
2. apta e CFOP de óleo → **OLEO**
3. apta → **PRONTO**
4. não apta → **EXCECAO/** + motivo (`ERRO_NF`, `VERIFICAR_DELIVERY`, `ERRO_DELIVERY_NF`, `CHAVE_INVALIDA`, `OUTROS`)

### 5.5 `ORDEM_CLASSIFICACAO` (ordem de impressão)

As notas são ordenadas por:
1. `PAGA_GUIA` (SIM primeiro)
2. prisma (`SUB_LOC`; notas filhas usam o `SUB_LOC` da nota mãe, para ficarem juntas)
3. delivery
4. número da NF

e numeradas 1, 2, 3… **sobre todas as notas carregadas** (não só as aptas). Se o conjunto de notas muda (outro refresh, mais dias), a numeração muda.

---

## 6. Colunas e medidas DAX (calculadas no modelo, depois do Power Query)

| Nome | Tipo | Regra |
|---|---|---|
| `CHAVE_44` | coluna | chave sem o prefixo "DFE" |
| `STATUS_CICLO` | coluna | chave ≠ 44 → "SEM CHAVE"; chave existe na lista SharePoint `NFS_IMPRESSAS` → "JA PROCESSADA"; senão "PENDENTE" |
| `DL_CMD` | coluna | texto fixo `*DN` (comando para etiquetas) |
| `Total do Ciclo` | medida | quantidade de notas |
| `Qtd Prontos` | medida | notas com `PASTA_DESTINO` = PRONTO |
| `Qtd Paga Guia` | medida | notas com `PASTA_DESTINO` = AGUARDANDO GUIA |
| `Qtd Oleo` | medida | notas com `PASTA_DESTINO` = OLEO |
| `Qtd Excecoes` | medida | notas com `APTA` = Nao |
| `ChavesParaCopiar` | medida | lista das chaves (44) das notas aptas, uma por linha |
| `QtdChaves` | medida | quantidade dessas chaves |
| `DIAG_*` | medidas | diagnóstico (prontas sem SUB_LOC, só com prioridade, com prisma) |

---

## 7. Páginas do report

Todas as páginas têm o filtro sincronizado de **FATURAMENTO** (`DATA_HORA_FAT`).

| Página | O que mostra | Filtros fixos |
|---|---|---|
| **Visão Geral** | cartões (Total, Prontas, Paga Guia, Óleo, Exceções) + notas por pasta e por motivo | – |
| **Lista de Impressão** | tabela na ordem de impressão (ordem, guia, NF, delivery, nota mãe, SUB_LOC, volume, cliente, UF, transp., apta, chave, ICMS-ST) + botões Power Automate (Atualizar dataset, Paga guia, Processar PDFs) | `SUB_LOC` não vazio; CFOP **não** é óleo; segmentações APTA e PAGA GUIA |
| **Monitor** | exceções: motivo, NF, delivery, status fiscal, RILA, chave, SUB_LOC, cliente, UF (cores por motivo) | – |
| **Mesma NF em Outro Locator** | notas aptas com mais de um locator (`LOC_ALL`) | `MULTI_LOCATOR` = Sim, `APTA` = Sim |
| **Óleo** | notas de óleo aptas | `APTA` = Sim, CFOP 5.655/6.655 |
| **Chaves para Download** | lista de chaves para copiar + quantidade | segmentação GUIA = "NÃO PAGA" |
| **DL Etiquetas** | tabela para etiquetas (ordem, guia, NF, SUB_LOC, chave, comando) | segmentações NF e SUB_LOC |
| **Página 1** | página de teste (2 NFs fixas) | NF em 925697, 925469 |

---

## 8. Por que o horário dos refreshes importa (e guia de problemas)

Cada parte da nota vem de um dataflow diferente. O dataset tira uma "foto" de todos no momento do refresh. Se algum ainda não tinha a informação da nota, o campo correspondente vem vazio **até o próximo refresh**.

```mermaid
sequenceDiagram
    participant O as Oracle
    participant AR as AR_DOC_CUR
    participant CLL as CLL_TXN
    participant W as WSH_DOC_CUR → WSH_DOC
    participant DS as Dataset
    O->>AR: nota faturada entra
    Note over CLL: se ainda não atualizou → nota sem status/chave
    Note over W: se ainda não atualizou → nota sem locator
    AR->>DS: refresh do dataset lê tudo
    DS-->>DS: nota aparece com campos vazios
```

**Ordem correta:** `AR_DOC_CUR`, `ONT_DOC_CUR`, `CLL_TXN`, `WSH_DOC_CUR` → depois `WSH_DOC` → por último o dataset.

### Guia rápido: sintoma → causa → onde olhar

| Sintoma no report | Causa provável | Fonte | Como confirmar |
|---|---|---|---|
| Report vazio | nenhuma nota passa nos filtros da base (seção 4, passo 1) | `AR_DOC_CUR`, `AR_MST` | contar notas por origem (`BATCH_SOURCE_ID`) e data no `RA_CUSTOMER_TRX_ALL` |
| Nota não aparece | fora da janela `DaysText` do `AR_DOC_CUR`, origem diferente de "VALI AFT…", ou UF "EX" | `AR_DOC_CUR` | procurar a NF no `RA_CUSTOMER_TRX_ALL` |
| `SEM_STATUS` + `CHAVE INVALIDA` | a NF-e ainda não está no `CLL_TXN` | `CLL_TXN` | horário do último refresh do CLL × `DATA_HORA_FAT` |
| `SUB_LOC` só com a prioridade (`LOC_ALL` vazio) | item separado não está no `WSH_DOC` | `WSH_DOC_CUR` / `WSH_DOC` | o `WSH_DOC` rodou depois do `WSH_DOC_CUR`? a delivery está no WSH? |
| `SUB_LOC` só com a prioridade em **todas as notas do dia anterior** | entrega fechada ontem saiu do CUR à meia-noite e só entra no HST no refresh diário dele | `WSH_DOC_HST` | horário do último refresh do HST × hora atual; a delivery não está nem no CUR nem no HST |
| `SUB_LOC` só com a prioridade (`LOC_ALL` preenchido) | locator não traduzido | `INV_MST` | `LOCATOR_ID` existe no `MTL_ITEM_LOCATIONS`? |
| `VERF_RILA` / `VERIFICAR DELIVERY` | qtd enviada ≠ qtd pedida, ou linha do pedido ausente | `ONT_DOC_CUR` | `QTD_PEDIDA` × `QTD_ENVIADA` da nota |
| `VOL` vazio | delivery não está no `WSH_NEW_DELIVERIES` | `WSH_DOC` | procurar o `DELIVERY` no WSH |
| Numeração/arquivos mudaram | conjunto de notas mudou entre refreshes | – | comparar `Total do Ciclo` |

---

## 9. Pontos de atenção conhecidos

- **Janela do `AR_DOC_CUR` (`DaysText`)**: o CUR publicado funciona como janela de data. Com 2 dias corridos, na segunda-feira as notas de sexta saem do report.
- **`DaysText` do `WSH_DOC_CUR` = 32**: necessário; com 0 os itens separados antes de hoje somem e o `SUB_LOC` volta a vir só com a prioridade.
- **Horário do `WSH_DOC_HST`**: precisa rodar logo após a meia-noite, antes do primeiro `WSH_DOC_CUR → WSH_DOC`. Se rodar à tarde (ex.: 17:01), as entregas fechadas no dia anterior ficam fora do CUR e do HST até esse horário.
- **`DATA_HORA_FAT`** usa conversão fixa UTC-5 → UTC-3. Se o Oracle estiver em horário de verão americano (UTC-4), a hora exibida fica 1h diferente.
- **IDs de FCP-ST** estão fixos no código; se a área fiscal criar novos códigos, o FCP-ST desses não é somado.
- **Origens aceitas** estão fixas no código ("VALI AFT VENDA AUTOMATICA" e "…OLD"); notas emitidas por outra origem não entram.
- **`MesmaNF_OutroLocator`**, `RA_ADDRESSES_ALL`, `RA_CUSTOMERS` e a **Página 1** não têm uso funcional hoje.
