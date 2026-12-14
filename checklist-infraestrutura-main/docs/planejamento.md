# Planejamento da solução

Canvas App responsivo sobre 9 listas e 1 biblioteca do SharePoint, com 5 fluxos do Power Automate, usando apenas conectores padrão do Microsoft 365.

## 1. Arquitetura

```mermaid
flowchart TB
    U["Colaboradores<br/>celular, tablet ou computador<br/>login Microsoft 365"] -->|acessam| A
    A["Power Apps Canvas: Checklist<br/>11 telas · 5 componentes · Power Fx<br/>Office 365 Users"]
    A -->|lê e grava| S["SharePoint Online<br/>9 listas + biblioteca Evidencias<br/>controle de versão"]
    A -->|fotos, perfis, reabertura| F1["CK01 Serviços do app"]
    S -->|gatilhos| F["Power Automate<br/>CK02 envio · CK03 pendentes<br/>CK04 ocorrências · CK05 vencidas"]
    F1 --> S
    F --> S
    F -->|avisos| M["Outlook e Microsoft Teams<br/>Time de Serviços, inspetores, gestores"]
```

## 2. Listas do SharePoint

| Lista | Colunas principais | Índices e unicidade |
| --- | --- | --- |
| **Unidades** | Nome (Title), Localizacao, EmailsResponsaveis, Status (Operando, Em reforma, Fechada), Ativo, Ordem | Nome único |
| **Categorias** | Nome, Descricao, Icone, PeriodicidadeDias, DataBasePeriodo, EmailsNotificacao, Ordem, Ativo | Nome único |
| **Perguntas** | Descrição (Title), CategoriaID, Grupo, Ordem, Obrigatoria, PermiteFoto, FotoObrigatoriaNC, TextoAjuda, Ativo | CategoriaID, Ativo |
| **Inspecoes** | Código INS-000123, UnidadeID/Nome, CategoriaID/Nome, Periodo, ResponsavelEmail/Nome, DataInicio, DataEnvio, Status (Em andamento, Concluído, Com problema, Cancelada), contadores, ObservacoesGerais, NotificacaoEnviada, MotivoReabertura | UnidadeID, CategoriaID, Periodo, Status, DataEnvio, ResponsavelEmail |
| **Respostas** | Chave "InspecaoID-PerguntaID", InspecaoID, PerguntaID, PerguntaTexto (cópia), Grupo, Ordem, Resposta, Observacao, QtdEvidencias | Chave única; InspecaoID |
| **Ocorrencias** | Chave "RespostaID", InspecaoID, RespostaID, UnidadeID/Nome, CategoriaID/Nome, PerguntaTexto, Descricao, Responsavel, AbertaPor, DataAbertura, Status (Aberta, Em andamento, Resolvida), Tratativa, PrazoPrevisto, DataConclusao | Chave única; UnidadeID, CategoriaID, Status |
| **Usuarios** | Nome, Email, Perfil (Inspetor, Gestor, Administrador), Ativo, PrimeiroAcesso, UltimoAcesso | Email único |
| **Configuracoes** | Chave, Valor, Descricao | Chave única |
| **Auditoria** | Ação, Lista, ItemID, Usuario, DataHora, Detalhe | ItemID, DataHora |
| **Evidencias** (biblioteca) | Foto, InspecaoID, RespostaID, PerguntaID, EnviadoPor | InspecaoID, RespostaID |

Dados iniciais: 5 unidades, 3 categorias e 27 perguntas (ver `sharepoint/Provisionar-ChecklistInfra.ps1`).

## 3. Relacionamentos

```mermaid
erDiagram
    CATEGORIAS ||--o{ PERGUNTAS : "CategoriaID"
    CATEGORIAS ||--o{ INSPECOES : "CategoriaID"
    UNIDADES ||--o{ INSPECOES : "UnidadeID"
    USUARIOS ||--o{ INSPECOES : "ResponsavelEmail"
    INSPECOES ||--o{ RESPOSTAS : "InspecaoID"
    PERGUNTAS ||--o{ RESPOSTAS : "PerguntaID"
    RESPOSTAS ||--o| OCORRENCIAS : "RespostaID (se não conforme)"
    INSPECOES ||--o{ OCORRENCIAS : "InspecaoID"
    RESPOSTAS ||--o{ EVIDENCIAS : "RespostaID"
```

- Ligações por colunas **Número** indexadas (filtros delegáveis), não por colunas de Pesquisa.
- Chaves únicas impedem respostas e ocorrências duplicadas.
- Nomes de unidade, categoria e texto da pergunta são copiados no registro, então editar cadastros não altera o histórico.
- Nada é excluído: cadastros são desativados (Ativo = Não).

## 4. Telas

