# CK01_ServicosApp

Fluxo chamado pelo app. Concentra as operações que exigem permissão de proprietário do site. O nome **precisa** ser `CK01_ServicosApp` (é assim que o Power Fx o chama).

## Gatilho: Power Apps (V2)

| Entrada | Tipo | Obrigatória |
| --- | --- | --- |
| `acao` | Texto | Sim |
| `dados` | Texto (JSON) | Sim |
| `arquivo` | Arquivo | **Não** (marque como opcional) |

Quem chamou: `toLower(triggerOutputs()?['headers']?['x-ms-user-email'])`. Guarde em uma variável **vChamador**. O fluxo usa esse e-mail, nunca o que vem em `dados`, para identificar o usuário.

## Passos

1. **Inicializar variável** `vChamador` (Cadeia) = expressão acima.
2. **Inicializar variável** `vResultado` (Cadeia) = `ok`.
3. **Analisar JSON** `dados` com o esquema:

```json
{
  "type": "object",
  "properties": {
    "Email": {"type": "string"}, "Nome": {"type": "string"},
    "InspecaoID": {"type": "integer"}, "RespostaID": {"type": "integer"}, "PerguntaID": {"type": "integer"},
    "Motivo": {"type": "string"}, "Perfil": {"type": "string"}, "Ativo": {"type": "boolean"}
  }
}
```

4. **Obter itens** `Usuarios` com filtro `Email eq '@{variables('vChamador')}'` e Contagem superior = 1. Chame de **UsuarioChamador**.
5. **Compor** `EhAdmin` = `and(greater(length(body('UsuarioChamador')?['value']), 0), equals(first(body('UsuarioChamador')?['value'])?['Perfil']?['Value'], 'Administrador'))`
6. **Comutador (Switch)** em `triggerBody()?['text']` (o valor de `acao`):

### Caso `registrar_usuario`

- **Condição**: `length(body('UsuarioChamador')?['value'])` é igual a 0
  - **Sim** → *Criar item* em Usuarios: Title = `Nome`, Email = `vChamador`, Perfil = `Inspetor`, Ativo = Sim, PrimeiroAcesso = `utcNow()`, UltimoAcesso = `utcNow()`.
  - **Não** → *Atualizar item* (ID = `first(body('UsuarioChamador')?['value'])?['ID']`): Title = `Nome`, PrimeiroAcesso = `coalesce(first(body('UsuarioChamador')?['value'])?['PrimeiroAcesso'], utcNow())`, UltimoAcesso = `utcNow()`. **Não altere Perfil nem Ativo.**

### Caso `upload_evidencia`

1. *Obter item* Inspecoes, ID = `InspecaoID`.
2. **Condição** (segurança): `or(equals(toLower(body('Obter_item')?['ResponsavelEmail']), variables('vChamador')), outputs('EhAdmin'))` **e** Status = `Em andamento`. Se falhar: `vResultado` = `erro: sem permissão` e vá para a resposta.
3. *Criar arquivo* — Site: Checklist Infra; Caminho da pasta: `/Evidencias/@{body('Analisar_JSON')?['InspecaoID']}`; Nome: `triggerBody()?['file']?['name']`; Conteúdo: `base64ToBinary(triggerBody()?['file']?['contentBytes'])`.
   *(No designer, o campo de arquivo aparece como "arquivo"; use o conteúdo dinâmico dele.)*
4. *Atualizar propriedades do arquivo* (ItemId do passo anterior): InspecaoID, RespostaID, PerguntaID e EnviadoPor = `vChamador`.
5. *Obter arquivos (somente propriedades)* da biblioteca Evidencias com filtro `RespostaID eq @{body('Analisar_JSON')?['RespostaID']}`.
6. *Atualizar item* Respostas, ID = `RespostaID`: QtdEvidencias = `length(body('Obter_arquivos')?['value'])`. Preencha também os campos obrigatórios que o conector pedir (InspecaoID, PerguntaID) com os mesmos valores.

### Caso `reabrir`

