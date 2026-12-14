# CK05_OcorrenciasVencidas

Lembrete diário de ocorrências não resolvidas com prazo vencido.

## Gatilho: Recorrência

1 Dia · Brasília · às 8h00.

## Passos

1. **Compor** `Hoje` = `formatDateTime(convertFromUtc(utcNow(),'E. South America Standard Time'),'yyyy-MM-dd')`
2. **Obter itens** Ocorrencias — filtro:
   `(Status eq 'Aberta' or Status eq 'Em andamento') and PrazoPrevisto lt '@{outputs('Hoje')}'`
3. **Condição**: há itens?
   - **Selecionar**: Unidade, Categoria, Item (`PerguntaTexto`), Responsável, Prazo (`formatDateTime(item()?['PrazoPrevisto'],'dd/MM/yyyy')`), Dias de atraso (`div(sub(ticks(utcNow()), ticks(item()?['PrazoPrevisto'])), 864000000000)`).
   - **Criar tabela HTML** e **Enviar um email (V2)** ao Time de Serviços: `[Checklist] @{length(...)} ocorrência(s) com prazo vencido`.
   - **Postar mensagem** no canal do Teams com a mesma tabela.
   - **Aplicar a cada** ocorrência com `Responsavel` preenchido → e-mail individual ao responsável.

## Teste

Mude o PrazoPrevisto de uma ocorrência aberta para ontem e execute o fluxo manualmente.