| Tela | Quem acessa | Conteúdo |
| --- | --- | --- |
| scrInicio | Todos | Boas-vindas, confirmação do nome no 1º acesso, NOVO CHECKLIST (cartões das categorias) e OUTROS |
| scrUnidades | Todos | Cartão por unidade: ícone de localização, status do período, última inspeção, pendências, seta |
| scrChecklist | Todos | Progresso, abas por grupo, Conforme / Não conforme / Não se aplica, observação, fotos, salvar rascunho |
| scrRevisao | Todos | Dados da inspeção, contadores, problemas, observações gerais, Enviar Checklist |
| scrEnviado | Todos | Confirmação e atalhos |
| scrHistorico | Todos | Filtros por unidade, categoria, responsável, período e status; continuar rascunho |
| scrDetalhe | Todos | Respostas, fotos ampliáveis, ocorrências; Reabrir e Cancelar rascunho (admin) |
| scrOcorrencias | Todos (gestor vê todas) | Lista e painel de tratativa |
| scrAdmin | Administrador | Indicadores, pendentes do período, responsáveis, atalhos |
| scrAdminCadastros | Administrador | Unidades, Categorias e Perguntas (incluir, editar, desativar, reordenar, obrigatoriedade) |
| scrAdminUsuarios | Administrador | Usuários, perfis e permissões; Configurações |

Componentes: cmpCabecalho, cmpCartaoMenu, cmpSeloStatus, cmpContador, cmpDialogo. Os cartões de unidade e de pergunta são modelos de galeria, porque componentes dentro de galerias limitam eventos e desempenho.

## 5. Navegação

```mermaid
flowchart LR
    I[Início] -->|cartão da categoria| U[Unidades]
    U -->|cartão da unidade| C[Checklist]
    C <-->|Revisar / Voltar| R[Revisão]
    R -->|Enviar Checklist| E[Enviado]
    E --> I
    E --> D
    I -->|OUTROS| H[Histórico]
    H -->|registro| D[Detalhe]
    H -->|Continuar rascunho| C
    I --> O[Ocorrências]
    D --> O
    I -->|só admin| A[Administração]
    A --> AC[Cadastros]
    A --> AU[Usuários e configurações]
    A --> H
    A --> O
```

## 6. Regras de negócio

### Período e status

O período é uma janela de N dias por categoria (Sala de reunião N = 1; Relógio de ponto e TVs N = 2), contada a partir de DataBasePeriodo. Início da janela = `DataBase + N × arredondar_para_baixo(dias desde a base / N)`, gravado em `Inspecoes.Periodo`.

| Situação no período atual | Status | Cor |
| --- | --- | --- |
| Nada enviado e nenhum rascunho | Pendente | Cinza |
| Rascunho e nada enviado | Em andamento | Amarelo |
| Última enviada sem não conformidades | Concluído | Verde |
| Última enviada com não conformidades | Com problema | Vermelho |

O indicador de pendências mostra as ocorrências Abertas ou Em andamento da unidade + categoria.

### Execução

1. Um rascunho por unidade + categoria; quem iniciou continua de onde parou.
2. Perguntas obrigatórias precisam de resposta para revisar.
3. "Não conforme" exige observação (mínimo configurável, padrão 10 caracteres) e libera foto; foto obrigatória quando a pergunta exigir; até 3 fotos.
4. Rascunho salvo no SharePoint ao tocar em Salvar e ao ir para a revisão.

### Envio e proteção

1. Ordem: respostas → ocorrências → status final com DataEnvio e usuário do Microsoft 365. Falhou? Continua Em andamento.
2. Depois do envio, o fluxo CK02 deixa a inspeção e as respostas somente leitura para os inspetores.
3. Só o administrador reabre, com motivo; tudo vai para Auditoria e para o histórico de versões.

### Perfis

| Perfil | Grupo do SharePoint | Pode |
| --- | --- | --- |
| Inspetor | Membros (Colaborar) | Fazer checklists, rascunhos, ver histórico e as próprias ocorrências |
| Gestor | Checklist Gestores | Tudo do inspetor + tratar todas as ocorrências |
| Administrador | Proprietários | Tudo + cadastros, usuários, configurações e reabertura |

### Ocorrências

Nascem Abertas, com o responsável da unidade e prazo padrão (3 dias). Passam a Em andamento na primeira tratativa e a Resolvida com tratativa obrigatória e DataConclusao automática. Cada mudança gera e-mail (CK04); vencidas geram lembrete diário (CK05).

## Decisões

- 13/12/2026: Sala de reunião diária; Relógio de ponto e TVs corporativas a cada 2 dias.
- 13/12/2026: avisos por e-mail e Teams para o Time de Serviços.
- 13/12/2026: não havia site SharePoint; o script cria `/sites/ChecklistInfra`.