1. **Condição** `EhAdmin` = true; se não, `vResultado` = `erro: somente administradores`.
2. *Obter item* Inspecoes, ID = `InspecaoID`.
3. *Enviar solicitação HTTP ao SharePoint* — POST `_api/web/lists/getbytitle('Inspecoes')/items(@{InspecaoID})/resetroleinheritance`
4. *Obter itens* Respostas com filtro `InspecaoID eq @{InspecaoID}`; **Aplicar a cada**: POST `_api/web/lists/getbytitle('Respostas')/items(@{items('Aplicar_a_cada')?['ID']})/resetroleinheritance`
5. *Atualizar item* Inspecoes: Status = `Em andamento`, NotificacaoEnviada = Não, MotivoReabertura = `concat(formatDateTime(convertFromUtc(utcNow(),'E. South America Standard Time'),'dd/MM/yyyy HH:mm'), ' - ', variables('vChamador'), ': ', body('Analisar_JSON')?['Motivo'], decodeUriComponent('%0A'), coalesce(body('Obter_item_2')?['MotivoReabertura'], ''))`
6. *Criar item* Auditoria: Title = `Inspeção reaberta`, Lista = `Inspecoes`, ItemID = InspecaoID, Usuario = vChamador, DataHora = `utcNow()`, Detalhe = Motivo.

### Caso `definir_perfil`

1. **Condição** `EhAdmin` = true; se não, `vResultado` = `erro: somente administradores`.
2. **Compor** `Login` = `concat('i:0#.f|membership|', toLower(body('Analisar_JSON')?['Email']))`
3. HTTP POST `_api/web/ensureuser` — corpo `{"logonName": "@{outputs('Login')}"}`
4. Obter os grupos: HTTP GET `_api/web/associatedownergroup`, `_api/web/associatedmembergroup`, `_api/web/sitegroups/getbyname('Checklist Gestores')`.
5. Remover dos três grupos (configure *Configurar execução após* = "falhou" também, porque o usuário pode não estar no grupo):
   POST `_api/web/sitegroups(@{ID_DO_GRUPO})/users/removeByLoginName(@v)?@v='@{encodeUriComponent(outputs('Login'))}'`
6. **Condição** `Ativo` = true → adicionar:
   - sempre ao grupo de **membros**;
   - se Perfil = `Gestor`, também ao grupo **Checklist Gestores**;
   - se Perfil = `Administrador`, também ao grupo de **proprietários**.

   POST `_api/web/sitegroups(@{ID_DO_GRUPO})/users` — corpo `{"LoginName": "@{outputs('Login')}"}`
7. *Obter itens* Usuarios com filtro `Email eq '@{toLower(Email)}'` → se vazio, *Criar item*; senão *Atualizar item*: Title = Nome, Email, Perfil, Ativo.
8. *Criar item* Auditoria: Title = `Perfil alterado`, Lista = `Usuarios`, Usuario = vChamador, DataHora = `utcNow()`, Detalhe = `concat(Email, ' -> ', Perfil, if(Ativo, '', ' (inativo)'))`.

### Padrão (acao desconhecida)

`vResultado` = `erro: ação desconhecida`.

7. Envolva o Switch em um **Escopo "Tentar"** e crie um Escopo **"Capturar"** com *Configurar execução após* = falhou/expirou, que define `vResultado` = `concat('erro: ', result('Tentar')?[0]?['error']?['message'])`.
8. **Responder a um aplicativo ou fluxo do PowerApp**: saída de texto `resultado` = `vResultado`.

No app, o Power Fx trata qualquer `resultado` que comece com `erro:` como falha. Se quiser, troque as chamadas por:
`With({r: CK01_ServicosApp.Run(...)}, If(StartsWith(r.resultado, "erro"), Error({Kind: ErrorKind.Custom, Message: r.resultado})))`

## Teste

- Entre no app com um usuário novo: a janela de primeiro acesso aparece; após confirmar, o item surge em Usuarios com perfil Inspetor.
- Marque um item como Não conforme, anexe uma foto e salve o rascunho: a foto aparece em Evidencias/<ID da inspeção> e QtdEvidencias da resposta fica 1.
- Como administrador, mude o perfil de alguém para Gestor e confira em *Configurações do site > Pessoas e grupos* que ele entrou em Checklist Gestores.
