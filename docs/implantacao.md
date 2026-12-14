# Guia de implantação

Siga na ordem. Cada etapa tem uma verificação; só avance quando ela passar.

## Pré-requisitos

- [ ] Conta com permissão para criar sites no SharePoint (ou apoio de um administrador do SharePoint)
- [ ] Administrador do Entra ID para registrar o app do PnP (uma vez)
- [ ] Conta de serviço (ex.: `checklist@suaempresa.com.br`) com licença Microsoft 365, para as conexões dos fluxos
- [ ] PowerShell 7.4.6+ e módulo PnP.PowerShell 3
- [ ] Equipe e canal do Teams do Time de Serviços

## Etapa 1 — SharePoint

Siga [`sharepoint/README.md`](../sharepoint/README.md). Passe a conta de serviço também em `-Administradores`.

- [ ] 9 listas + biblioteca Evidencias criadas
- [ ] 5 unidades, 3 categorias e 27 perguntas
- [ ] Grupo Checklist Gestores criado; Membros com nível Colaborar
- [ ] Configuracoes: preencher `EmailTimeServicos`

## Etapa 2 — Solução e fluxo CK01

1. Em make.powerapps.com crie a solução **Checklist Infraestrutura**.
2. Dentro dela, crie o fluxo [`CK01_ServicosApp`](../powerautomate/CK01_ServicosApp.md) com as conexões da conta de serviço e configure *Usuários somente execução*.

- [ ] Teste do CK01 pelo próprio designer com `acao = registrar_usuario` e `dados = {"Nome":"Teste"}`: cria o item em Usuarios

## Etapa 3 — App

Siga [`powerapps/README.md`](../powerapps/README.md).

- [ ] Início mostra os 3 cartões de categoria com ícones roxos
- [ ] Unidades mostra as 5 unidades em cinza (Pendente)
- [ ] Checklist completo com uma não conformidade e foto → status vermelho na unidade
- [ ] Rascunho salvo aparece em amarelo e pode ser continuado pelo Histórico
- [ ] Nova pergunta criada na Administração aparece no próximo checklist sem editar o app

## Etapa 4 — Fluxos CK02 a CK05

Siga [`powerautomate/README.md`](../powerautomate/README.md).

- [ ] Envio gera confirmação; envio com problema gera alerta por e-mail e no Teams
- [ ] Inspetor não consegue editar inspeção enviada no SharePoint
- [ ] Alerta das 10h lista as pendências do período
- [ ] Mudança de status de ocorrência gera e-mail

## Etapa 5 — Publicação

1. Publique o app e compartilhe com o grupo de membros do site (ou com o grupo do Time de Serviços).
2. Adicione os gestores e administradores pela tela *Administração > Usuários e permissões*.
3. Para levar a outro ambiente, exporte a solução como gerenciada.
