# Builds TextAnvil: compiles TextAnvil.ahk with Ahk2Exe, produces the GUI exe
# and a console-subsystem copy for the command line, copies the docs, runs the
# end-to-end CLI tests against the compiled exe, and zips a release.
# Usage: pwsh -File tools\Build.ps1 [-SkipTests] [-NoZip]
param(
	[switch]$SkipTests,
	[switch]$NoZip
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$ahk2exe = "C:\Program Files\AutoHotkey\Compiler\Ahk2Exe.exe"
$base = "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe"
$dist = Join-Path $root "dist"
$mainScript = Join-Path $root "TextAnvil.ahk"

foreach ($p in @($ahk2exe, $base, $mainScript)) {
	if (-not (Test-Path $p)) { Write-Error "Missing: $p" }
}

# --- version must agree between lib\Version.ahk and the Ahk2Exe directive ---
$versionLine = Get-Content (Join-Path $root "lib\Version.ahk") | Where-Object { $_ -match 'TA_VERSION\s*:=\s*"([^"]+)"' } | Select-Object -First 1
if (-not $versionLine) { Write-Error "TA_VERSION not found in lib\Version.ahk" }
$version = $Matches[1]
$directive = Get-Content $mainScript | Where-Object { $_ -match '^;@Ahk2Exe-SetVersion\s+(\S+)' } | Select-Object -First 1
if (-not $directive) { Write-Error ";@Ahk2Exe-SetVersion directive not found in TextAnvil.ahk" }
if ($Matches[1] -ne $version) { Write-Error "Version mismatch: lib\Version.ahk says $version, TextAnvil.ahk directive says $($Matches[1])" }

# --- ASCII-7 source rule ---
$nonAscii = @()
foreach ($f in (Get-ChildItem (Join-Path $root "lib") -Filter *.ahk) + (Get-ChildItem (Join-Path $root "docs\help") -Filter *.txt) + (Get-Item $mainScript) + (Get-Item (Join-Path $root "TextAnvil.default.ini"))) {
	$bytes = [IO.File]::ReadAllBytes($f.FullName)
	foreach ($b in $bytes) { if ($b -ge 0x80) { $nonAscii += $f.FullName; break } }
}
if ($nonAscii.Count) { Write-Error ("Non-ASCII bytes in source: " + ($nonAscii -join ", ")) }

# --- inputs ---
if (-not (Test-Path (Join-Path $root "data\anyascii.bin"))) { & pwsh -File (Join-Path $root "tools\Build-AnyAsciiData.ps1") }
if (-not (Test-Path (Join-Path $root "build\TextAnvil.ico"))) { & pwsh -File (Join-Path $root "tools\Make-Icon.ps1") }

$guiExe = Join-Path $dist "TextAnvil.exe"
$cliExe = Join-Path $dist "textanvil-cli.exe"

# --- stop a copy of the exe that is running from dist ---
# dist\ is deleted below. A TextAnvil.exe running from it (the login script
# starts one with /child) holds the file open, and Remove-Item would delete the
# rest of dist\ and then fail on the exe. So ask it to exit first, and refuse to
# touch dist\ while it is still running. It is started again after the build.
$relaunchArgs = $null
$runningFromDist = @(Get-Process TextAnvil -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $guiExe })
if ($runningFromDist.Count) {
	$relaunchArgs = "/child"
	$cmdLine = (Get-CimInstance Win32_Process -Filter "ProcessId=$($runningFromDist[0].Id)").CommandLine
	if ($cmdLine -match '^\s*(?:"[^"]*"|\S+)\s+(.+?)\s*$') { $relaunchArgs = $Matches[1] }
	"stopping TextAnvil.exe (PID $($runningFromDist | ForEach-Object Id)) so dist\ can be replaced"
	& $guiExe --exit | Out-Null
	$deadline = (Get-Date).AddSeconds(5)
	while ((Get-Date) -lt $deadline -and (Get-Process -Id $runningFromDist.Id -ErrorAction SilentlyContinue)) { Start-Sleep -Milliseconds 200 }
	$still = @(Get-Process -Id $runningFromDist.Id -ErrorAction SilentlyContinue)
	if ($still.Count) {
		Write-Error ("TextAnvil.exe is still running from dist\ (PID " + ($still.Id -join ", ") + ") and did not answer --exit. It was probably started elevated, which a normal process cannot close. Exit it yourself (tray Exit, or Stop-Process -Id <pid> from an elevated prompt) and run the build again. Nothing in dist\ was changed.")
	}
}

