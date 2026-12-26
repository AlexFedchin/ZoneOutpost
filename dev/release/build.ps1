# Builds a Zone Outpost release: exports the game, gathers the local AI next to
# it and packs everything into a styled Windows installer.
#   powershell -File dev/release/build.ps1 -Version 1.0.0
# Needs: the Godot 4.7.2 export templates (in %APPDATA%\Godot\export_templates),
# Inno Setup 6 (winget install JRSoftware.InnoSetup) and llm/ with llama-server
# and the model. Output: build/release/ZoneOutpost-<version>-Setup.exe and its
# .bin pieces (each under 2 GB, as GitHub releases need). Keep them together.
param([string]$Version = "1.0.0", [switch]$SkipExport)
# Not "Stop": in Windows PowerShell any line Godot writes to stderr would end the
# script. Each step checks its own result instead.
$root = (Resolve-Path "$PSScriptRoot\..\..").Path
$stage = "$root\build\ZoneOutpost"
$out = "$root\build\release"
$godot = Get-ChildItem "$root\engine\Godot_*win64_console.exe" | Select-Object -First 1
$iscc = @("$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe", "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) { throw "Inno Setup 6 is missing: winget install JRSoftware.InnoSetup" }

# 1. the game
if (-not $SkipExport) {
    if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
    New-Item -ItemType Directory -Force $stage | Out-Null
    & "$root\play.ps1" -ImportOnly
    $v = "$Version.0"
    $cfg = "$root\game\export_presets.cfg"
    $text = [IO.File]::ReadAllText($cfg) -replace '(?m)^(application/(file|product)_version)=.*$', "`$1=`"$v`""
    [IO.File]::WriteAllText($cfg, $text)       # no BOM
    & $godot.FullName --headless --path "$root\game" --export-release Windows "$stage\ZoneOutpost.exe" 2>&1 | Out-File "$root\build\export.log"
    if (-not (Test-Path "$stage\ZoneOutpost.pck")) { throw "Export failed: see build\export.log" }
}

# 2. the local AI: llama-server (Vulkan) and the model
$llm = "$stage\llm"
New-Item -ItemType Directory -Force "$llm\models" | Out-Null
foreach ($f in "llama-server.exe", "llama-server-impl.dll", "llama-common.dll", "llama.dll", "mtmd.dll", "libomp.dll", "LICENSE-LLVM-OpenMP") {
    Copy-Item "$root\llm\$f" $llm -Force
    if (-not (Test-Path "$llm\$f")) { throw "$f could not be copied to $llm (an antivirus?): the stalkers' AI would be missing" }
}
Copy-Item "$root\llm\ggml*.dll" $llm -Force
$model = "$root\llm\models\qwen3-4b-instruct-q4km.gguf"
if (-not (Test-Path "$llm\models\$(Split-Path $model -Leaf)")) { Copy-Item $model "$llm\models\" }

# 3. papers
(Get-Content "$PSScriptRoot\ReadMe.txt" -Raw).Replace("{VERSION}", $Version) | Set-Content "$stage\ReadMe.txt" -Encoding utf8
Copy-Item "$root\CREDITS.md" "$stage\Credits.txt" -Force

# 4. Play.exe, which starts the game again if it crashes while compiling shaders
& "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /optimize "/win32icon:$root\game\icon.ico" "/out:$stage\Play.exe" "$PSScriptRoot\Launcher.cs"
if (-not (Test-Path "$stage\Play.exe")) { throw "Launcher build failed" }

# 5. the installer
$png = "$root\build\art\icon.png"
New-Item -ItemType Directory -Force "$root\build\art" | Out-Null
"extends SceneTree`nfunc _init():`n`tvar i := Image.new()`n`ti.load_svg_from_string(FileAccess.get_file_as_string('$($root.Replace('\','/'))/game/icon.svg'), 1.0)`n`ti.save_png('$($png.Replace('\','/'))')`n`tquit()" |
    Set-Content "$root\build\art\icon.gd" -Encoding ascii
& $godot.FullName --headless -s "$root\build\art\icon.gd" 2>&1 | Out-Null
python "$PSScriptRoot\art.py" "$root\build\art" $png | Out-Null
$iss = "$root\build\installer.iss"
# Inno Setup reads non-ASCII text only from UTF-8 with a BOM
[IO.File]::WriteAllText($iss, [IO.File]::ReadAllText("$PSScriptRoot\installer.iss"), (New-Object Text.UTF8Encoding $true))
if (Test-Path $out) { Remove-Item $out -Recurse -Force }
& $iscc /Q "/DVersion=$Version" "/DStage=$stage" "/DArt=$root\build\art" "/DOut=$out" "/DIcon=$root\game\icon.ico" $iss
if ($LASTEXITCODE -ne 0) { throw "Inno Setup failed ($LASTEXITCODE)" }
Get-ChildItem $out | ForEach-Object { "{0,-40} {1,8:N0} MB" -f $_.Name, ($_.Length / 1MB) }
