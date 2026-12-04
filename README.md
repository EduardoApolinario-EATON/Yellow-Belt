# Power BI - Expedicao

Projetos Power BI (PBIP) da expedicao. A fonte oficial do modelo permanece em `mobility-powerbi-architecture`, diretorio `reports/EXPEDICAO_AFT/`. Esta pasta e copia de referencia para revisao da documentacao; nao manter duas linhas de desenvolvimento do mesmo modelo.

## Conteudo

- [EXPEDICAO - VALINHOS](EXPEDICAO%20-%20VALINHOS/): versao atual.
  - [EXPEDICAO - VALINHOS.pbip](EXPEDICAO%20-%20VALINHOS/EXPEDICAO%20-%20VALINHOS.pbip): ponto de abertura do projeto.
  - `EXPEDICAO - VALINHOS.Report/`: paginas e visuais em JSON e recursos estaticos.
  - `EXPEDICAO - VALINHOS.SemanticModel/`: tabelas, consultas M, medidas/colunas DAX e relacionamentos em TMDL.
  - [NotasFiscais.tmdl](EXPEDICAO%20-%20VALINHOS/EXPEDICAO%20-%20VALINHOS.SemanticModel/definition/tables/NotasFiscais.tmdl): classificacao, ordem e nomes dos PDFs.
  - [LOGICA_DO_REPORT.md](EXPEDICAO%20-%20VALINHOS/LOGICA_DO_REPORT.md): logica das paginas do report.
- [legado_Modelo_Expedicao](legado_Modelo_Expedicao/): modelo anterior, mantido como historico.
- [contextos](contextos/): contextos de apoio (merge de PDFs).

## Como consultar

Abrir/publicar o PBIP exige Power BI Desktop compativel em Windows e acessos corporativos. Atualizacao dos dados depende de dataflows e SharePoint; o projeto textual nao e um snapshot de dados nem um export de Power Automate.

Nao versionar caches `.pbi/cache.abf`, `.pbi/localSettings.json`, credenciais, dados fiscais ou configuracoes locais.
