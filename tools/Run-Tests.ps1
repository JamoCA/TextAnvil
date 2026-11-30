# Runs the TextAnvil unit tests under the installed AutoHotkey v2 interpreter.
# Usage: pwsh -File tools\Run-Tests.ps1 [-Filter <substring>]
# Prints tests\results.txt and exits with the number of failed cases.
param(
	[string]$Filter = ""
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$ahk = "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe"
$runner = Join-Path $root "tests\Run.ahk"
$results = Join-Path $root "tests\results.txt"
if (-not (Test-Path $ahk)) { Write-Error "AutoHotkey v2 not found at $ahk" }
if (-not (Test-Path $runner)) { Write-Error "Test runner not found at $runner" }
if (Test-Path $results) { Remove-Item $results -Force }
$argList = @("/ErrorStdOut", "`"$runner`"")
if ($Filter -ne "") { $argList += "`"$Filter`"" }
$stdout = Join-Path $env:TEMP "textanvil-tests-stdout.txt"
$proc = Start-Process -FilePath $ahk -ArgumentList $argList -Wait -PassThru -NoNewWindow -WorkingDirectory $root -RedirectStandardOutput $stdout
if ((Test-Path $stdout) -and (Get-Item $stdout).Length -gt 0) {
	Write-Host "--- AutoHotkey output (load errors and #Warn diagnostics) ---"
	Get-Content $stdout
	Write-Host "--- results ---"
}
if (Test-Path $results) {
	Get-Content $results
} else {
	Write-Host "No results file was written (load error?). Exit code: $($proc.ExitCode)"
}
exit $proc.ExitCode
