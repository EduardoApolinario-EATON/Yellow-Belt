# Power Automate Desktop — Merge um Clique

## Objetivo
Operador fornece o **caminho da pasta PRONTO** → PAD mescla todos os PDFs → salva como `_MERGE_PRONTO.pdf`

---

## Fluxo (Passo a Passo)

### 1. **Criar um Fluxo de Desktop novo**
- Abrir Power Automate Desktop
- **Novo fluxo de nuvem** (cloud flow) ou **Desktop flow** (RPA)
- Nome: `Merge Ciclo PRONTO`

### 2. **Adicionar Entrada: Caminho da Pasta PRONTO**

**Ação:** Entradas (Inputs) → `Texto` 
- **Label:** `Caminho da pasta PRONTO`
- **Variável:** `CaminhoPasta`
- **Exemplo:** `C:\Users\...\SAIDA\2026-09-08_1430\PRONTO`
- **Obrigatório:** Sim

```
Entrada de Texto:
  - Pergunta: "Caminho completo da pasta PRONTO"
  - Variável: %CaminhoPasta%
```

---

### 3. **Listar Arquivos da Pasta**

**Ação:** Arquivo → `Listar arquivos em pasta`
- **Pasta:** `%CaminhoPasta%`
- **Incluir subpastas:** Não
- **Filtro:** `*.pdf` (apenas PDFs)
- **Ordem:** A-Z (alfabética)
- **Armazenar em:** `ListaArquivos`

```
Listar Arquivos:
  Pasta: %CaminhoPasta%
  Padrão: *.pdf
  Ordenar por: Nome (A-Z)
  Resultado → %ListaArquivos%
```

---

### 4. **Preparar Lista de Caminhos Completos**

**Ação:** Variáveis → `Inicializar variável`
- **Nome:** `CaminhosPDFs`
- **Tipo:** `Lista`
- **Valor:** (vazio, será preenchido abaixo)

**Ação:** Loop → `Para cada` (para cada arquivo em ListaArquivos)
```
Para cada arquivo em %ListaArquivos%:
  %CaminhoPasta%\%CurrentItem.Name%
  → Adicionar à lista %CaminhosPDFs%
```

**Resultado:** `%CaminhosPDFs%` = lista com caminhos completos de todos os PDFs

---

### 5. **Mesclar os PDFs (Ação Nativa do PAD)**

**Ação:** PDF → `Mesclar arquivos PDF`
- **Arquivos PDF:** `%CaminhosPDFs%` (lista do passo anterior)
- **Arquivo de saída:** `%CaminhoPasta%\_MERGE_PRONTO.pdf`
- **Resultado → MergePDFResult**

```
Mesclar PDFs:
  Entrada: %CaminhosPDFs%
  Saída: %CaminhoPasta%\_MERGE_PRONTO.pdf
```

---

### 6. **Mensagem de Conclusão (Opcional)**

**Ação:** Exibir mensagem → `Mostrar diálogo`
- **Título:** ✅ Merge Concluído
- **Mensagem:** `Arquivo salvo em: %CaminhoPasta%\_MERGE_PRONTO.pdf`
- **Botões:** OK

---

## Como o Operador Usa

1. **Abrir** Power Automate Desktop
2. **Selecionar** o fluxo `Merge Ciclo PRONTO`
3. **Clicar** no botão **Executar** (▶)
4. **Colar** (ou digitar) o caminho: `C:\Users\...\SAIDA\2026-09-08_1430\PRONTO`
   - Dica: operador pode fazer Shift+Right-Click na pasta → "Copiar como caminho"
5. **Confirmar**
6. ✅ **PDF mesclado aparece** em segundos

---

## Alternativa: Botão no Report (Power BI)

Se quiser que **o operador clique direto no report**, use:

**Power BI → botão no relatório → Power Automate Cloud Flow (trigger manual) → chama o Desktop Flow (RPA)**

Nesse caso:
- Botão no report passa o ciclo automaticamente
- Desktop Flow recebe o caminho e executa merge
- Mais integrado, mas depende de Cloud Flow

Para simplicidade, recomendo **direto no PAD** (sem Cloud intermediário).

---

## Checklist

- [ ] Fluxo de Desktop criado
- [ ] Entrada de texto (caminho pasta) configurada
- [ ] Listar PDFs (filtro *.pdf, ordenação A-Z)
- [ ] Loop para montar lista de caminhos
- [ ] Ação "Mesclar PDFs" adicionada
- [ ] Arquivo de saída com nome `_MERGE_PRONTO.pdf`
- [ ] Teste com um ciclo real
- [ ] Operador consegue executar (permissões, pasta acessível)

---

## Dica de Segurança

✅ **Tudo roda LOCAL** (Windows machine, nenhum arquivo sai da rede)
✅ **Nenhum download** necessário (PDF merge é ação nativa do PAD)
✅ **Dados fiscais protegidos** (não passa por nenhum serviço online)
