param(
    [string]$Base,
    [string]$Pc
)
# Confronta gli HEAD del pull locale con quelli pubblicati dall'altro PC su MSYS_HASH.
# Legge:  MSYS_HASH\git_HASH_PUSH_<altro PC>.txt  (ultima riga per cartella)
#         <Base>\git_HASH_PULL_<PC locale>.txt   (ultima riga per cartella)
# Scrive: <Base>\git_CONFRONTO_HASH.txt

$ErrorActionPreference = 'Stop'
$hashDir = Join-Path $Base 'MSYS_HASH'
$out     = Join-Path $Base 'git_CONFRONTO_HASH.txt'

function Read-Heads([string]$file) {
    $res = @{}
    foreach ($l in Get-Content -LiteralPath $file) {
        if ($l -match '^(\S+ \S+)\s+(\S+)\s+HEAD=(\S+)\s+ORIGIN=(\S+)') {
            $res[$matches[2]] = @{ Head = $matches[3]; Origin = $matches[4]; Ts = $matches[1] }
        }
    }
    return $res
}

$remote = @{}
$pushFiles = Get-ChildItem -LiteralPath $hashDir -Filter 'git_HASH_PUSH_*.txt' -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -ne "git_HASH_PUSH_$Pc.txt" }
foreach ($f in $pushFiles) {
    $r = Read-Heads $f.FullName
    foreach ($k in $r.Keys) { $remote[$k] = $r[$k] }
}

$localFile = Join-Path $Base "git_HASH_PULL_$Pc.txt"
if (-not (Test-Path -LiteralPath $localFile)) {
    "CONFRONTO NON ESEGUITO: file $localFile non trovato" | Set-Content -LiteralPath $out -Encoding utf8
    Get-Content -LiteralPath $out
    exit 0
}
$local = Read-Heads $localFile

$righe = @()
$righe += "CONFRONTO HASH - generato $(Get-Date -Format 'dd/MM/yyyy HH:mm:ss') - PC locale: $Pc"
if ($pushFiles.Count -eq 0) { $righe += 'ATTENZIONE: nessun file git_HASH_PUSH di un altro PC in MSYS_HASH' }
$nDiv = 0; $nUg = 0; $nNo = 0
foreach ($k in ($local.Keys | Sort-Object)) {
    $loc = $local[$k].Head
    if (-not $remote.ContainsKey($k)) {
        $esito = 'NESSUN DATO DALL''ALTRO PC'; $altro = '-'; $nNo++
    } elseif ($remote[$k].Head -eq $loc) {
        $esito = 'UGUALE'; $altro = $remote[$k].Head; $nUg++
    } else {
        $esito = 'DIVERSO'; $altro = $remote[$k].Head; $nDiv++
    }
    $righe += ('{0,-30} locale={1}  altro_PC={2}  {3}' -f $k, $loc, $altro, $esito)
}
$righe += ''
$righe += "RIEPILOGO: uguali=$nUg  diversi=$nDiv  senza_dati=$nNo"
$righe | Set-Content -LiteralPath $out -Encoding utf8
Get-Content -LiteralPath $out
