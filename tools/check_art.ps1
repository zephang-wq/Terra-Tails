# Verify every expected art file exists and report sizes.
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$creatures = @("cinderpup","blazeclaw","torchkit","pyrelion","tidepinch","brineshield","kelpfin","reefmaw",
 "trenchmaw","marshwisp","reedstallion","budlet","thornback","staticrat","sparkmoth","voltrix",
 "anvil_golem","ironkit","boltanvil","ironjaw","fistpup","brawlgate","reaver","quarrylith",
 "boulderhorn","boulderback","duneworm","duneclaw","puffpelt","galecrest","peckling","galewings",
 "chitinbug","chitindrake","mindsprite","psychelot","oraclesprite","brinemite","saltvenom","frostling",
 "glacierhorn","gloomkit","umbrahowl","hollowkit","hollowphant","wyrmkit","skywyrm","drakewing")
$portraits = @("marlowe","corin","garrick","nessa","maren","widow_vell","undertow_grunt")

$missing = @()
$bad = @()

foreach ($id in $creatures) {
    $f = Join-Path "assets\sprites\creatures" ($id + ".png")
    if (-not (Test-Path $f)) { $missing += ("creature " + $id); continue }
    $len = (Get-Item $f).Length
    if ($len -lt 2000) { $bad += ("TINY(" + $len + "B) creature " + $id) }
}
foreach ($id in $portraits) {
    $f = Join-Path "assets\portraits" ($id + ".png")
    if (-not (Test-Path $f)) { $missing += ("portrait " + $id); continue }
    $len = (Get-Item $f).Length
    if ($len -lt 3000) { $bad += ("TINY(" + $len + "B) portrait " + $id) }
}

Write-Output ("expected creatures=" + $creatures.Count + " portraits=" + $portraits.Count)
Write-Output ("missing=" + $missing.Count + " bad=" + $bad.Count)
foreach ($m in $missing) { Write-Output ("  MISSING " + $m) }
foreach ($b in $bad) { Write-Output ("  BAD " + $b) }
