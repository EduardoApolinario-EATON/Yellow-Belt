# Power Automate Desktop — Todas as Ações

## Ação 1: Exibir Caixa de Diálogo (Entrada)

```
Categoria: Interface de Usuário
Ação: Exibir caixa de diálogo

Campos:
  - Título: Merge Ciclo PRONTO
  - Mensagem: Digite o caminho completo da pasta PRONTO
  - Tipo de entrada: Texto
  - Valor padrão: C:\Users\...\SAIDA\2026-09-08_1430\PRONTO

Resultado armazenado em variável: CaminhoPasta
```

---

## Ação 2: Inicializar Variável (Lista vazia)

```
Categoria: Variáveis
Ação: Inicializar variável

Campos:
  - Nome: CaminhosPDFs
  - Tipo: Lista
  - Valor: (deixar vazio)

Uso: vai guardar a lista de caminhos completos dos PDFs
```

---

## Ação 3: Listar Arquivos em Pasta

```
Categoria: Arquivo
Ação: Listar arquivos em pasta

Campos:
  - Pasta: %CaminhoPasta% (da Ação 1)
  - Padrão: *.pdf
  - Incluir subpastas: Não
  - Classificar por: Nome (A-Z)
  - Ordem: Crescente

Resultado armazenado em variável: ListaArquivos
```

---

## Ação 4: Para Cada (Loop)

```
Categoria: Controle de Fluxo
Ação: Para cada (For Each)

Configuração:
  - Para cada item em: %ListaArquivos%
  - Variável de iteração: CurrentItem

Dentro do loop, adicione:
  └─ Ação 4.1 (abaixo)
```

---

## Ação 4.1: Adicionar à Lista (dentro do loop)

```
Categoria: Variáveis
Ação: Adicionar a lista

Campos:
  - Lista: %CaminhosPDFs%
  - Valor: %CaminhoPasta%\%CurrentItem.Name%

Resultado: monta lista de caminhos completos tipo:
  - C:\...\SAIDA\2026-09-08_1430\PRONTO\A1_Nf_001.pdf
  - C:\...\SAIDA\2026-09-08_1430\PRONTO\A2_Nf_002.pdf
  - ... (todos em ordem alfabética)
```

*Esta ação fica DENTRO do loop "Para cada"*

---

## Ação 5: Mesclar Arquivos PDF

```
Categoria: PDF
Ação: Mesclar arquivos PDF

Campos:
  - Arquivos PDF: %CaminhosPDFs% (lista do loop)
  - Arquivo de saída: %CaminhoPasta%\_MERGE_PRONTO.pdf
  - (Deixar outras opções no padrão)

Resultado armazenado em variável: MergePDFResult

Resultado: cria o arquivo mesclado na mesma pasta PRONTO
```

---

## Ação 6: Mostrar Diálogo (Opcional)

```
Categoria: Interface de Usuário
Ação: Mostrar diálogo

Campos:
  - Título: ✅ Merge Concluído
  - Mensagem: Arquivo salvo em: %CaminhoPasta%\_MERGE_PRONTO.pdf
  - Ícone: Informações (ℹ️)
  - Botões: OK

Uso: feedback visual para o operador saber que terminou
```

---

## Fluxo Visual Resumido

```
[INÍCIO]
    ↓
[Ação 1] Entrada: CaminhoPasta
    ↓
[Ação 2] Criar lista vazia: CaminhosPDFs
    ↓
[Ação 3] Listar PDFs em %CaminhoPasta% → ListaArquivos
    ↓
[Ação 4] LOOP: Para cada arquivo em ListaArquivos
    ├─ [Ação 4.1] Adicionar caminho completo a CaminhosPDFs
    ↓
[Ação 5] Mesclar PDFs → %CaminhoPasta%\_MERGE_PRONTO.pdf
    ↓
[Ação 6] Mostrar diálogo "Concluído"
    ↓
[FIM]
```

---

## Checklist para Montar

- [ ] Ação 1: Entrada de texto criada
- [ ] Ação 2: Variável lista inicializada
- [ ] Ação 3: Listar arquivos configurada
- [ ] Ação 4: Loop "Para cada" criado
- [ ] Ação 4.1: "Adicionar a lista" dentro do loop
- [ ] Ação 5: Mesclar PDFs adicionada
- [ ] Ação 6: Diálogo de conclusão (opcional)
- [ ] Fluxo testado com ciclo real
- [ ] Operador consegue executar sem erros

---

## Dica: Se Houver Erro na Ação 3

Se listar PDFs der erro (pasta não existe ou sem permissão):

**Adicione Tratamento de Erro:**
```
Ação 3: Listar arquivos
  ├─ Sucesso → continua para Ação 4
  └─ Erro → mostrar mensagem "Pasta não encontrada"
```

No Power Automate Desktop, clique em **+** (próximo à ação) → **Adicionar ramo de exceção** (Exception)

---

## Resultado Final

Arquivo criado: `C:\...\SAIDA\2026-09-08_1430\PRONTO\_MERGE_PRONTO.pdf`

Com todos os PDFs da pasta, **em ordem alfabética** (A1, A2, ... B10, etc.)

🔒 **Tudo local. Dados seguros.**
