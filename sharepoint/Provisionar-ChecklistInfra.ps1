<#
.SYNOPSIS
  Etapa 1 do Sistema de Checklists de Infraestrutura.
  Cria o site do SharePoint, as 9 listas, a biblioteca Evidencias, colunas, indices,
  chaves unicas, controle de versao, permissoes e os dados iniciais.

.REQUISITOS
  - PowerShell 7.4.6 ou superior
  - Modulo PnP.PowerShell 3.x  (Install-Module PnP.PowerShell -Scope CurrentUser)
  - Um aplicativo Entra ID para o PnP (veja LEIAME.md, passo 2)
  - Permissao para criar sites no tenant (ou um administrador do SharePoint)

.EXEMPLO
  ./Provisionar-ChecklistInfra.ps1 `
      -Tenant "suaempresa" `
      -ClientId "00000000-0000-0000-0000-000000000000" `
      -Owner "admin@suaempresa.com.br" `
      -Administradores "admin@suaempresa.com.br","outro.admin@suaempresa.com.br" `
      -Gestores "gestor@suaempresa.com.br"

  O script pode ser executado mais de uma vez: o que ja existe e mantido.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]   $Tenant,          # parte antes de .sharepoint.com
    [Parameter(Mandatory)] [string]   $ClientId,        # ID do app Entra ID do PnP
    [Parameter(Mandatory)] [string]   $Owner,           # e-mail do proprietario do site
    [string[]] $Administradores = @(),                  # perfil Administrador no app
    [string[]] $Gestores        = @(),                  # perfil Gestor no app
    [string]   $SiteAlias       = "ChecklistInfra",
    [string]   $SiteTitle       = "Checklist Infraestrutura",
    [datetime] $DataBasePeriodo = [datetime]"2026-12-14"
)

$ErrorActionPreference = "Stop"
$SiteUrl = "https://$Tenant.sharepoint.com/sites/$SiteAlias"

function Write-Etapa($texto) { Write-Host "`n=== $texto ===" -ForegroundColor Magenta }
function Write-Ok($texto)    { Write-Host "  [ok] $texto" -ForegroundColor Green }
function Write-Pula($texto)  { Write-Host "  [--] $texto (ja existia)" -ForegroundColor DarkGray }

# -------------------------------------------------------------------------------------------
# 1. Site
# -------------------------------------------------------------------------------------------
Write-Etapa "1. Site do SharePoint"
Connect-PnPOnline -Url "https://$Tenant.sharepoint.com" -ClientId $ClientId

# Verifica se o site ja existe (nao exige ser administrador do SharePoint)
$existe = $false
try {
    $conexaoTeste = Connect-PnPOnline -Url $SiteUrl -ClientId $ClientId -ReturnConnection
    Get-PnPWeb -Connection $conexaoTeste -ErrorAction Stop | Out-Null
    $existe = $true
} catch { $existe = $false }
if (-not $existe) {
    # Site de comunicacao, sem grupo do Microsoft 365, em portugues (Brasil)
    New-PnPSite -Type CommunicationSite -Title $SiteTitle -Url $SiteUrl -Owner $Owner -Lcid 1046 -Wait | Out-Null
    Write-Ok "Site criado: $SiteUrl"
} else { Write-Pula "Site $SiteUrl" }

Connect-PnPOnline -Url $SiteUrl -ClientId $ClientId

# Fuso horario de Brasilia (ID 8 na lista de fusos do SharePoint)
try {
    $web = Get-PnPWeb -Includes RegionalSettings.TimeZones
    $web.RegionalSettings.TimeZone = $web.RegionalSettings.TimeZones.GetById(8)
    $web.Update(); Invoke-PnPQuery
    Write-Ok "Fuso horario: Brasilia"
} catch { Write-Warning "Nao foi possivel ajustar o fuso. Ajuste em Configuracoes do site > Configuracoes regionais." }

