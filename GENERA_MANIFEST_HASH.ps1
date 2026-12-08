# GENERA_MANIFEST_HASH.ps1
# Calcola il manifest di confronto del codice puro MSYS (regola 4 di MSYS_00_REGOLE_CODIFICA.md).
#
# Perimetro: solo i file di testo dentro le cartelle OBJECT dei microprogetti
#            (.cls .bas .frm .md .bat .ps1). Esclusi: .mdb, LOGS, BACKUP_*, .ldb, .git,
#            AA_SALVATAGGI, 05_HASH e 06_SALVATAGGI.
# Fine riga: CRLF e LF sono trattati allo stesso modo (si hashano senza CR).
#
# USO
#   Generare il manifest (all'ufficio o a casa):
#     .\GENERA_MANIFEST_HASH.ps1 -Luogo UFFICIO
#     .\GENERA_MANIFEST_HASH.ps1 -Luogo CASA
#   Confrontare il manifest locale con quello dell'altra sede:
#     .\GENERA_MANIFEST_HASH.ps1 -Luogo CASA -Confronta .\HASH_GIACOMO_UFFICIO.txt
#
# OUTPUT: 05_HASH\HASH_GIACOMO_<LUOGO>.txt
# Codici di uscita: 0 = identico (o manifest generato), 1 = differenze trovate, 2 = errore

param(
    [Parameter(Mandatory = $true)][string]$Luogo,
    [string]$Confronta = ''
)

$ErrorActionPreference = 'Stop'
$hashDir = $PSScriptRoot
$root = Split-Path -Parent $hashDir
$estensioni = @('.cls', '.bas', '.frm', '.md', '.bat', '.ps1')
$utf8 = New-Object System.Text.UTF8Encoding($false)

