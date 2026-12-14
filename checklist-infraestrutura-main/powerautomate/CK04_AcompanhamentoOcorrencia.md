# CK04_AcompanhamentoOcorrencia

Avisa quando uma ocorrência é aberta e a cada mudança de status (Aberta → Em andamento → Resolvida).

## Gatilho: SharePoint — Quando um item é criado ou modificado

- Lista: **Ocorrencias**

## Passos

1. **Obter alterações de um item ou arquivo (somente propriedades)** — Lista Ocorrencias; Id = ID do gatilho; *Desde* = `triggerOutputs()?['body/{TriggerWindowStartToken}']`.
2. **Compor** `Nova` = `equals(triggerBody()?['{VersionNumber}'], '1.0')`
3. **Condição**: `or(outputs('Nova'), body('Obter_alteracoes')?['ColumnHasChanged']?['Status'])` é igual a true. Se não, encerre (foi só ajuste de prazo ou responsável).
4. **Compor** `Para` = `join(union(createArray(toLower(coalesce(triggerBody()?['Responsavel'],''))), createArray(toLower(coalesce(triggerBody()?['AbertaPor'],'')))), ';')`
5. **Enviar um email (V2)** — Para: `Para`; Assunto:
   `if(outputs('Nova'), concat('[Ocorrência aberta] ', UnidadeNome, ' - ', PerguntaTexto), concat('[Ocorrência ', Status, '] ', UnidadeNome, ' - ', PerguntaTexto))`
   Corpo: unidade, categoria, item verificado, descrição do problema, prazo (`formatDateTime(PrazoPrevisto,'dd/MM/yyyy')`), última tratativa (primeira linha de `Tratativa`) e o lembrete "Atualize a ocorrência no app Checklist > Ocorrências".
6. **Condição** Status = `Resolvida` → **Postar mensagem** no canal do Teams: "Ocorrência resolvida em @{UnidadeNome}: @{PerguntaTexto}".
7. **Criar item** Auditoria — Title: `if(outputs('Nova'),'Ocorrência aberta', concat('Ocorrência: ', Status))`; Lista: `Ocorrencias`; ItemID: ID; Usuario: `triggerBody()?['Editor']?['Email']`; DataHora: `utcNow()`; Detalhe: Status.

## Teste

Envie um checklist com uma não conformidade (chega o e-mail de abertura). No app, registre uma tratativa (status vai a Em andamento e chega e-mail) e depois resolva (chega e-mail e aviso no Teams).