# -------------------------------------------------------------------------------------------
# Funcoes auxiliares
# -------------------------------------------------------------------------------------------
function Ensure-List {
    param([string]$Nome, [string]$TituloExibicao, [switch]$Biblioteca)
    $lista = Get-PnPList -Identity $Nome -ErrorAction SilentlyContinue
    if (-not $lista) {
        if ($Biblioteca) { New-PnPList -Title $Nome -Template DocumentLibrary -Url $Nome | Out-Null }
        else             { New-PnPList -Title $Nome -Template GenericList -Url "Lists/$Nome" | Out-Null }
        Write-Ok "Lista $Nome"
    } else { Write-Pula "Lista $Nome" }
    Set-PnPList -Identity $Nome -EnableVersioning $true -MajorVersions 100 | Out-Null
}

function Set-Titulo {
    # Renomeia a coluna Title e, se pedido, torna unica e indexada
    param([string]$Lista, [string]$Exibicao, [switch]$Unico)
    $valores = @{ Title = $Exibicao }
    Set-PnPField -List $Lista -Identity "Title" -Values $valores | Out-Null
    if ($Unico) { Set-PnPField -List $Lista -Identity "Title" -Values @{ Indexed = $true; EnforceUniqueValues = $true } | Out-Null }
}

function Ensure-Field {
    <#
      Tipos: Text, Note, Number, Boolean, DateTime, DateOnly, Choice
      -Indexado cria indice; -Unico exige valor unico (e indexa)
    #>
    param(
        [string]$Lista, [string]$Nome, [string]$Exibicao, [string]$Tipo,
        [string[]]$Opcoes = @(), [string]$Padrao = $null,
        [switch]$Indexado, [switch]$Unico, [switch]$Obrigatorio, [switch]$SomenteAcrescentar
    )
    if (Get-PnPField -List $Lista -Identity $Nome -ErrorAction SilentlyContinue) { return }

    $id    = "{$([guid]::NewGuid())}"
    $attrs = "ID='$id' Name='$Nome' StaticName='$Nome' DisplayName='$Exibicao'"
    if ($Indexado -or $Unico) { $attrs += " Indexed='TRUE'" }
    if ($Unico)               { $attrs += " EnforceUniqueValues='TRUE'" }
    if ($Obrigatorio)         { $attrs += " Required='TRUE'" }
    $inner = ""

    switch ($Tipo) {
        "Text"     { $attrs = "Type='Text' MaxLength='255' " + $attrs }
        "Note"     { $attrs = "Type='Note' NumLines='6' RichText='FALSE' " + $attrs
                     if ($SomenteAcrescentar) { $attrs += " AppendOnly='TRUE'" } }
        "Number"   { $attrs = "Type='Number' Decimals='0' " + $attrs }
        "Boolean"  { $attrs = "Type='Boolean' " + $attrs }
        "DateTime" { $attrs = "Type='DateTime' Format='DateTime' " + $attrs }
        "DateOnly" { $attrs = "Type='DateTime' Format='DateOnly' " + $attrs }
        "Choice"   { $attrs = "Type='Choice' Format='Dropdown' FillInChoice='FALSE' " + $attrs
                     $inner = "<CHOICES>" + (($Opcoes | ForEach-Object { "<CHOICE>$_</CHOICE>" }) -join "") + "</CHOICES>" }
        default    { throw "Tipo desconhecido: $Tipo" }
    }
    if ($null -ne $Padrao -and $Padrao -ne "") { $inner = "<Default>$Padrao</Default>" + $inner }

    Add-PnPFieldFromXml -List $Lista -FieldXml "<Field $attrs>$inner</Field>" | Out-Null
}

function Set-VisaoPadrao {
    param([string]$Lista, [string[]]$Campos)
    $visao = Get-PnPView -List $Lista | Where-Object { $_.DefaultView } | Select-Object -First 1
    Set-PnPView -List $Lista -Identity $visao.Id -Fields $Campos | Out-Null
}