# Vista HTML di sola lettura: si rigenera ad ogni esecuzione, non si modifica a mano.
function Write-Pagina {
    param([string]$Percorso, [string]$Titolo, [string]$Stato, [string]$Classe, [string]$Dettaglio, [string[]]$Righe)
    $css = 'body{font-family:Segoe UI,Arial,sans-serif;margin:24px;color:#1d1d1f}h1{font-size:22px}.stato{font-size:18px;font-weight:700;padding:10px 14px;border-radius:8px;display:inline-block}.ok{background:#dafbe1;color:#1a7f37}.ko{background:#ffebe9;color:#cf222e}.info{background:#eef3fb;color:#0b3d91}table{border-collapse:collapse;width:100%;font-size:13px;margin-top:16px}td,th{border-bottom:1px solid #e5e5e5;padding:5px 8px;text-align:left;vertical-align:top}th{background:#f0f2f5}code{font-family:Consolas,monospace;font-size:12px}'
    $h = New-Object System.Collections.Generic.List[string]
    $h.Add('<!DOCTYPE html>')
    $h.Add('<html lang="it"><head><meta charset="utf-8">')
    $h.Add('<meta name="viewport" content="width=device-width, initial-scale=1">')
    $h.Add("<title>$([Net.WebUtility]::HtmlEncode($Titolo))</title>")
    $h.Add("<style>$css</style></head><body>")
    $h.Add("<h1>$([Net.WebUtility]::HtmlEncode($Titolo))</h1>")
    $h.Add("<p class=`"stato $Classe`">$([Net.WebUtility]::HtmlEncode($Stato))</p>")
    $h.Add("<p>$([Net.WebUtility]::HtmlEncode($Dettaglio))</p>")
    $h.Add('<table>')
    foreach ($r in $Righe) { $h.Add($r) }
    $h.Add('</table>')
    $h.Add('<p style="color:#555;font-size:12px">Vista generata da GENERA_MANIFEST_HASH.ps1: sola lettura, non modificare a mano.</p>')
    $h.Add('</body></html>')
    [IO.File]::WriteAllText($Percorso, [string]::Join("`n", $h.ToArray()), $utf8)
}
function Get-RigaHtml([string]$a, [string]$b) {
    return "<tr><td>" + [Net.WebUtility]::HtmlEncode($a) + "</td><td>" + [Net.WebUtility]::HtmlEncode($b) + "</td></tr>"
}

function Get-HashNormalizzato([string]$percorso) {
    $bytes = [IO.File]::ReadAllBytes($percorso)
    $ms = New-Object IO.MemoryStream
    for ($i = 0; $i -lt $bytes.Length; $i++) {
        if ($bytes[$i] -eq 13 -and ($i + 1) -lt $bytes.Length -and $bytes[$i + 1] -eq 10) { continue }  # CRLF -> LF
        $ms.WriteByte($bytes[$i])
    }
    $sha = [Security.Cryptography.SHA256]::Create()
    $h = $sha.ComputeHash($ms.ToArray())
    $sha.Dispose(); $ms.Dispose()
    return ([BitConverter]::ToString($h) -replace '-', '').ToLowerInvariant()
}

function Read-Manifest([string]$percorso) {
    $mappa = @{}
    foreach ($riga in [IO.File]::ReadAllLines($percorso, $utf8)) {
        if ($riga -match '^#' -or $riga.Trim() -eq '') { continue }
        $parti = $riga -split '  ', 2
        if ($parti.Count -eq 2) { $mappa[$parti[1]] = $parti[0] }
    }
    return $mappa
}

# ---------------------------------------------------------------- confronto
if ($Confronta -ne '') {
    if (-not (Test-Path -LiteralPath $Confronta)) { Write-Output "ERRORE: manifest da confrontare non trovato: $Confronta"; exit 2 }
    $locale = Join-Path $hashDir ("HASH_GIACOMO_" + $Luogo + ".txt")
    # il manifest locale si rigenera sempre prima del confronto: un file vecchio darebbe un esito falso
    & powershell -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath -Luogo $Luogo
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $locale)) { Write-Output "ERRORE: generazione del manifest locale non riuscita: $locale"; exit 2 }
    $A = Read-Manifest $locale
    $B = Read-Manifest (Resolve-Path -LiteralPath $Confronta).Path
    $soloA = @($A.Keys | Where-Object { -not $B.ContainsKey($_) })
    $soloB = @($B.Keys | Where-Object { -not $A.ContainsKey($_) })
    $diverse = @($A.Keys | Where-Object { $B.ContainsKey($_) -and $A[$_] -ne $B[$_] })
    $identici = ($soloA.Count -eq 0 -and $soloB.Count -eq 0 -and $diverse.Count -eq 0)
    $righeConf = New-Object System.Collections.Generic.List[string]
    $righeConf.Add('<tr><th>Esito</th><th>File</th></tr>')
    foreach ($x in $soloA) { $righeConf.Add((Get-RigaHtml 'solo nel locale' $x)) }
    foreach ($x in $soloB) { $righeConf.Add((Get-RigaHtml "solo nell'altra sede" $x)) }
    foreach ($x in $diverse) { $righeConf.Add((Get-RigaHtml 'contenuto diverso' $x)) }
    if ($identici) { $righeConf.Add('<tr><td colspan="2">Nessuna differenza: il codice puro e identico nelle due sedi.</td></tr>') }
    $titoloConf = if ($identici) { 'Confronto manifest MSYS: IDENTICI' } else { 'Confronto manifest MSYS: DIVERSI' }
    $statoConf = if ($identici) { 'IDENTICI' } else { 'DIVERSI' }
    $classeConf = if ($identici) { 'ok' } else { 'ko' }
    $dettConf = "Locale: $Luogo ($($A.Count) file)   Altra sede: $Confronta ($($B.Count) file)   Generato il $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
    Write-Pagina -Percorso (Join-Path $hashDir ("CONFRONTO_" + $Luogo + ".html")) -Titolo $titoloConf -Stato $statoConf -Classe $classeConf -Dettaglio $dettConf -Righe $righeConf.ToArray()
    Write-Output "Confronto: $locale  <->  $Confronta"
    Write-Output "File nel locale: $($A.Count)   nell'altro: $($B.Count)"
    if ($soloA.Count -eq 0 -and $soloB.Count -eq 0 -and $diverse.Count -eq 0) {
        Write-Output "RISULTATO: IDENTICI. Stesso codice puro nelle due sedi."
        exit 0
    }
    Write-Output "RISULTATO: DIVERSI"
    foreach ($x in $soloA) { Write-Output "  solo qui      : $x" }
    foreach ($x in $soloB) { Write-Output "  solo nell'altra: $x" }
    foreach ($x in $diverse) { Write-Output "  contenuto diverso: $x" }
    exit 1
}

