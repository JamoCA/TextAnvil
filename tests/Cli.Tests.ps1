# End-to-end tests for the TextAnvil command line.
# Usage: pwsh -File tests\Cli.Tests.ps1 [-Exe <path to textanvil-cli.exe>]
# Without -Exe the uncompiled script runs under AutoHotkey64.exe.
# Exits with the number of failed cases.
param(
	[string]$Exe = ""
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$ahk = "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe"
$mainScript = Join-Path $root "TextAnvil.ahk"
$script:passed = 0
$script:failed = 0
$utf8 = New-Object Text.UTF8Encoding($false)
$versionLine = Get-Content (Join-Path $root "lib\Version.ahk") | Where-Object { $_ -match 'TA_VERSION\s*:=\s*"([^"]+)"' } | Select-Object -First 1
$version = $Matches[1]

function Invoke-Anvil {
	param([string[]]$Arguments, [string]$StdinText = $null)
	$psi = New-Object Diagnostics.ProcessStartInfo
	if ($Exe -ne "") {
		$psi.FileName = $Exe
	} else {
		$psi.FileName = $ahk
		$psi.ArgumentList.Add("/ErrorStdOut")
		$psi.ArgumentList.Add($mainScript)
	}
	foreach ($a in $Arguments) { $psi.ArgumentList.Add($a) }
	$psi.UseShellExecute = $false
	$psi.RedirectStandardOutput = $true
	$psi.RedirectStandardError = $true
	$psi.RedirectStandardInput = ($null -ne $StdinText)
	$psi.WorkingDirectory = $root
	$p = [Diagnostics.Process]::Start($psi)
	if ($null -ne $StdinText) {
		$bytes = $utf8.GetBytes($StdinText)
		$p.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
		$p.StandardInput.Close()
	}
	$errTask = $p.StandardError.ReadToEndAsync()
	$ms = New-Object IO.MemoryStream
	$p.StandardOutput.BaseStream.CopyTo($ms)
	$p.WaitForExit()
	$outBytes = $ms.ToArray()
	[pscustomobject]@{
		StdoutBytes = $outBytes
		Stdout = $utf8.GetString($outBytes)
		Stderr = $errTask.Result
		ExitCode = $p.ExitCode
	}
}

function Check {
	param([string]$Name, [bool]$Condition, [string]$Detail = "")
	if ($Condition) {
		$script:passed++
		Write-Host "PASS $Name"
	} else {
		$script:failed++
		Write-Host "FAIL $Name $Detail"
	}
}

function Bytes-Equal {
	param([byte[]]$A, [byte[]]$B)
	if ($A.Length -ne $B.Length) { return $false }
	for ($i = 0; $i -lt $A.Length; $i++) { if ($A[$i] -ne $B[$i]) { return $false } }
	return $true
}

function All-Ascii {
	param([byte[]]$Bytes)
	foreach ($b in $Bytes) { if ($b -ge 0x80) { return $false } }
	return $true
}

$eAcute = [string][char]0xE9
$EAcute = [string][char]0xC9
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("textanvil-cli-tests-" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
	# 1 plain upper
	$r = Invoke-Anvil @("--type", "upper", "hello", "world")
	Check "1 plain upper" ($r.Stdout -eq "HELLO WORLD`n" -and $r.ExitCode -eq 0) "got [$($r.Stdout)] exit $($r.ExitCode) err [$($r.Stderr)]"

	# 2 json envelope, pure ascii
	$r = Invoke-Anvil @("--type", "title", "--json", "SOME SONG TITLE")
	$expected = '{"ok":true,"version":"' + $version + '","type":"title","protect":true,"inputLength":15,"outputLength":15,"text":"Some Song Title"}' + "`n"
	Check "2 json envelope" ($r.Stdout -eq $expected) "got [$($r.Stdout)]"
	Check "2 json is ascii" (All-Ascii $r.StdoutBytes)

	# 3 pseudo json escapes
	$r = Invoke-Anvil @("--type", "pseudo", "--json", "Abc")
	Check "3 pseudo json escaped" ($r.Stdout.Contains('\u00c0') -and (All-Ascii $r.StdoutBytes)) "got [$($r.Stdout)]"

	# 4 utf-8 bom input file, crlf preserved, utf-8 no bom output
	$in4 = Join-Path $tmp "in-utf8bom.txt"
	[IO.File]::WriteAllBytes($in4, [byte[]](0xEF, 0xBB, 0xBF) + $utf8.GetBytes("caf" + $eAcute + "`r`nbar"))
	$r = Invoke-Anvil @("--type", "upper", "--in", $in4)
	$want4 = $utf8.GetBytes("CAF" + $EAcute + "`r`nBAR`n")
	Check "4 utf-8 bom input" (Bytes-Equal $r.StdoutBytes $want4) "got [$($r.Stdout)] err [$($r.Stderr)]"

	# 5 utf-16le bom input file
	$in5 = Join-Path $tmp "in-utf16le.txt"
	[IO.File]::WriteAllBytes($in5, [Text.Encoding]::Unicode.GetPreamble() + [Text.Encoding]::Unicode.GetBytes("caf" + $eAcute + "`r`nbar"))
	$r = Invoke-Anvil @("--type", "upper", "--in", $in5)
	Check "5 utf-16le bom input" (Bytes-Equal $r.StdoutBytes $want4) "got [$($r.Stdout)]"

	# 6 --out file
	$out6 = Join-Path $tmp "out.txt"
	$r = Invoke-Anvil @("--type", "upper", "--in", $in4, "--out", $out6)
	$outBytes = [IO.File]::ReadAllBytes($out6)
	Check "6 out file bytes" ((Bytes-Equal $outBytes ($utf8.GetBytes("CAF" + $EAcute + "`r`nBAR"))) -and $r.Stdout -eq "") "stdout [$($r.Stdout)]"
	$r = Invoke-Anvil @("--type", "upper", "--in", $in4, "--out", $out6, "--json")
	Check "6 out file json" ($r.Stdout.Contains('"outFile":') -and -not $r.Stdout.Contains('"text":')) "got [$($r.Stdout)]"

	# 7 stdin
	$r = Invoke-Anvil @("--type", "upper") "from stdin"
	Check "7 stdin" ($r.Stdout -eq "FROM STDIN`n") "got [$($r.Stdout)]"

	# 8 embedded quotes in positional text
	$r = Invoke-Anvil @("--type", "lower", 'say "HI"')
	Check "8 quotes" ($r.Stdout -eq ('say "hi"' + "`n")) "got [$($r.Stdout)]"

	# 9 unknown type
	$r = Invoke-Anvil @("--type", "bogus", "x")
	Check "9 unknown type" ($r.ExitCode -eq 2 -and $r.Stderr.StartsWith("textanvil: Unknown transform type 'bogus'") -and $r.Stdout -eq "") "exit $($r.ExitCode) err [$($r.Stderr)]"

	# 10 exit codes 3 and 4
	$r = Invoke-Anvil @("--in", (Join-Path $tmp "missing.txt"), "--type", "upper")
	Check "10 missing input exit 3" ($r.ExitCode -eq 3) "exit $($r.ExitCode)"
	$r = Invoke-Anvil @("--type", "upper", "--out", (Join-Path $tmp "no-such-dir\x.txt"), "hi")
	Check "10 unwritable output exit 4" ($r.ExitCode -eq 4) "exit $($r.ExitCode)"

	# 11 list
	$r = Invoke-Anvil @("--list")
	Check "11 list plain" ($r.Stdout.StartsWith("upper`tUPPERCASE`n")) "got [$($r.Stdout.Substring(0, [Math]::Min(40, $r.Stdout.Length)))]"
	$r = Invoke-Anvil @("--list", "--json")
	$obj = $r.Stdout | ConvertFrom-Json
	Check "11 list json" ($obj.ok -eq $true -and $obj.types.Count -eq 27) "count $($obj.types.Count)"

	# 12 --ini override
	$ini12 = Join-Path $tmp "custom.ini"
	[IO.File]::WriteAllText($ini12, "[TitleCase]`nAlwaysUpper=zzz`n", $utf8)
	$r = Invoke-Anvil @("--ini", $ini12, "--type", "title", "ZZZ ROCKS")
	Check "12 ini override" ($r.Stdout -eq "ZZZ Rocks`n") "got [$($r.Stdout)]"

	# 13 AnyAscii data reachable (file when uncompiled, embedded resource when compiled)
	$r = Invoke-Anvil @("--type", "ascii", ("caf" + $eAcute + " " + [string][char]0x6DF1 + [string][char]0x5733))
	Check "13 anyascii data" ($r.Stdout -eq "cafe ShenZhen`n") "got [$($r.Stdout)] err [$($r.Stderr)]"

	# 14 numeric-looking text stays a JSON string
	$r = Invoke-Anvil @("--type", "upper", "--json", "0123")
	Check "14 numeric text is a json string" ($r.Stdout.Contains('"text":"0123"')) "got [$($r.Stdout)]"
	$obj = $r.Stdout | ConvertFrom-Json
	Check "14 numeric text parses" ($obj.text -is [string] -and $obj.text -eq "0123") "parsed [$($obj.text)]"
	# 15 count
	$r = Invoke-Anvil @("--count", "a b")
	Check "15 count plain" ($r.Stdout -eq "2 words, 3 characters, 2 without spaces`n" -and $r.ExitCode -eq 0) "got [$($r.Stdout)] exit $($r.ExitCode)"
	$r = Invoke-Anvil @("--count", "--json", "a b")
	$obj = $r.Stdout | ConvertFrom-Json
	Check "15 count json" ($obj.ok -eq $true -and $obj.words -eq 2 -and $obj.characters -eq 3 -and $obj.charactersNoSpaces -eq 2) "got [$($r.Stdout)]"
	$r = Invoke-Anvil @("--count", "   ")
	Check "16 count whitespace-only" ($r.Stdout -eq "0 words, 3 characters, 0 without spaces`n") "got [$($r.Stdout)]"

	# 16 spaces and plain transforms
	$r = Invoke-Anvil @("--type", "spaces", "a   b")
	Check "16 spaces transform" ($r.Stdout -eq "a b`n") "got [$($r.Stdout)]"
	$r = Invoke-Anvil @("--type", "plain,upper", "hi")
	Check "16 plain chain" ($r.Stdout -eq "HI`n") "got [$($r.Stdout)]"

	# 17 stats
	$r = Invoke-Anvil @("--stats", "Hi there. Bye")
	Check "17 stats plain" ($r.Stdout.StartsWith("Words: 3`nCharacters: 13`n") -and $r.ExitCode -eq 0) "got [$($r.Stdout)]"
	$r = Invoke-Anvil @("--stats", "--json", "Hi there. Bye")
	$obj = $r.Stdout | ConvertFrom-Json
	Check "17 stats json" ($obj.ok -eq $true -and $obj.sentences -eq 2 -and $obj.averageWordLength -eq 3.3 -and $obj.longestWord -eq "there" -and $obj.hiddenWhitespace.Count -eq 0) "got [$($r.Stdout)]"
	Check "17 stats json is ascii" (All-Ascii $r.StdoutBytes)
	$r = Invoke-Anvil @("--stats", "--json", ("CA" + [string][char]0xA0 + "TX"))
	$obj = $r.Stdout | ConvertFrom-Json
	Check "17 stats json hidden whitespace" ($obj.hiddenWhitespaceCount -eq 1 -and $obj.hiddenWhitespace[0].code -eq "NBSP") "got [$($r.Stdout)]"
	$r = Invoke-Anvil @("--type", "fixspaces", ("CA" + [string][char]0xA0 + "TX"))
	Check "17 fixspaces" ($r.Stdout -eq "CA TX`n") "got [$($r.Stdout)]"
} finally {
	Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host "$($script:passed) passed, $($script:failed) failed"
exit $script:failed