# -------------------------------------------------------------------------------------------
# 2. Listas e colunas
# -------------------------------------------------------------------------------------------
Write-Etapa "2. Listas e colunas"

# --- Unidades ---
Ensure-List "Unidades"
Set-Titulo -Lista "Unidades" -Exibicao "Nome" -Unico
Ensure-Field "Unidades" "Localizacao"        "Localização"            "Text"
Ensure-Field "Unidades" "EmailsResponsaveis" "E-mails responsáveis"   "Text"
Ensure-Field "Unidades" "Status"             "Status"                 "Choice" -Opcoes "Operando","Em reforma","Fechada" -Padrao "Operando"
Ensure-Field "Unidades" "Ativo"              "Ativo"                  "Boolean" -Padrao "1" -Indexado
Ensure-Field "Unidades" "Ordem"              "Ordem"                  "Number"
Set-VisaoPadrao "Unidades" @("Title","Localizacao","Status","Ativo","Ordem")

# --- Categorias ---
Ensure-List "Categorias"
Set-Titulo -Lista "Categorias" -Exibicao "Nome" -Unico
Ensure-Field "Categorias" "Descricao"         "Descrição"                 "Text"
Ensure-Field "Categorias" "Icone"             "Ícone"                     "Text"
Ensure-Field "Categorias" "PeriodicidadeDias" "Periodicidade (dias)"      "Number" -Padrao "1"
Ensure-Field "Categorias" "DataBasePeriodo"   "Data base do período"      "DateOnly"
Ensure-Field "Categorias" "EmailsNotificacao" "E-mails de notificação"    "Text"
Ensure-Field "Categorias" "Ordem"             "Ordem"                     "Number"
Ensure-Field "Categorias" "Ativo"             "Ativo"                     "Boolean" -Padrao "1" -Indexado
Set-VisaoPadrao "Categorias" @("Title","Descricao","Icone","PeriodicidadeDias","DataBasePeriodo","Ordem","Ativo")

# --- Perguntas ---
Ensure-List "Perguntas"
Set-Titulo -Lista "Perguntas" -Exibicao "Descrição"
Ensure-Field "Perguntas" "CategoriaID"       "CategoriaID"                    "Number"  -Indexado -Obrigatorio
Ensure-Field "Perguntas" "Grupo"             "Grupo"                          "Text"
Ensure-Field "Perguntas" "Ordem"             "Ordem"                          "Number"
Ensure-Field "Perguntas" "Obrigatoria"       "Obrigatória"                    "Boolean" -Padrao "1"
Ensure-Field "Perguntas" "PermiteFoto"       "Permite foto"                   "Boolean" -Padrao "1"
Ensure-Field "Perguntas" "FotoObrigatoriaNC" "Foto obrigatória se não conforme" "Boolean" -Padrao "0"
Ensure-Field "Perguntas" "TextoAjuda"        "Texto de ajuda"                 "Note"
Ensure-Field "Perguntas" "Ativo"             "Ativo"                          "Boolean" -Padrao "1" -Indexado
Set-VisaoPadrao "Perguntas" @("Title","CategoriaID","Grupo","Ordem","Obrigatoria","PermiteFoto","FotoObrigatoriaNC","Ativo")

