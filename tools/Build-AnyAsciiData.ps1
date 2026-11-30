# Generates data\anyascii.bin from the AnyAscii Java jar.
# Usage: pwsh -File tools\Build-AnyAsciiData.ps1 [-Jar <path>] [-Out <path>]
# The jar is not in the repository (review is ignored). Fetch anyascii-0.3.3.jar from
# https://repo1.maven.org/maven2/com/anyascii/anyascii/0.3.3/ or pass -Jar.
#
# Layout of anyascii.bin (little-endian):
#   bytes 0-3   "TANV"
#   UInt32      format version (1)
#   UInt32      block count N
#   N x (UInt32 blockNumber, UInt32 payloadOffset, UInt32 payloadLength), sorted by blockNumber
#   payload     the jar's com/anyascii/<block> files, concatenated, unchanged
# payloadOffset is relative to the start of the payload area.
param(
	[string]$Jar = "",
	[string]$Out = ""
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
if ($Jar -eq "") { $Jar = Join-Path $root "review\anyascii\anyascii-0.3.3.jar" }
if ($Out -eq "") { $Out = Join-Path $root "data\anyascii.bin" }
if (-not (Test-Path $Jar)) { Write-Error "Jar not found: $Jar" }

$tmp = Join-Path ([IO.Path]::GetTempPath()) ("anyascii-jar-" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
	$zip = Join-Path $tmp "anyascii.zip"
	Copy-Item $Jar $zip
	$extracted = Join-Path $tmp "x"
	Expand-Archive -Path $zip -DestinationPath $extracted
	$blockDir = Join-Path $extracted "com\anyascii"
	$files = Get-ChildItem $blockDir -File |
		Where-Object { $_.Name -match '^[0-9a-f]{3}$' } |
		Sort-Object { [Convert]::ToInt32($_.Name, 16) }
	if ($files.Count -eq 0) { Write-Error "No block files found under $blockDir" }

	$outDir = Split-Path -Parent $Out
	if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir | Out-Null }
	$fs = [IO.File]::Create($Out)
	$bw = New-Object IO.BinaryWriter($fs)
	try {
		$bw.Write([Text.Encoding]::ASCII.GetBytes("TANV"))
		$bw.Write([UInt32]1)
		$bw.Write([UInt32]$files.Count)
		$offset = 0
		$payloads = New-Object Collections.Generic.List[byte[]]
		foreach ($f in $files) {
			$bytes = [IO.File]::ReadAllBytes($f.FullName)
			$bw.Write([UInt32][Convert]::ToInt32($f.Name, 16))
			$bw.Write([UInt32]$offset)
			$bw.Write([UInt32]$bytes.Length)
			$offset += $bytes.Length
			$payloads.Add($bytes)
		}
		foreach ($p in $payloads) { $bw.Write($p) }
	} finally {
		$bw.Close()
		$fs.Close()
	}
	"$($files.Count) blocks, $offset payload bytes -> $Out"
} finally {
	Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
