param([string]$Dir = $PSScriptRoot)
$ErrorActionPreference = 'Stop'
$pbiPath  = Join-Path $Dir 'Excel_PowerBI.csv'
$prodPath = Join-Path $Dir 'Excel_Producao.csv'

function Get-Chave([string]$l) { $m = [regex]::Match($l, '\d{44}'); if ($m.Success) { $m.Value } else { $null } }
# Categoria = sufixo da classificacao (tira "STG.XXXX.###"/"STG.GUIA.###" e espacos)
function Get-Cat([string]$s) {
    if (-not $s) { return '' }
    $t = $s.Trim().ToUpper()
    $t = [regex]::Replace($t, '^STG\.\w+\.\d+\s*', '')
    return $t.Trim()
}
function Is-Paga([string]$g) { return [bool]([regex]::IsMatch($g, 'PAGA\s*GUIA')) }
function Mae-State([string]$m) { if ($m -and $m.Trim() -ne '') { 'VIDE' } else { 'MAE' } }

# ---- PRODUCAO (;)  0 GUIA, 2 NF, 4 NOTA_MAE, 5 SUB_LOCATOR, chave=regex ----
$prod = @{}
$pl = Get-Content -LiteralPath $prodPath
for ($i = 1; $i -lt $pl.Count; $i++) {
    $line = $pl[$i]; if ([string]::IsNullOrWhiteSpace($line)) { continue }
    $ch = Get-Chave $line; if (-not $ch) { continue }
    $c = $line -split ';'
    $guia = $c[0].Trim()
    $nf   = if ($c.Count -gt 2) { $c[2].Trim() } else { '' }
    $mae  = if ($c.Count -gt 4) { $c[4].Trim() } else { '' }
    $sub  = if ($c.Count -gt 5) { $c[5].Trim() } else { '' }
    if (-not $prod.ContainsKey($ch)) {
        $prod[$ch] = [ordered]@{ GUIA = $guia; MAE = $mae; NF = $nf; CATS = (New-Object System.Collections.Generic.HashSet[string]); RAWSUB = (New-Object System.Collections.Generic.HashSet[string]) }
    }
    [void]$prod[$ch].CATS.Add((Get-Cat $sub))
    [void]$prod[$ch].RAWSUB.Add($sub)
    if ($mae -ne '') { $prod[$ch].MAE = $mae }
}

# ---- POWERBI (,)  0 ORDEM, 1 GUIA, 2 NF, 4 NOTA_MAE, 5 SUB_LOC, chave=regex ----
$pbi = @{}
$bl = Get-Content -LiteralPath $pbiPath
for ($i = 1; $i -lt $bl.Count; $i++) {
    $line = $bl[$i]; if ([string]::IsNullOrWhiteSpace($line)) { continue }
    $ch = Get-Chave $line; if (-not $ch) { continue }
    $c = $line -split ','
    $guia = $c[1].Trim()
    $nf   = $c[2].Trim()
    $mae  = if ($c.Count -gt 4) { $c[4].Trim() } else { '' }
    $sub  = if ($c.Count -gt 5) { $c[5].Trim() } else { '' }
    if (-not $pbi.ContainsKey($ch)) {
        $pbi[$ch] = [ordered]@{ ORDEM = $c[0].Trim(); GUIA = $guia; NF = $nf; MAE = $mae; CATS = (New-Object System.Collections.Generic.HashSet[string]); RAWSUB = (New-Object System.Collections.Generic.HashSet[string]) }
    }
    [void]$pbi[$ch].CATS.Add((Get-Cat $sub))
    [void]$pbi[$ch].RAWSUB.Add($sub)
    if ($mae -ne '') { $pbi[$ch].MAE = $mae }
}

$common = @($prod.Keys | Where-Object { $pbi.ContainsKey($_) })
$soProd = @($prod.Keys | Where-Object { -not $pbi.ContainsKey($_) })
$soPbi  = @($pbi.Keys  | Where-Object { -not $prod.ContainsKey($_) })