# --- Inspecoes ---
Ensure-List "Inspecoes"
Set-Titulo -Lista "Inspecoes" -Exibicao "Código"
Ensure-Field "Inspecoes" "UnidadeID"          "UnidadeID"             "Number"   -Indexado -Obrigatorio
Ensure-Field "Inspecoes" "UnidadeNome"        "Unidade"               "Text"
Ensure-Field "Inspecoes" "CategoriaID"        "CategoriaID"           "Number"   -Indexado -Obrigatorio
Ensure-Field "Inspecoes" "CategoriaNome"      "Categoria"             "Text"
Ensure-Field "Inspecoes" "Periodo"            "Período"               "Text"     -Indexado
Ensure-Field "Inspecoes" "ResponsavelEmail"   "E-mail do responsável" "Text"     -Indexado
Ensure-Field "Inspecoes" "ResponsavelNome"    "Responsável"           "Text"
Ensure-Field "Inspecoes" "DataInicio"         "Data de início"        "DateTime"
Ensure-Field "Inspecoes" "DataEnvio"          "Data de envio"         "DateTime" -Indexado
Ensure-Field "Inspecoes" "Status"             "Status"                "Choice"   -Opcoes "Em andamento","Concluído","Com problema","Cancelada" -Padrao "Em andamento" -Indexado
Ensure-Field "Inspecoes" "QtdConformes"       "Conformes"             "Number"   -Padrao "0"
Ensure-Field "Inspecoes" "QtdNaoConformes"    "Não conformes"         "Number"   -Padrao "0"
Ensure-Field "Inspecoes" "QtdNaoAplica"       "Não se aplica"         "Number"   -Padrao "0"
Ensure-Field "Inspecoes" "ObservacoesGerais"  "Observações gerais"    "Note"
Ensure-Field "Inspecoes" "NotificacaoEnviada" "Notificação enviada"   "Boolean"  -Padrao "0"
Ensure-Field "Inspecoes" "MotivoReabertura"   "Motivo da reabertura"  "Note"
Set-VisaoPadrao "Inspecoes" @("Title","UnidadeNome","CategoriaNome","Periodo","ResponsavelNome","DataEnvio","Status","QtdNaoConformes")

# --- Respostas ---
Ensure-List "Respostas"
Set-Titulo -Lista "Respostas" -Exibicao "Chave" -Unico     # InspecaoID-PerguntaID
Ensure-Field "Respostas" "InspecaoID"    "InspecaoID"     "Number" -Indexado -Obrigatorio
Ensure-Field "Respostas" "PerguntaID"    "PerguntaID"     "Number" -Obrigatorio
Ensure-Field "Respostas" "PerguntaTexto" "Pergunta"       "Text"
Ensure-Field "Respostas" "Grupo"         "Grupo"          "Text"
Ensure-Field "Respostas" "Ordem"         "Ordem"          "Number"
Ensure-Field "Respostas" "Resposta"      "Resposta"       "Choice" -Opcoes "Conforme","Não conforme","Não se aplica" -Indexado
Ensure-Field "Respostas" "Observacao"    "Observação"     "Note"
Ensure-Field "Respostas" "QtdEvidencias" "Fotos"          "Number" -Padrao "0"
Set-VisaoPadrao "Respostas" @("Title","InspecaoID","Grupo","PerguntaTexto","Resposta","Observacao","QtdEvidencias")

# --- Ocorrencias ---
Ensure-List "Ocorrencias"
Set-Titulo -Lista "Ocorrencias" -Exibicao "Chave" -Unico   # RespostaID
Ensure-Field "Ocorrencias" "InspecaoID"    "InspecaoID"          "Number"   -Indexado -Obrigatorio
Ensure-Field "Ocorrencias" "RespostaID"    "RespostaID"          "Number"   -Obrigatorio
Ensure-Field "Ocorrencias" "UnidadeID"     "UnidadeID"           "Number"   -Indexado
Ensure-Field "Ocorrencias" "UnidadeNome"   "Unidade"             "Text"
Ensure-Field "Ocorrencias" "CategoriaID"   "CategoriaID"         "Number"   -Indexado
Ensure-Field "Ocorrencias" "CategoriaNome" "Categoria"           "Text"
Ensure-Field "Ocorrencias" "PerguntaTexto" "Item verificado"     "Text"
Ensure-Field "Ocorrencias" "Descricao"     "Descrição"           "Note"
Ensure-Field "Ocorrencias" "Responsavel"   "Responsável (e-mail)" "Text"    -Indexado
Ensure-Field "Ocorrencias" "AbertaPor"     "Aberta por"          "Text"
Ensure-Field "Ocorrencias" "DataAbertura"  "Data de abertura"    "DateTime" -Indexado
Ensure-Field "Ocorrencias" "Status"        "Status"              "Choice"   -Opcoes "Aberta","Em andamento","Resolvida" -Padrao "Aberta" -Indexado
Ensure-Field "Ocorrencias" "Tratativa"     "Tratativa"           "Note"
Ensure-Field "Ocorrencias" "PrazoPrevisto" "Prazo previsto"      "DateOnly"
Ensure-Field "Ocorrencias" "DataConclusao" "Data de conclusão"   "DateTime"
Set-VisaoPadrao "Ocorrencias" @("Title","UnidadeNome","CategoriaNome","PerguntaTexto","Status","Responsavel","DataAbertura","PrazoPrevisto","DataConclusao")

