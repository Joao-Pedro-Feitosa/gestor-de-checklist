# CK02_InspecaoEnviada

Roda quando uma inspeção é enviada (Status passa a **Concluído** ou **Com problema**). Envia a confirmação, avisa sobre problemas, bloqueia a edição e registra a auditoria.

## Gatilho: SharePoint — Quando um item é criado ou modificado

- Site: Checklist Infraestrutura · Lista: **Inspecoes**
- **Configurações > Condições de gatilho** (uma linha):

```
@and(or(equals(triggerBody()?['Status']?['Value'],'Concluído'),equals(triggerBody()?['Status']?['Value'],'Com problema')),equals(triggerBody()?['NotificacaoEnviada'],false))
```

- **Configurações > Controle de simultaneidade**: ligado, grau 1 (evita duas execuções para o mesmo envio).

## Passos

1. **Atualizar item** Inspecoes (ID do gatilho): NotificacaoEnviada = **Sim**. *Feito primeiro para que a condição de gatilho não dispare de novo.*
2. **Obter itens** Respostas — filtro `InspecaoID eq @{triggerBody()?['ID']}`, ordenar por `Ordem`.
3. **Filtrar matriz** (Respostas) — `item()?['Resposta']?['Value']` é igual a `Não conforme`. Chame de **Problemas**.
4. **Selecionar** a partir de Problemas:
   - `Grupo` → `item()?['Grupo']`
   - `Item verificado` → `item()?['PerguntaTexto']`
   - `Observação` → `item()?['Observacao']`
   - `Fotos` → `item()?['QtdEvidencias']`
5. **Criar tabela HTML** a partir do Selecionar (colunas automáticas).
6. **Obter item** Unidades (ID = `UnidadeID`) e **Obter item** Categorias (ID = `CategoriaID`).
7. **Obter itens** Configuracoes, filtro `Title eq 'EmailTimeServicos'` → **Compor** `EmailServicos` = `first(body('Obter_itens_Config')?['value'])?['Valor']`.
8. **Compor** `DataEnvioBR` = `formatDateTime(convertFromUtc(triggerBody()?['DataEnvio'],'E. South America Standard Time'),'dd/MM/yyyy HH:mm')`

### Confirmação ao inspetor

9. **Enviar um email (V2)** — Para: `ResponsavelEmail`; Assunto: `Checklist enviado: @{UnidadeNome} - @{CategoriaNome} (@{Title})`; Corpo (HTML):

```html
<p>Olá, @{triggerBody()?['ResponsavelNome']}.</p>
<p>Seu checklist <b>@{triggerBody()?['Title']}</b> foi registrado em @{outputs('DataEnvioBR')}.</p>
<ul>
  <li>Unidade: @{triggerBody()?['UnidadeNome']}</li>
  <li>Categoria: @{triggerBody()?['CategoriaNome']}</li>
  <li>Conformes: @{triggerBody()?['QtdConformes']} · Não conformes: @{triggerBody()?['QtdNaoConformes']} · Não se aplica: @{triggerBody()?['QtdNaoAplica']}</li>
</ul>
@{if(greater(triggerBody()?['QtdNaoConformes'],0), concat('<p>Problemas registrados:</p>', body('Criar_tabela_HTML')), '<p>Nenhum problema encontrado.</p>')}
```

### Alerta de problemas

10. **Condição**: `QtdNaoConformes` é maior que 0
    - **Compor** `Destinatarios` = `join(union(split(replace(concat(coalesce(body('Obter_item_Unidade')?['EmailsResponsaveis'],''),';',coalesce(body('Obter_item_Categoria')?['EmailsNotificacao'],''),';',coalesce(outputs('EmailServicos'),'')),' ',''),';'), createArray()), ';')`
    - **Enviar um email (V2)** — Para: `Destinatarios`; Importância: Alta; Assunto: `[Checklist] @{QtdNaoConformes} problema(s) em @{UnidadeNome} - @{CategoriaNome}`; Corpo: dados da inspeção + `body('Criar_tabela_HTML')` + "As ocorrências foram abertas e podem ser acompanhadas no app Checklist, em Ocorrências."
    - **Postar mensagem em um chat ou canal** (Teams) — Postar como: Flow bot; Postar em: Canal; Equipe e Canal do Time de Serviços (ou os IDs de Configuracoes); Mensagem: mesmo conteúdo, resumido.

### Bloqueio de edição (impede alterações silenciosas)

11. HTTP GET `_api/web/associatedmembergroup` → **Compor** `IdMembros` = `body('GET_membros')?['Id']`
12. HTTP POST `_api/web/lists/getbytitle('Inspecoes')/items(@{ID})/breakroleinheritance(copyRoleAssignments=true,clearSubscopes=true)`
13. HTTP POST `_api/web/lists/getbytitle('Inspecoes')/items(@{ID})/roleassignments/removeroleassignment(principalid=@{outputs('IdMembros')},roledefid=1073741827)`
14. HTTP POST `_api/web/lists/getbytitle('Inspecoes')/items(@{ID})/roleassignments/addroleassignment(principalid=@{outputs('IdMembros')},roledefid=1073741826)`
15. **Aplicar a cada** resposta (passo 2): repita os passos 12 a 14 trocando `Inspecoes` por `Respostas` e o ID pelo da resposta.

> Por que funciona: depois do bloqueio, membros (inspetores) só têm Leitura naquele item. Somente proprietários do site (administradores) podem alterar, e o caminho oficial é **Reabrir** no app, que restaura as permissões e registra o motivo. Como o controle de versão está ligado, qualquer alteração feita por administradores direto no SharePoint também fica no histórico de versões.

### Auditoria

16. **Criar item** Auditoria — Title: `Inspeção enviada`; Lista: `Inspecoes`; ItemID: ID; Usuario: `ResponsavelEmail`; DataHora: `utcNow()`; Detalhe: `concat(Title, ' - ', Status, ' - NC: ', QtdNaoConformes)`.

Envolva os passos em Escopos com tratamento de falha; se o bloqueio falhar, envie um e-mail ao administrador (EmailServicos) com o link da execução: `concat('https://make.powerautomate.com/environments/', workflow()?['tags']?['environmentName'], '/flows/', workflow()?['name'], '/runs/', workflow()?['run']?['name'])`.

## Teste

1. Envie um checklist sem problemas: chega só a confirmação; a inspeção fica com NotificacaoEnviada = Sim.
2. Envie um com uma não conformidade: chegam confirmação, alerta por e-mail e mensagem no canal do Teams.
3. Com o usuário inspetor, tente editar o item da inspeção no SharePoint: o botão Editar não aparece.
