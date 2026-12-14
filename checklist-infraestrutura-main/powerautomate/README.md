# Fluxos do Power Automate

Cinco fluxos, todos com conectores **padrão** (SharePoint, Office 365 Outlook, Microsoft Teams, Power Apps). Crie-os **dentro de uma solução** do Power Platform, junto com o app, para facilitar a exportação entre ambientes.

| Fluxo | Gatilho | Função |
| --- | --- | --- |
| [CK01_ServicosApp](CK01_ServicosApp.md) | Power Apps (V2) | Serviços que precisam de permissão elevada: registrar usuário no primeiro acesso, enviar fotos para a biblioteca, reabrir inspeção, definir perfil e permissões |
| [CK02_InspecaoEnviada](CK02_InspecaoEnviada.md) | Item criado ou modificado em **Inspecoes** | Confirmação ao inspetor, alerta de problemas (e-mail + Teams), bloqueio de edição, auditoria |
| [CK03_AlertaPendentes](CK03_AlertaPendentes.md) | Agendado, todo dia às 10h (Brasília) | Lista unidade × categoria sem checklist enviado no período atual |
| [CK04_AcompanhamentoOcorrencia](CK04_AcompanhamentoOcorrencia.md) | Item criado ou modificado em **Ocorrencias** | Avisa abertura e cada mudança de status; auditoria |
| [CK05_OcorrenciasVencidas](CK05_OcorrenciasVencidas.md) | Agendado, todo dia às 8h | Lembrete de ocorrências não resolvidas com prazo vencido |

## Antes de começar

1. **Conta de serviço.** Crie as conexões do SharePoint, Outlook e Teams com uma conta que seja **proprietária do site** Checklist Infraestrutura (de preferência uma conta de serviço, por exemplo `checklist@suaempresa.com.br`). Os fluxos precisam dessa permissão para gravar em listas que os inspetores só leem.
2. **CK01 com a conexão do proprietário.** Depois de salvar o CK01, abra o fluxo, vá em **Usuários somente execução** (Run only users) e, em SharePoint, escolha **Usar esta conexão** (a da conta de serviço). Sem isso, o fluxo roda com a permissão do inspetor e falha.
3. **Teams.** Descubra a equipe e o canal do Time de Serviços. Na ação *Postar mensagem em um chat ou canal* você pode escolhê-los na lista. Se preferir deixar configurável, copie o ID da equipe e do canal (menu `...` do canal > *Obter link para o canal*) para `TeamsEquipeId` e `TeamsCanalId` na lista **Configuracoes**.
4. **Fuso horário.** Use `E. South America Standard Time` (Brasília) em todas as conversões de data.

## Valores fixos usados nas chamadas HTTP ao SharePoint

| Item | Valor |
| --- | --- |
| Endereço do site | `https://suaempresa.sharepoint.com/sites/ChecklistInfra` |
| Nível de permissão Leitura (roledefid) | `1073741826` |
| Nível de permissão Colaboração (roledefid) | `1073741827` |
| Nível de permissão Controle total (roledefid) | `1073741829` |
| Grupo de membros | `GET _api/web/associatedmembergroup` → `Id` |
| Grupo de proprietários | `GET _api/web/associatedownergroup` → `Id` |
| Grupo de gestores | `GET _api/web/sitegroups/getbyname('Checklist Gestores')` → `Id` |

Nas ações *Enviar uma solicitação HTTP para o SharePoint*, use o cabeçalho `Accept: application/json;odata=nometadata`, assim o resultado vem em `body('Acao')?['Id']`.

## Testes de cada fluxo

Cada arquivo termina com um roteiro de teste. Teste na ordem CK01 → CK02 → CK04 → CK03 → CK05.