# --- Usuarios ---
Ensure-List "Usuarios"
Set-Titulo -Lista "Usuarios" -Exibicao "Nome"
Ensure-Field "Usuarios" "Email"          "E-mail"           "Text"     -Unico -Obrigatorio
Ensure-Field "Usuarios" "Perfil"         "Perfil"           "Choice"   -Opcoes "Inspetor","Gestor","Administrador" -Padrao "Inspetor" -Indexado
Ensure-Field "Usuarios" "Ativo"          "Ativo"            "Boolean"  -Padrao "1"
Ensure-Field "Usuarios" "PrimeiroAcesso" "Primeiro acesso"  "DateTime"
Ensure-Field "Usuarios" "UltimoAcesso"   "Último acesso"    "DateTime"
Set-VisaoPadrao "Usuarios" @("Title","Email","Perfil","Ativo","PrimeiroAcesso","UltimoAcesso")

# --- Configuracoes ---
Ensure-List "Configuracoes"
Set-Titulo -Lista "Configuracoes" -Exibicao "Chave" -Unico
Ensure-Field "Configuracoes" "Valor"     "Valor"     "Text"
Ensure-Field "Configuracoes" "Descricao" "Descrição" "Text"
Set-VisaoPadrao "Configuracoes" @("Title","Valor","Descricao")

# --- Auditoria ---
Ensure-List "Auditoria"
Set-Titulo -Lista "Auditoria" -Exibicao "Ação"
Ensure-Field "Auditoria" "Lista"    "Lista"      "Text"
Ensure-Field "Auditoria" "ItemID"   "ItemID"     "Number"   -Indexado
Ensure-Field "Auditoria" "Usuario"  "Usuário"    "Text"
Ensure-Field "Auditoria" "DataHora" "Data e hora" "DateTime" -Indexado
Ensure-Field "Auditoria" "Detalhe"  "Detalhe"    "Note"
Set-VisaoPadrao "Auditoria" @("Title","Lista","ItemID","Usuario","DataHora","Detalhe")

# --- Evidencias (biblioteca) ---
Ensure-List "Evidencias" -Biblioteca
Ensure-Field "Evidencias" "InspecaoID" "InspecaoID"  "Number" -Indexado
Ensure-Field "Evidencias" "RespostaID" "RespostaID"  "Number" -Indexado
Ensure-Field "Evidencias" "PerguntaID" "PerguntaID"  "Number"
Ensure-Field "Evidencias" "EnviadoPor" "Enviado por" "Text"
Set-VisaoPadrao "Evidencias" @("DocIcon","LinkFilename","InspecaoID","RespostaID","PerguntaID","EnviadoPor","Modified")

# -------------------------------------------------------------------------------------------
# 3. Dados iniciais
# -------------------------------------------------------------------------------------------
Write-Etapa "3. Dados iniciais"