# --- compile ---
# dist\TextAnvil.ini holds the settings of the copy that runs from dist\ (the
# login script's). Carry it across the rebuild so a build does not reset them
# and the relaunched copy does not show the quick start as a first run.
$userIni = Join-Path $dist "TextAnvil.ini"
$iniKeep = $null
if (Test-Path $userIni) {
	$iniKeep = Join-Path $env:TEMP "textanvil-build-settings.ini"
	Copy-Item $userIni $iniKeep -Force
}
if (Test-Path $dist) { Remove-Item $dist -Recurse -Force }
New-Item -ItemType Directory -Path $dist | Out-Null
if ($iniKeep) {
	Copy-Item $iniKeep $userIni
	Remove-Item $iniKeep
	"kept $userIni"
}
$log = Join-Path $dist "ahk2exe.log"
$proc = Start-Process -FilePath $ahk2exe -ArgumentList @("/in", "`"$mainScript`"", "/out", "`"$guiExe`"", "/base", "`"$base`"", "/silent", "verbose") -Wait -PassThru -NoNewWindow -RedirectStandardOutput $log -WorkingDirectory $root
if (Test-Path $log) { Get-Content $log | ForEach-Object { "ahk2exe: $_" } }
if (-not (Test-Path $guiExe)) { Write-Error "Ahk2Exe did not produce $guiExe (exit $($proc.ExitCode))" }
"compiled $guiExe"

# --- console-subsystem copy: patch IMAGE_OPTIONAL_HEADER.Subsystem to 3 ---
$bytes = [IO.File]::ReadAllBytes($guiExe)
$peOffset = [BitConverter]::ToInt32($bytes, 0x3C)
if ($bytes[$peOffset] -ne 0x50 -or $bytes[$peOffset + 1] -ne 0x45) { Write-Error "PE signature not found" }
$subsystemOffset = $peOffset + 4 + 20 + 68
$current = [BitConverter]::ToUInt16($bytes, $subsystemOffset)
if ($current -ne 2) { Write-Error "Unexpected subsystem value $current (expected 2 = GUI)" }
$bytes[$subsystemOffset] = 3
$bytes[$subsystemOffset + 1] = 0
[IO.File]::WriteAllBytes($cliExe, $bytes)
"wrote $cliExe (console subsystem)"

# --- companions ---
foreach ($name in @("TextAnvil.default.ini", "README.md", "LICENSE", "THIRD-PARTY.md")) {
	$src = Join-Path $root $name
	if (Test-Path $src) { Copy-Item $src $dist }
}

# --- end-to-end tests against the compiled CLI ---
if (-not $SkipTests) {
	& pwsh -File (Join-Path $root "tests\Cli.Tests.ps1") -Exe $cliExe
	if ($LASTEXITCODE -ne 0) { Write-Error "Cli.Tests.ps1 failed against $cliExe ($LASTEXITCODE failures)" }
}

# --- release zip: binaries plus sources ---
if (-not $NoZip) {
	$stage = Join-Path $dist "TextAnvil-$version"
	New-Item -ItemType Directory -Path $stage | Out-Null
	foreach ($name in @("TextAnvil.exe", "textanvil-cli.exe", "TextAnvil.default.ini", "README.md", "LICENSE", "THIRD-PARTY.md")) {
		$src = Join-Path $dist $name
		if (Test-Path $src) { Copy-Item $src $stage }
	}
	$srcDir = Join-Path $stage "source"
	New-Item -ItemType Directory -Path $srcDir | Out-Null
	Copy-Item $mainScript $srcDir
	Copy-Item (Join-Path $root "TextAnvil.default.ini") $srcDir
	foreach ($dir in @("lib", "data", "tools", "tests", "build")) {
		$d = Join-Path $root $dir
		if (Test-Path $d) { Copy-Item $d (Join-Path $srcDir $dir) -Recurse }
	}
	New-Item -ItemType Directory -Path (Join-Path $srcDir "docs") | Out-Null
	Copy-Item (Join-Path $root "docs\help") (Join-Path $srcDir "docs\help") -Recurse
	Remove-Item (Join-Path $srcDir "tests\results.txt") -ErrorAction SilentlyContinue
	Remove-Item (Join-Path $srcDir "tests\gui-smoke.txt") -ErrorAction SilentlyContinue
	$zip = Join-Path $dist "TextAnvil-$version.zip"
	Compress-Archive -Path $stage -DestinationPath $zip -Force
	Remove-Item $stage -Recurse -Force
	"wrote $zip"
}
"build ok: TextAnvil $version"
if ($null -ne $relaunchArgs) {
	Start-Process -FilePath $guiExe -ArgumentList $relaunchArgs -WorkingDirectory $dist
	"relaunched TextAnvil.exe $relaunchArgs"
}