# ---------------------------------------------------------------- generazione
try {
    $cartelleObject = Get-ChildItem -LiteralPath $root -Recurse -Directory -Force |
        Where-Object {
            $_.Name -eq 'OBJECT' -and
            $_.FullName -notmatch '\\(\.git|BACKUP_[^\\]*|LOGS|MDB|AA_SALVATAGGI|06_SALVATAGGI|05_HASH)(\\|$)'
        }

    $voci = New-Object System.Collections.Generic.List[string]
    $mappaHash = @{}
    foreach ($obj in $cartelleObject) {
        $file = Get-ChildItem -LiteralPath $obj.FullName -Recurse -File -Force |
            Where-Object {
                $estensioni -contains $_.Extension.ToLowerInvariant() -and
                $_.FullName -notmatch '\\(\.git|BACKUP_[^\\]*|LOGS)\\'
            }
        foreach ($f in $file) {
            $rel = $f.FullName.Substring($root.Length + 1)
            if ($mappaHash.ContainsKey($rel)) { continue }
            $h = Get-HashNormalizzato $f.FullName
            $mappaHash[$rel] = $h
        }
    }

    $chiavi = [string[]]@($mappaHash.Keys)
    [Array]::Sort($chiavi, [StringComparer]::Ordinal)
    foreach ($k in $chiavi) { $voci.Add("$($mappaHash[$k])  $k") }

    $corpo = [string]::Join("`n", $voci.ToArray())
    $totale = ([BitConverter]::ToString((New-Object Security.Cryptography.SHA256Managed).ComputeHash($utf8.GetBytes($corpo))) -replace '-', '').ToLowerInvariant()

    $testa = New-Object System.Collections.Generic.List[string]
    $testa.Add('# MANIFEST HASH MSYS - codice puro (regola 4 di MSYS_00_REGOLE_CODIFICA.md)')
    $testa.Add("# luogo: $Luogo")
    $testa.Add("# data: $(Get-Date -Format 'yyyy-MM-dd HH:mm')")
    $testa.Add("# file: $($chiavi.Count)")
    $testa.Add("# totale: $totale")
    $testa.Add('# formato: <sha256 normalizzato (CRLF=LF)>  <percorso relativo a MSYS>')

    $out = Join-Path $hashDir ("HASH_GIACOMO_" + $Luogo + ".txt")
    $tutto = [string]::Join("`n", $testa.ToArray()) + "`n" + $corpo + "`n"
    [IO.File]::WriteAllText($out, $tutto, $utf8)
    $righeMan = New-Object System.Collections.Generic.List[string]
    $righeMan.Add('<tr><th>SHA-256 (CRLF=LF)</th><th>File (relativo a MSYS)</th></tr>')
    foreach ($k in $chiavi) { $righeMan.Add((Get-RigaHtml $mappaHash[$k] $k)) }
    $dettMan = "Luogo: $Luogo   File: $($chiavi.Count)   Totale: $totale   Generato il $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
    Write-Pagina -Percorso (Join-Path $hashDir ("HASH_GIACOMO_" + $Luogo + ".html")) -Titolo "Manifest hash MSYS: $Luogo" -Stato "MANIFEST GENERATO: $($chiavi.Count) file" -Classe 'info' -Dettaglio $dettMan -Righe $righeMan.ToArray()
    Write-Output "Manifest scritto: $out"
    Write-Output "Vista HTML: $(Join-Path $hashDir ('HASH_GIACOMO_' + $Luogo + '.html'))"
    Write-Output "File nel manifest: $($chiavi.Count)   totale: $totale"
    exit 0
}
catch {
    Write-Error $_
    exit 2
}