function Ensure-Item {
    param([string]$Lista, [hashtable]$Valores, [string]$CampoChave = "Title")
    $chave = $Valores[$CampoChave] -replace "'", "''"
    $q = "<View><Query><Where><Eq><FieldRef Name='$CampoChave'/><Value Type='Text'>$chave</Value></Eq></Where></Query><RowLimit>1</RowLimit></View>"
    $item = Get-PnPListItem -List $Lista -Query $q
    if ($item) { return $item }
    return Add-PnPListItem -List $Lista -Values $Valores
}

# Unidades
$unidades = "Anápolis","Goiânia","Pirenópolis","Teresópolis","Rio Quente"
$ordem = 1
foreach ($u in $unidades) {
    Ensure-Item "Unidades" @{ Title = $u; Localizacao = $u; Status = "Operando"; Ativo = $true; Ordem = $ordem } | Out-Null
    $ordem++
}
Write-Ok "5 unidades"

# Categorias  (Icone = chave usada pelo app para escolher o desenho do icone)
$base = $DataBasePeriodo.ToString("yyyy-MM-dd")
$categorias = @(
    @{ Title = "Sala de reunião";  Descricao = "TV, Polycom, áudio e cabos";        Icone = "reuniao"; PeriodicidadeDias = 1; Ordem = 1 },
    @{ Title = "Relógio de ponto"; Descricao = "Papel, visor e registro";           Icone = "relogio"; PeriodicidadeDias = 2; Ordem = 2 },
    @{ Title = "TVs corporativas"; Descricao = "Ligação, desktop e dashboards";     Icone = "tv";      PeriodicidadeDias = 2; Ordem = 3 }
)
$idCategoria = @{}
foreach ($c in $categorias) {
    $c.DataBasePeriodo = $base
    $c.Ativo = $true
    $item = Ensure-Item "Categorias" $c
    $idCategoria[$c.Title] = $item.Id
}
Write-Ok "3 categorias"

# Perguntas: Categoria | Grupo | Descricao | FotoObrigatoriaNC
$perguntas = @(
    @("Sala de reunião","Vídeo","A TV liga e exibe imagem sem falhas",$false),
    @("Sala de reunião","Vídeo","O Polycom liga, conecta e completa uma chamada de teste",$false),
    @("Sala de reunião","Vídeo","A câmera do Polycom enquadra a sala e responde aos comandos",$false),
    @("Sala de reunião","Áudio","Os microfones captam a voz em toda a mesa",$false),
    @("Sala de reunião","Áudio","Os alto-falantes reproduzem áudio sem ruído ou chiado",$false),
    @("Sala de reunião","Cabos e controles","Cabos de vídeo, rede e energia estão íntegros e conectados",$true),
    @("Sala de reunião","Cabos e controles","Os controles remotos da TV e do Polycom funcionam",$false),
    @("Sala de reunião","Conservação","Os equipamentos estão limpos, organizados e sem danos",$true),
    @("Sala de reunião","Conservação","Os acessórios estão disponíveis (adaptadores, cabo para notebook, pilhas)",$false),
    @("Sala de reunião","Teste geral","É possível iniciar uma reunião completa sem ajuda técnica",$false),

    @("Relógio de ponto","Funcionamento","O relógio liga e está operante",$false),
    @("Relógio de ponto","Funcionamento","O visor está legível e mostra data e hora corretas",$true),
    @("Relógio de ponto","Funcionamento","O leitor biométrico ou de crachá identifica o colaborador na primeira tentativa",$false),
    @("Relógio de ponto","Impressão","Há bobina de papel instalada e reserva no local",$false),
    @("Relógio de ponto","Impressão","O comprovante sai legível e completo",$true),
    @("Relógio de ponto","Conectividade","O equipamento está conectado à rede e ao sistema de ponto",$false),
    @("Relógio de ponto","Conectividade","Uma marcação de teste foi registrada corretamente no sistema",$false),
    @("Relógio de ponto","Conservação","O equipamento está fixo, limpo e sem danos físicos",$true),
    @("Relógio de ponto","Conservação","A área ao redor está desobstruída e sinalizada",$false),

    @("TVs corporativas","Exibição","A TV está ligada e funcionando",$false),
    @("TVs corporativas","Exibição","A imagem está nítida, sem manchas, cortes ou cores alteradas",$true),
    @("TVs corporativas","Desktop","O desktop conectado liga e opera sem travamentos",$false),
    @("TVs corporativas","Rede e dados","O desktop tem acesso à rede e à internet",$false),
    @("TVs corporativas","Rede e dados","Os dashboards são exibidos corretamente",$true),
    @("TVs corporativas","Rede e dados","As informações estão atualizadas (horário da última atualização confere)",$false),
    @("TVs corporativas","Infraestrutura","Cabos e conexões estão firmes e organizados",$false),
    @("TVs corporativas","Infraestrutura","Os equipamentos estão limpos, conservados e organizados",$true)
)
$ordemPorCategoria = @{}
$novas = 0
foreach ($p in $perguntas) {
    $cat = $p[0]; $catId = $idCategoria[$cat]
    $ordemPorCategoria[$cat] = 1 + [int]$ordemPorCategoria[$cat]
    $desc = $p[2] -replace "'", "''"
    $q = "<View><Query><Where><And><Eq><FieldRef Name='CategoriaID'/><Value Type='Number'>$catId</Value></Eq><Eq><FieldRef Name='Title'/><Value Type='Text'>$desc</Value></Eq></And></Where></Query><RowLimit>1</RowLimit></View>"
    if (-not (Get-PnPListItem -List "Perguntas" -Query $q)) {
        Add-PnPListItem -List "Perguntas" -Values @{
            Title = $p[2]; CategoriaID = $catId; Grupo = $p[1]
            Ordem = $ordemPorCategoria[$cat] * 10       # passos de 10 facilitam inserir perguntas no meio
            Obrigatoria = $true; PermiteFoto = $true; FotoObrigatoriaNC = $p[3]; Ativo = $true
        } | Out-Null
        $novas++
    }
}
Write-Ok "$novas perguntas novas ($($perguntas.Count) no total)"

