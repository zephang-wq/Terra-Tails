$ErrorActionPreference = "Stop"
$root = "C:\Users\zepha\OneDrive\Documents\Default Project\terra-tails\data\zones"
foreach ($f in @("portmery.json", "seawall_route.json")) {
    $j = Get-Content (Join-Path $root $f) -Raw | ConvertFrom-Json
    Write-Host ("== " + $f + " id=" + $j.id + " name=" + $j.name)
    Write-Host ("   portals: " + ($j.portals | ForEach-Object { $_.dest_zone + " -> " + $_.dest_tile[0] + "," + $_.dest_tile[1] }) )
    foreach ($n in $j.npcs) {
        Write-Host ("   npc: " + $n.speaker + " @" + $n.tile[0] + "," + $n.tile[1] + " sprite=" + $n.sprite + " lines=" + $n.dialogue.Count)
    }
}
