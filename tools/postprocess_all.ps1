# Post-process all generated art: raw .jpg -> shippable .png (docs/STYLE.md s.8).
# Run: powershell -NoProfile -ExecutionPolicy Bypass -File tools\postprocess_all.ps1
# Exit 0 = all good; exit 1 = some rejected (list printed).
$ErrorActionPreference = "Continue"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$sp = Join-Path $PSScriptRoot "sprite_post.py"

$creatures = @(
 "cinderpup","blazeclaw","torchkit","pyrelion","tidepinch","brineshield","kelpfin","reefmaw",
 "trenchmaw","marshwisp","reedstallion","budlet","thornback","staticrat","sparkmoth","voltrix",
 "anvil_golem","ironkit","boltanvil","ironjaw","fistpup","brawlgate","reaver","quarrylith",
 "boulderhorn","boulderback","duneworm","duneclaw","puffpelt","galecrest","peckling","galewings",
 "chitinbug","chitindrake","mindsprite","psychelot","oraclesprite","brinemite","saltvenom","frostling",
 "glacierhorn","gloomkit","umbrahowl","hollowkit","hollowphant","wyrmkit","skywyrm","drakewing"
)
$portraits = @("marlowe","corin","garrick","nessa","maren","widow_vell","undertow_grunt")

$ok = New-Object System.Collections.Generic.List[string]
$fail = New-Object System.Collections.Generic.List[string]

function Run-One($id, $dir, $extra) {
    $raw = Join-Path $dir ($id + ".jpg")
    $out = Join-Path $dir ($id + ".png")
    if (-not (Test-Path $raw)) { $script:fail.Add("MISSING $id"); return }
    if ($extra -and $extra.Count -gt 0) {
        & python $sp $raw $out @($extra) 2>&1
    } else {
        & python $sp $raw $out 2>&1
    }
    $code = $LASTEXITCODE
    if ($code -eq 0) { $script:ok.Add($id) }
    elseif ($code -eq 2) { $script:fail.Add("COVERAGE $id") }
    else { $script:fail.Add("ERROR($code) $id") }
}

foreach ($id in $creatures) { Run-One $id "assets\sprites\creatures" @() }
foreach ($id in $portraits) { Run-One $id "assets\portraits" @("--size","128","--margin","8") }

Write-Output ""
Write-Output "===== SUMMARY ok=$($ok.Count) fail=$($fail.Count) ====="
if ($fail.Count -gt 0) {
    Write-Output "FAILED:"
    $fail | ForEach-Object { Write-Output "  $_" }
    exit 1
}
