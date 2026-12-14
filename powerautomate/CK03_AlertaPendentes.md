# CK03_AlertaPendentes

Todo dia, lista as combinações **unidade × categoria** que ainda não têm checklist enviado no período atual de cada categoria (Sala de reunião: diário; Relógio de ponto e TVs: a cada 2 dias).

## Gatilho: Recorrência

- Frequência: 1 Dia · Fuso horário: `(UTC-03:00) Brasília` · Às estas horas: `10` · Nestes minutos: `0`
- O horário padrão está em Configuracoes (`HoraAlertaPendentes`); se mudar lá, ajuste aqui também.

## Passos

1. **Inicializar variável** `vPendentes` (Matriz) = `[]`.
2. **Compor** `Hoje` = `startOfDay(convertFromUtc(utcNow(),'E. South America Standard Time'))`
3. **Obter itens** Unidades — filtro `Ativo eq 1`.
4. **Obter itens** Categorias — filtro `Ativo eq 1`.
5. **Aplicar a cada** categoria (`body('Obter_itens_Categorias')?['value']`):
   1. **Compor** `Base` = `startOfDay(items('Aplicar_a_cada')?['DataBasePeriodo'])`
   2. **Compor** `N` = `max(1, int(coalesce(items('Aplicar_a_cada')?['PeriodicidadeDias'], 1)))`
   3. **Compor** `Dias` = `div(sub(ticks(outputs('Hoje')), ticks(outputs('Base'))), 864000000000)`
   4. **Compor** `Periodo` = `formatDateTime(addDays(outputs('Base'), mul(outputs('N'), div(outputs('Dias'), outputs('N')))), 'yyyy-MM-dd')`
   5. **Obter itens** Inspecoes — filtro:
      `CategoriaID eq @{items('Aplicar_a_cada')?['ID']} and Periodo eq '@{outputs('Periodo')}' and (Status eq 'Concluído' or Status eq 'Com problema')`
   6. **Selecionar** (modo texto) de Inspecoes: `item()?['UnidadeID']` → `IdsFeitos`
   7. **Filtrar matriz** Unidades: `contains(body('IdsFeitos'), item()?['ID'])` **é igual a** `false`
   8. **Aplicar a cada** unidade filtrada → **Acrescentar à variável de matriz** `vPendentes`:
      `{"Categoria": "@{items('Aplicar_a_cada')?['Title']}", "Unidade": "@{items('Aplicar_a_cada_2')?['Title']}", "Período desde": "@{formatDateTime(outputs('Periodo'),'dd/MM/yyyy')}"}`
6. **Condição**: `length(variables('vPendentes'))` maior que 0
   - **Criar tabela HTML** de `vPendentes`.
   - **Enviar um email (V2)** ao Time de Serviços (Configuracoes `EmailTimeServicos`) e aos responsáveis das unidades — Assunto: `[Checklist] @{length(variables('vPendentes'))} checklist(s) pendente(s) hoje`.
   - **Postar mensagem em um chat ou canal** (Teams, canal do Time de Serviços) com a mesma tabela.

## Teste

Execute manualmente (*Testar > Manualmente*) antes de qualquer checklist do dia: a tabela deve listar as 5 unidades em cada categoria cujo período começou hoje. Envie um checklist e execute de novo: aquela combinação some da lista.
