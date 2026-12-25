# Post-process all generated art: raw .jpg -> shippable .png (docs/STYLE.md s.8).
# Run: powershell -NoProfile -ExecutionPolicy Bypass -File tools\postprocess_all.ps1
# Exit 0 = all good; exit 1 = some rejected (list printed).
$ErrorActionPreference = "Continue"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$sp = Join-Path $PSScriptRoot "sprite_post.py"
$ap = Join-Path $PSScriptRoot "art_post.py"
$helper = Join-Path $PSScriptRoot "check_art_helper.py"

$creatures = @(
  "cinderpup","blazeclaw","torchkit","pyrelion","tidepinch","brineshield","kelpfin","reefmaw",
  "trenchmaw","marshwisp","reedstallion","budlet","thornback","staticrat","sparkmoth","voltrix",
  "anvil_golem","ironkit","boltanvil","ironjaw","fistpup","brawlgate","reaver","quarrylith",
  "boulderhorn","boulderback","duneworm","duneclaw","puffpelt","galecrest","peckling","galewings",
  "chitinbug","chitindrake","mindsprite","psychelot","oraclesprite","brinemite","saltvenom","frostling",
  "glacierhorn","gloomkit","umbrahowl","hollowkit","hollowphant","wyrmkit","skywyrm","drakewing"
)
# Non-creature art (art_post.py): raw <id>.jpg in the same dir -> <id>.png.
# Self-maintaining lists: every raw .jpg found in each directory is processed,
# so new biome sheets, backdrops and portraits land automatically each wave.
#   tiles: 16px cell sheets (128x32 / 128x64); battle: 1280x720 zone backdrops.
#   portraits: 128px busts (sprite_post.py --size 128 --margin 8).
#   ui: any raw *.jpg processed as a 32px icon.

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

# art_post.py mode (--sheet / --bg / --icon). For --sheet the grid is derived
# from the raw size (cols = W/16, rows = H/16) so 128x32 -> 8x2 and
# 128x64 -> 8x4 both work.
function Run-Art($id, $dir, $mode, $extra) {
    $raw = Join-Path $dir ($id + ".jpg")
    $out = Join-Path $dir ($id + ".png")
    if (-not (Test-Path $raw)) { $script:fail.Add("MISSING $id"); return }
    $args = @()
    if ($mode -eq "sheet") {
        $size = (& python $helper size $raw 2>&1) -join " "
        $parts = $size -split "\s+"
        if ($parts.Count -lt 2 -or $parts[0] -notmatch "^\d+$" -or $parts[1] -notmatch "^\d+$") {
            $script:fail.Add("SIZE? $id"); return
        }
        if ([int]$parts[0] % 16 -ne 0 -or [int]$parts[1] % 16 -ne 0) {
            $script:fail.Add("SIZE? $id"); return
        }
        $args = @("--cols", ([int]$parts[0] / 16).ToString(), "--rows", ([int]$parts[1] / 16).ToString())
    }
    if ($extra -and $extra.Count -gt 0) { $args += $extra }
    if ($args.Count -gt 0) {
        & python $ap ("--" + $mode) $raw $out @($args) 2>&1
    } else {
        & python $ap ("--" + $mode) $raw $out 2>&1
    }
    $code = $LASTEXITCODE
    if ($code -eq 0) { $script:ok.Add($id) }
    else { $script:fail.Add("ERROR($code) $id") }
}

foreach ($id in $creatures) { Run-One $id "assets\sprites\creatures" @() }

$portraitDir = "assets\portraits"
if (Test-Path $portraitDir) {
    Get-ChildItem -Path $portraitDir -Filter *.jpg | Sort-Object Name | ForEach-Object {
        Run-One $_.BaseName $portraitDir @("--size","128","--margin","8")
    }
}
$tileDir = "assets\tiles"
if (Test-Path $tileDir) {
    Get-ChildItem -Path $tileDir -Filter *.jpg | Sort-Object Name | ForEach-Object {
        Run-Art $_.BaseName $tileDir "sheet" @()
    }
}
$battleDir = "assets\battle"
if (Test-Path $battleDir) {
    Get-ChildItem -Path $battleDir -Filter *.jpg | Sort-Object Name | ForEach-Object {
        Run-Art $_.BaseName $battleDir "bg" @()
    }
}
$uiDir = "assets\ui"
if (Test-Path $uiDir) {
    Get-ChildItem -Path $uiDir -Filter *.jpg | Sort-Object Name | ForEach-Object {
        Run-Art $_.BaseName $uiDir "icon" @("--size","32")
    }
}

Write-Output ""
Write-Output "===== SUMMARY ok=$($ok.Count) fail=$($fail.Count) ====="
if ($fail.Count -gt 0) {
    Write-Output "FAILED:"
    $fail | ForEach-Object { Write-Output "  $_" }
    exit 1
}
