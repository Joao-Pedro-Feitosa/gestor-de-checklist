# App Power Apps (Canvas) — Checklist

O código do app está em arquivos `.pa.yaml` (formato de código do Power Apps Studio):

```
powerapps/
├── App.pa.yaml                 # App.Formulas (tema, ícones, regras) e App.OnStart
├── componentes/                # 5 componentes reutilizáveis
│   ├── cmpCabecalho.pa.yaml    # cabeçalho roxo com voltar, usuário e foto
│   ├── cmpCartaoMenu.pa.yaml   # cartão branco com ícone roxo sobre lilás
│   ├── cmpSeloStatus.pa.yaml   # selo verde / vermelho / cinza / amarelo
│   ├── cmpContador.pa.yaml     # indicador numérico
│   └── cmpDialogo.pa.yaml      # janela modal (confirmações, primeiro acesso, reabertura)
└── telas/
    ├── 01-scrInicio.pa.yaml          ├── 07-scrDetalhe.pa.yaml
    ├── 02-scrUnidades.pa.yaml        ├── 08-scrOcorrencias.pa.yaml
    ├── 03-scrChecklist.pa.yaml       ├── 09-scrAdmin.pa.yaml
    ├── 04-scrRevisao.pa.yaml         ├── 10-scrAdminCadastros.pa.yaml
    ├── 05-scrEnviado.pa.yaml         └── 11-scrAdminUsuarios.pa.yaml
    └── 06-scrHistorico.pa.yaml
```

## Montagem no Power Apps Studio

1. **Crie o app** em make.powerapps.com > *Soluções* > sua solução > *Novo* > *Aplicativo* > *Aplicativo de tela*, formato **Tablet**. Em *Configurações > Exibição*, **desligue** "Ajustar à tela" (o layout é responsivo) e em *Configurações > Geral* defina **Limite de linhas de dados = 2000**.
2. **Fontes de dados** (*Dados > Adicionar dados*): SharePoint, site Checklist Infraestrutura, listas `Unidades, Categorias, Perguntas, Inspecoes, Respostas, Ocorrencias, Usuarios, Configuracoes, Auditoria` e a biblioteca `Evidencias`; depois **Office 365 Users**.
3. **Fluxo**: crie o `CK01_ServicosApp` (pasta `powerautomate`) e adicione-o em *Power Automate > Adicionar fluxo*.
4. **App**: copie `Formulas` de `App.pa.yaml` para a propriedade **App.Formulas** e `OnStart` para **App.OnStart** (sem o `=` inicial e sem a indentação).
5. **Componentes**: em *Componentes > Novo componente*, crie cada um com o nome do arquivo. Crie as propriedades personalizadas listadas em `CustomProperties` (tipo, entrada/saída/evento) e cole os controles: copie o bloco `Children` e use *Colar código* (clique direito no componente).
6. **Telas**: crie uma tela em branco com o nome indicado (ex.: `scrInicio`), clique com o botão direito na árvore e use **Colar código** com o conteúdo do arquivo. Repita na ordem dos números. Se o Studio não colar a tela inteira, cole cada item de `Children` separadamente e copie as propriedades da tela (`Fill`, `OnVisible`).
7. Defina `scrInicio` como tela inicial (já está em `App.StartScreen`) e execute *App > Executar OnStart*.
8. **Publique** e compartilhe com o grupo de membros do site.

### Se a colagem recusar algum controle

O Studio ajusta automaticamente a versão dos controles quando o arquivo não a informa. Se algum controle for recusado, insira-o manualmente com o mesmo nome e copie as fórmulas das propriedades:

| No arquivo | No Studio (Inserir) |
| --- | --- |
| `Label` | Rótulo de texto (clássico) |
| `Classic/Button`, `Classic/TextInput`, `Classic/DropDown`, `Classic/DatePicker`, `Classic/Toggle`, `Classic/Icon` | controles clássicos equivalentes |
| `Gallery` (`Vertical` / `Horizontal`) | Galeria vertical / horizontal em branco |
| `GroupContainer` (`AutoLayout` / `ManualLayout`) | Contêiner vertical ou horizontal / Contêiner |
| `AddMedia` | Mídia > Adicionar imagem (use só o botão; renomeie para `addFoto`) |
| `CanvasComponent` + `ComponentName` | o componente personalizado correspondente |

## Variáveis e coleções principais

| Nome | Conteúdo |
| --- | --- |
| `varUsuario`, `varPerfil` | Cadastro do usuário em Usuarios e perfil (Inspetor, Gestor, Administrador) |
| `varCategoria`, `varUnidade` | Categoria e unidade escolhidas |
| `varInspecao` | Inspeção em andamento (vazia até o primeiro salvamento) |
| `colRespostas` | Respostas na tela (uma linha por pergunta ativa) |
| `colFotos` | Fotos tiradas nesta sessão (enviadas ao salvar) |
| `colRespSalvas` | Respostas gravadas no SharePoint |
| `nfPeriodoAtual` | Início da janela atual da categoria (`yyyy-mm-dd`) |

## Regras implementadas

- **Status por unidade** calculado para categoria + unidade + período atual: Pendente, Em andamento, Concluído, Com problema (`scrUnidades.OnVisible`).
- **Não conforme** exige observação com o mínimo de caracteres configurado; foto opcional ou obrigatória conforme a pergunta; até `MaxFotosPorPergunta` fotos.
- **Rascunho**: só um por unidade + categoria; quem iniciou continua de onde parou (pela tela de unidades ou pelo Histórico).
- **Envio**: grava respostas, abre uma ocorrência por não conformidade (chave única) e, por último, muda o status. Se algo falhar, a inspeção continua Em andamento.
- **Depois do envio** a inspeção é somente leitura; só o administrador reabre, com motivo registrado.
- **Delegação**: todas as consultas às listas grandes (Inspecoes, Respostas, Ocorrencias) usam colunas indexadas com `=`, `<`, `>`, `StartsWith` e `||`.
