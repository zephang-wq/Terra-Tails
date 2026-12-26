# Audit existing art assets (dimensions + palette per docs/STYLE.md) and track
# expected-but-not-yet-generated art as PENDING (report only, does not fail).
# Run: powershell -NoProfile -ExecutionPolicy Bypass -File tools\check_art.ps1
# Exit 0 = all existing assets compliant (pending list may be non-empty).
# Exit 1 = an existing asset is broken (list printed).
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$helper = Join-Path $PSScriptRoot "check_art_helper.py"

$creatures = @("cinderpup","blazeclaw","torchkit","pyrelion","tidepinch","brineshield","kelpfin","reefmaw",
  "trenchmaw","marshwisp","reedstallion","budlet","thornback","staticrat","sparkmoth","voltrix",
  "anvil_golem","ironkit","boltanvil","ironjaw","fistpup","brawlgate","reaver","quarrylith",
  "boulderhorn","boulderback","duneworm","duneclaw","puffpelt","galecrest","peckling","galewings",
  "chitinbug","chitindrake","mindsprite","psychelot","oraclesprite","brinemite","saltvenom","frostling",
  "glacierhorn","gloomkit","umbrahowl","hollowkit","hollowphant","wyrmkit","skywyrm","drakewing")
$portraits = @("marlowe","corin","garrick","nessa","maren","widow_vell","undertow_grunt",
  "bramble","doran","oria","veyra","tidewright","orrin","sable","piper","yara","valerius")

$pending = @()
$bad = @()

# Creature PNGs are 64x64 placeholders (~255B) and out of art scope for this
# pass; the 200B floor only catches corrupt/empty files.
foreach ($id in $creatures) {
    $f = Join-Path "assets\sprites\creatures" ($id + ".png")
    if (-not (Test-Path $f)) { $pending += ("creature " + $id); continue }
    $len = (Get-Item $f).Length
    if ($len -lt 200) { $bad += ("BROKEN(" + $len + "B) creature " + $id) }
}
# Portraits that exist must be real art (existing seven are 3.9-8.3KB).
foreach ($id in $portraits) {
    $f = Join-Path "assets\portraits" ($id + ".png")
    if (-not (Test-Path $f)) { $pending += ("portrait " + $id); continue }
    $len = (Get-Item $f).Length
    if ($len -lt 3000) { $bad += ("TINY(" + $len + "B) portrait " + $id) }
}

# Dimension + palette checks for the non-creature art paths (helper reuses
# sprite_post.PALETTE, single source of truth). Absent directories are a
# clean no-op: nothing to check yet. Per-file lines go to $report so the
# function's success stream carries only the count.
$report = @()
function Test-Category([string]$dir, [string]$cat) {
    if (-not (Test-Path $dir)) {
        $script:report += ("skip " + $cat + ": " + $dir + " (directory absent)")
        return 0
    }
    $n = 0
    Get-ChildItem -Path $dir -Filter *.png | Sort-Object Name | ForEach-Object {
        $n++
        $res = & python $helper check $cat $_.FullName 2>&1
        $code = $LASTEXITCODE
        if ($code -eq 0) {
            $script:report += ("PASS " + $cat + " " + $_.Name)
        } else {
            $script:bad += ($cat + " " + $_.Name + ": " + ($res -join " "))
        }
    }
    return $n
}
$tilesN  = Test-Category "assets\tiles"  "tiles"
$battleN = Test-Category "assets\battle" "battle"
$uiN     = Test-Category "assets\ui"     "ui"
$iconsN  = Test-Category "assets\ui\icons" "ui"
foreach ($r in $report) { Write-Output $r }

Write-Output ""
Write-Output ("expected creatures=" + $creatures.Count + " portraits=" + $portraits.Count)
Write-Output ("checked tiles=" + $tilesN + " battle=" + $battleN + " ui=" + $uiN + " ui_icons=" + $iconsN)
Write-Output ("pending=" + $pending.Count + " bad=" + $bad.Count)
foreach ($p in $pending) { Write-Output ("  PENDING " + $p) }
foreach ($b in $bad) { Write-Output ("  BAD " + $b) }

if ($bad.Count -eq 0) {
    if ($pending.Count -eq 0) { Write-Output "OK" }
    else { Write-Output ("OK (" + $pending.Count + " pending)") }
    exit 0
}
exit 1
