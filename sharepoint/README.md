# Etapa 1 — Base de dados no SharePoint

O script `Provisionar-ChecklistInfra.ps1` cria tudo de uma vez:

- o site **Checklist Infraestrutura** (`/sites/ChecklistInfra`, site de comunicação em português, fuso de Brasília);
- as listas **Unidades, Categorias, Perguntas, Inspecoes, Respostas, Ocorrencias, Usuarios, Configuracoes, Auditoria** e a biblioteca **Evidencias**, com colunas, índices, chaves únicas e controle de versão;
- os dados iniciais: 5 unidades, 3 categorias (Sala de reunião diária; Relógio de ponto e TVs corporativas a cada 2 dias), 27 perguntas e as configurações;
- as permissões: administradores = proprietários do site, grupo **Checklist Gestores**, inspetores só editam o que criaram, cadastros somente leitura para quem não é administrador.

Pode ser executado de novo sem duplicar nada.

## Passo a passo

**1. Instale o PowerShell 7.4.6 ou superior e o PnP.PowerShell 3**

```powershell
winget install --id Microsoft.PowerShell --source winget
# abra o "PowerShell 7" (pwsh) e rode:
Install-Module PnP.PowerShell -Scope CurrentUser
```

**2. Registre o aplicativo do PnP no Entra ID** (uma única vez por tenant; precisa de um administrador global ou de aplicativos para dar o consentimento)

```powershell
Register-PnPEntraIDAppForInteractiveLogin -ApplicationName "PnP Checklist Infra" -Tenant suaempresa.onmicrosoft.com
```

Anote o **Client ID** que aparece no final.

**3. Rode o script**

```powershell
./Provisionar-ChecklistInfra.ps1 `
    -Tenant "suaempresa" `
    -ClientId "COLE-O-CLIENT-ID-AQUI" `
    -Owner "seu.email@suaempresa.com.br" `
    -Administradores "seu.email@suaempresa.com.br" `
    -Gestores "gestor1@suaempresa.com.br","gestor2@suaempresa.com.br"
```

`suaempresa` é o que vem antes de `.sharepoint.com` no endereço do seu SharePoint. O navegador vai abrir para você entrar com a conta Microsoft 365.

Se der erro ao criar o site, a criação de sites pode estar bloqueada para usuários comuns. Peça a um administrador do SharePoint para rodar o passo 3 ou para criar o site `/sites/ChecklistInfra` e depois rode o script de novo.

**4. Confira** em `https://suaempresa.sharepoint.com/sites/ChecklistInfra/_layouts/15/viewlsts.aspx`:

- [ ] 9 listas e a biblioteca Evidencias
- [ ] Unidades com 5 itens, Categorias com 3, Perguntas com 27
- [ ] Em Categorias, Periodicidade (dias) = 1 para Sala de reunião e 2 para as outras duas
- [ ] Configurações do site > Permissões do site: grupo Checklist Gestores criado e Membros com nível Colaborar

**5. Dê acesso aos inspetores**: adicione o Time de Serviços (ou o grupo de colaboradores que farão as inspeções) ao grupo **Membros** do site. Novos usuários entram no app como Inspetor; o perfil muda pela Administração.

## Depois da etapa 1

Preencha em **Configuracoes** o `EmailTimeServicos`. Os IDs da equipe e do canal do Teams (`TeamsEquipeId`, `TeamsCanalId`) serão preenchidos na Etapa 6, quando configurarmos os fluxos.

## Observações

- As colunas de ligação (UnidadeID, CategoriaID, InspecaoID, PerguntaID, RespostaID) são numéricas e indexadas para manter os filtros do Power Apps delegáveis.
- A coluna **Ícone** das categorias guarda uma chave (`reuniao`, `relogio`, `tv`) que o app converte no desenho do ícone.
- As perguntas usam Ordem em passos de 10 (10, 20, 30…), para que seja fácil inserir uma pergunta nova no meio.
- O registro de usuários no primeiro acesso e o envio das fotos são feitos por fluxos do Power Automate (Etapas 3 e 6), porque os inspetores têm somente leitura em Usuarios e Evidencias. Assim ninguém consegue mudar o próprio perfil.
