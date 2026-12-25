# Remove raw generated images (intermediate; PNGs are the shippable art)
# plus their .import files, and scratch artifacts.
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$targets = Get-ChildItem -Path assets -Recurse -Include *.jpg, *.webp -File
foreach ($f in $targets) {
    Remove-Item $f.FullName -Force
    $imp = "$($f.FullName).import"
    if (Test-Path $imp) { Remove-Item $imp -Force }
    Write-Output "removed $($f.FullName.Substring($root.Length))"
}

$scratch = @(
    "tools/preview_tiny.png",
    "tools/gut_result.txt",
    "tools/make_preview.py"
)
foreach ($s in $scratch) {
    if (Test-Path $s) {
        Remove-Item $s -Force
        $imp = "$s.import"
        if (Test-Path $imp) { Remove-Item $imp -Force }
        Write-Output "removed $s (scratch)"
    }
}
Write-Output "done"