# Configuracoes (ajuste os valores depois pela Administracao do app)
$config = @(
    @{ Title = "HoraAlertaPendentes";  Valor = "10";  Descricao = "Hora do alerta diário de checklists pendentes (0-23)" },
    @{ Title = "EmailTimeServicos";    Valor = "";    Descricao = "E-mail do grupo do Time de Serviços" },
    @{ Title = "TeamsEquipeId";        Valor = "";    Descricao = "ID da equipe do Teams do Time de Serviços" },
    @{ Title = "TeamsCanalId";         Valor = "";    Descricao = "ID do canal do Teams que recebe os avisos" },
    @{ Title = "MinCaracteresObsNC";   Valor = "10";  Descricao = "Tamanho mínimo da observação em itens não conformes" },
    @{ Title = "MaxFotosPorPergunta";  Valor = "3";   Descricao = "Quantidade máxima de fotos por pergunta" },
    @{ Title = "DiasHistoricoPadrao";  Valor = "30";  Descricao = "Período padrão carregado no Histórico (dias)" },
    @{ Title = "PrazoPadraoOcorrencia";Valor = "3";   Descricao = "Prazo padrão para resolver uma ocorrência (dias)" }
)
foreach ($c in $config) { Ensure-Item "Configuracoes" $c | Out-Null }
Write-Ok "Configurações"

# Usuarios iniciais (o nome e confirmado no primeiro acesso)
foreach ($e in $Administradores) { Ensure-Item "Usuarios" @{ Title = $e; Email = $e.ToLower(); Perfil = "Administrador"; Ativo = $true } -CampoChave "Email" | Out-Null }
foreach ($e in $Gestores)        { Ensure-Item "Usuarios" @{ Title = $e; Email = $e.ToLower(); Perfil = "Gestor";        Ativo = $true } -CampoChave "Email" | Out-Null }
Write-Ok "$($Administradores.Count) administrador(es) e $($Gestores.Count) gestor(es)"

