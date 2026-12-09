# Starts Zone Outpost. From VS Code: press F5, or Ctrl+Shift+B.
#   -Editor      open the project in the Godot editor instead
#   -ImportOnly  only prepare new models and textures
param([switch]$Editor, [switch]$ImportOnly)
$root = $PSScriptRoot
$godot = Get-ChildItem "$root\engine\Godot_*win64.exe" -ErrorAction SilentlyContinue | Where-Object Name -notlike '*console*' | Select-Object -First 1
if (-not $godot) { Write-Host "Godot is missing: put Godot_v4.7.2-stable_win64.exe in $root\engine"; exit 1 }

# New or changed models and textures have to be imported once
$stamp = "$root\game\.godot\play_stamp"
$newest = Get-ChildItem "$root\game\assets", "$root\game\addons" -Recurse -File -Include *.glb, *.jpg, *.png, *.ogg, *.gdextension |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not (Test-Path $stamp) -or (Get-Item $stamp).LastWriteTime -lt $newest.LastWriteTime) {
    Write-Host "Preparing models and textures (this can take a minute)..."
    $p = Start-Process $godot.FullName -ArgumentList '--headless', '--path', "`"$root\game`"", '--import' -PassThru -Wait -WindowStyle Hidden
    if ($p.ExitCode -ne 0) { Write-Host "Import failed (code $($p.ExitCode))"; exit 1 }
    Set-Content $stamp (Get-Date) -Encoding utf8
}
if ($ImportOnly) { Write-Host "Ready."; exit 0 }
$a = @('--path', "`"$root\game`"")
if ($Editor) { $a = @('-e') + $a }
Write-Host "Starting Zone Outpost..."
# Godot 4.7.2 sometimes crashes while it compiles shaders for the first time
# (heap corruption, 0xC0000374). What it compiled is kept, so start it again.
for ($i = 0; $i -lt 5; $i++) {
    $p = Start-Process $godot.FullName -ArgumentList $a -PassThru
    $null = $p.Handle
    if (-not $p.WaitForExit(45000) -or $p.ExitCode -ne -1073740940) { break }
    Write-Host "Godot crashed while preparing shaders; starting it again..."
}
