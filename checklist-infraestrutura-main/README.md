# Gestor de Checklist — Inspeções de Infraestrutura

Sistema corporativo para inspeções periódicas de infraestrutura nas unidades da empresa, feito com **Power Apps (Canvas)**, **SharePoint Online** e **Power Automate**.

Colaboradores fazem checklists de **Sala de reunião** (diário), **Relógio de ponto** e **TVs corporativas** (a cada 2 dias) nas unidades Anápolis, Goiânia, Pirenópolis, Teresópolis e Rio Quente. Cada não conformidade vira uma ocorrência com acompanhamento até a resolução, e o Time de Serviços é avisado por e-mail e Teams.

## Estrutura

| Pasta | Conteúdo |
| --- | --- |
| [`docs/`](docs/) | Planejamento da solução (arquitetura, listas, relacionamentos, telas, navegação, regras) e guia de implantação |
| [`sharepoint/`](sharepoint/) | Script PnP PowerShell que cria o site, as listas, permissões e dados iniciais |
| [`powerapps/`](powerapps/) | Código do app em `.pa.yaml`: tema, 5 componentes e 11 telas |
| [`powerautomate/`](powerautomate/) | Passo a passo e expressões dos 5 fluxos |

## Implantação em 4 passos

1. **SharePoint** — rode `sharepoint/Provisionar-ChecklistInfra.ps1` ([instruções](sharepoint/README.md)).
2. **Fluxo CK01** — crie o `CK01_ServicosApp` ([instruções](powerautomate/CK01_ServicosApp.md)); o app depende dele.
3. **App** — monte o Canvas App a partir de `powerapps/` ([instruções](powerapps/README.md)).
4. **Demais fluxos** — CK02 a CK05 ([instruções](powerautomate/README.md)).

O roteiro completo, com a lista de verificação de cada etapa, está em [`docs/implantacao.md`](docs/implantacao.md).

## Identidade visual

Roxo institucional `#762678`, fundo `#F3F3F3`, cartões brancos com cantos arredondados, ícones roxos sobre lilás `#F1E6F1`, fonte Segoe UI. Status: verde Concluído, vermelho Com problema, cinza Pendente, amarelo Em andamento.