# -------------------------------------------------------------------------------------------
# 4. Permissoes
# -------------------------------------------------------------------------------------------
Write-Etapa "4. Permissões"

# Nomes dos niveis de permissao variam com o idioma do site; buscamos pelo tipo
$roles      = Get-PnPRoleDefinition
$roleRead   = ($roles | Where-Object { $_.RoleTypeKind -eq "Reader" }).Name
$roleContr  = ($roles | Where-Object { $_.RoleTypeKind -eq "Contributor" }).Name
$roleEdit   = ($roles | Where-Object { $_.RoleTypeKind -eq "Editor" }).Name

$grpOwners  = Get-PnPGroup -AssociatedOwnerGroup
$grpMembers = Get-PnPGroup -AssociatedMemberGroup

# Administradores do app = proprietarios do site
foreach ($e in $Administradores) { Add-PnPGroupMember -Group $grpOwners -LoginName $e -ErrorAction SilentlyContinue }

# Membros (inspetores) passam de Editar para Colaborar no site: nao podem alterar listas nem colunas
try { Set-PnPWebPermission -Group $grpMembers.Title -RemoveRole $roleEdit -AddRole $roleContr | Out-Null } catch { }
Write-Ok "Membros do site: $roleContr"

# Grupo de gestores
$nomeGestores = "Checklist Gestores"
$grpGestores = Get-PnPGroup -Identity $nomeGestores -ErrorAction SilentlyContinue
if (-not $grpGestores) { $grpGestores = New-PnPGroup -Title $nomeGestores -Description "Gestores do app de checklists" }
foreach ($e in $Gestores) { Add-PnPGroupMember -Group $nomeGestores -LoginName $e -ErrorAction SilentlyContinue }
Set-PnPWebPermission -Group $nomeGestores -AddRole $roleRead | Out-Null
Write-Ok "Grupo $nomeGestores"

function Set-ListaSomenteLeitura([string]$Lista) {
    Set-PnPList -Identity $Lista -BreakRoleInheritance -CopyRoleAssignments | Out-Null
    foreach ($r in @($roleEdit, $roleContr)) {
        try { Set-PnPListPermission -Identity $Lista -Group $grpMembers.Title -RemoveRole $r | Out-Null } catch { }
    }
    Set-PnPListPermission -Identity $Lista -Group $grpMembers.Title -AddRole $roleRead | Out-Null
}

# Cadastros, configuracoes, auditoria e fotos: membros so leem (o app grava fotos e usuarios via fluxo)
foreach ($l in "Unidades","Categorias","Perguntas","Usuarios","Configuracoes","Auditoria","Evidencias") {
    Set-ListaSomenteLeitura $l
    Write-Ok "$l : membros somente leitura"
}

# Inspecoes, Respostas e Ocorrencias: cada membro so edita o que criou
foreach ($l in "Inspecoes","Respostas","Ocorrencias") {
    Set-PnPList -Identity $l -ReadSecurity AllUsersReadAccess -WriteSecurity WriteOnlyMyItems | Out-Null
    Write-Ok "$l : membros editam apenas os próprios itens"
}

# Gestores tratam todas as ocorrencias
Set-PnPList -Identity "Ocorrencias" -BreakRoleInheritance -CopyRoleAssignments | Out-Null
Set-PnPListPermission -Identity "Ocorrencias" -Group $nomeGestores -AddRole $roleEdit | Out-Null
Write-Ok "Ocorrencias : gestores podem editar todas"

Write-Etapa "Concluído"
Write-Host "Site: $SiteUrl" -ForegroundColor Cyan
Write-Host "Próximo passo: adicione os inspetores ao grupo '$($grpMembers.Title)' (veja LEIAME.md, passo 5)." -ForegroundColor Cyan
