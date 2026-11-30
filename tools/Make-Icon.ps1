# Draws the TextAnvil icon (an anvil silhouette) at 256, 48, 32, and 16 pixels
# and writes a multi-size .ico with PNG-encoded entries.
# Usage: pwsh -File tools\Make-Icon.ps1 [-Out build\TextAnvil.ico]
param(
	[string]$Out = ""
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot
if ($Out -eq "") { $Out = Join-Path $root "build\TextAnvil.ico" }
$outDir = Split-Path -Parent $Out
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir | Out-Null }

function New-AnvilPng {
	param([int]$Size)
	$bmp = [Drawing.Bitmap]::new($Size, $Size, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
	$g = [Drawing.Graphics]::FromImage($bmp)
	$g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
	$g.Clear([Drawing.Color]::Transparent)
	$ink = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(255, 43, 43, 43))
	$accent = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(255, 214, 126, 44))
	[single]$u = $Size / 16.0
	# top face: wide slab with a horn to the left
	$top = [Drawing.Drawing2D.GraphicsPath]::new()
	$points = [Drawing.PointF[]]@(
		[Drawing.PointF]::new(1.0 * $u, 4.5 * $u),
		[Drawing.PointF]::new(14.5 * $u, 3.5 * $u),
		[Drawing.PointF]::new(14.5 * $u, 7.0 * $u),
		[Drawing.PointF]::new(5.0 * $u, 7.0 * $u),
		[Drawing.PointF]::new(1.0 * $u, 6.0 * $u)
	)
	$top.AddPolygon($points)
	$g.FillPath($ink, $top)
	# waist
	$g.FillRectangle($ink, [single](6.5 * $u), [single](7 * $u), [single](6 * $u), [single](3.5 * $u))
	# base
	$g.FillRectangle($ink, [single](3.5 * $u), [single](10.5 * $u), [single](11 * $u), [single](3 * $u))
	# hot spot on the face
	$g.FillEllipse($accent, [single](8.5 * $u), [single](4.6 * $u), [single](3.2 * $u), [single](1.6 * $u))
	$g.Dispose()
	$ms = New-Object IO.MemoryStream
	$bmp.Save($ms, [Drawing.Imaging.ImageFormat]::Png)
	$bmp.Dispose()
	return $ms.ToArray()
}

$sizes = @(256, 48, 32, 16)
$images = New-Object Collections.Generic.List[byte[]]
foreach ($s in $sizes) { $images.Add([byte[]](New-AnvilPng -Size $s)) }
foreach ($img in $images) { if ($img.Length -lt 100) { Write-Error "PNG encoding produced $($img.Length) bytes" } }

$fs = [IO.File]::Create($Out)
$bw = New-Object IO.BinaryWriter($fs)
try {
	$bw.Write([UInt16]0)            # reserved
	$bw.Write([UInt16]1)            # type: icon
	$bw.Write([UInt16]$sizes.Count)
	$offset = 6 + 16 * $sizes.Count
	for ($i = 0; $i -lt $sizes.Count; $i++) {
		$s = $sizes[$i]
		$bw.Write([byte]($(if ($s -ge 256) { 0 } else { $s })))
		$bw.Write([byte]($(if ($s -ge 256) { 0 } else { $s })))
		$bw.Write([byte]0)          # colors
		$bw.Write([byte]0)          # reserved
		$bw.Write([UInt16]1)        # planes
		$bw.Write([UInt16]32)       # bits per pixel
		$bw.Write([UInt32]$images[$i].Length)
		$bw.Write([UInt32]$offset)
		$offset += $images[$i].Length
	}
	foreach ($img in $images) { $bw.Write([byte[]]$img, 0, $img.Length) }
} finally {
	$bw.Close()
	$fs.Close()
}
"wrote $Out ($($sizes -join ', ') px)"