Write-Host "=================== RESUMO ==================="
Write-Host ("Producao (chaves unicas): {0}" -f $prod.Count)
Write-Host ("PowerBI  (chaves unicas): {0}" -f $pbi.Count)
Write-Host ("Em comum:        {0}" -f $common.Count)
Write-Host ("So na Producao:  {0}" -f $soProd.Count)
Write-Host ("So no PowerBI:   {0}" -f $soPbi.Count)

$divs = New-Object System.Collections.Generic.List[object]
foreach ($ch in $common) {
    $p = $prod[$ch]; $b = $pbi[$ch]
    # conjuntos de categoria (sem o numero STG.XXXX.###) dos dois lados devem ser IGUAIS
    $pCats = @($p.CATS | Sort-Object)
    $bCats = @($b.CATS | Sort-Object)
    $catOk = (($pCats -join '~') -eq ($bCats -join '~'))
    $guiaOk = (Is-Paga $p.GUIA) -eq (Is-Paga $b.GUIA)
    $maeOk  = (Mae-State $p.MAE) -eq (Mae-State $b.MAE)
    if (-not ($catOk -and $guiaOk -and $maeOk)) {
        $divs.Add([pscustomobject]@{
            CHAVE = $ch; NF = $b.NF
            CAT_OK = $catOk;  PBI_CATS = ($bCats -join ' | ');  PROD_CATS = ($pCats -join ' | ')
            GUIA_OK = $guiaOk; PBI_GUIA = $b.GUIA;     PROD_GUIA = $p.GUIA
            MAE_OK = $maeOk;  PBI_MAE = (Mae-State $b.MAE); PROD_MAE = (Mae-State $p.MAE)
            PBI_SUBS = (($b.RAWSUB) -join ' | '); PROD_SUBS = (($p.RAWSUB) -join ' | ')
        })
    }
}

Write-Host "`n=============== DIVERGENCIAS (comuns) ==============="
Write-Host ("Total divergentes: {0} de {1}" -f $divs.Count, $common.Count)
$divs | Format-List

# Lado-a-lado de TODAS as chaves em comum (pra inspecao das 2 erradas)
$full = New-Object System.Collections.Generic.List[object]
foreach ($ch in $common) {
    $p = $prod[$ch]; $b = $pbi[$ch]
    $pSubs = (@($p.RAWSUB | Sort-Object) -join ' | ')
    $bSubs = (@($b.RAWSUB | Sort-Object) -join ' | ')
    $full.Add([pscustomobject]@{
        NF = $b.NF; PBI_ORDEM = $b.ORDEM
        SUB_IGUAL = ($pSubs -eq $bSubs)
        PBI_SUBS = $bSubs; PROD_SUBS = $pSubs
        CHAVE = $ch
    })
}
$full | Sort-Object { [int]$_.PBI_ORDEM } | Export-Csv (Join-Path $Dir 'common_full.csv') -NoTypeInformation -Encoding UTF8 -Delimiter ';'
Write-Host ("`nSUB diferentes (raw): {0} de {1}" -f (@($full | Where-Object { -not $_.SUB_IGUAL }).Count), $common.Count)
$soProd | ForEach-Object { [pscustomobject]@{ CHAVE = $_; NF = $prod[$_].NF } } | Export-Csv (Join-Path $Dir 'so_producao.csv') -NoTypeInformation -Encoding UTF8 -Delimiter ';'
$soPbi  | ForEach-Object { [pscustomobject]@{ CHAVE = $_; NF = $pbi[$_].NF; ORDEM = $pbi[$_].ORDEM } } | Export-Csv (Join-Path $Dir 'so_powerbi.csv') -NoTypeInformation -Encoding UTF8 -Delimiter ';'
Write-Host "`nGerados: divergencias_classificacao.csv, so_producao.csv, so_powerbi.csv"
