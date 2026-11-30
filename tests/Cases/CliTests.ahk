; CLI face: JSON escaping, argument parsing, Cli_Main with a fake console.
Register_CliTests(t) {
	t.Add("cli: json string escaping is pure ascii", Test_Cli_Json)
	t.Add("cli: parse args", Test_Cli_Parse)
	t.Add("cli: main plain and json", Test_Cli_Main)
	t.Add("cli: errors", Test_Cli_Errors)
	t.Add("cli: exit switch", Test_Cli_Exit)
	t.Add("cli: count", Test_Cli_Count)
	t.Add("cli: stats", Test_Cli_Stats)
	t.Add("cli: main mode detection", Test_Main_Mode)
}

Test_Cli_Json(t) {
	; the expected escapes are split so the source stays ASCII-7 and no tool rewrites them
	bs := "\"
	t.Eq('"a\"b\\c\n' bs 'u00e9' bs 'ud83d' bs 'udc51"', Json_Str('a"b\c' "`n" Chr(0xE9) Chr(0x1F451)))
	t.Eq('{"ok":true,"n":2,"types":["a","b"]}', Json_Obj([["ok", Json_Bool(true)], ["n", 2], ["types", ["a", "b"]]]))
	t.Eq('{"text":"0123","zip":"94103","hex":"0x1F","plus":"+5"}', Json_Obj([["text", "0123"], ["zip", "94103"], ["hex", "0x1F"], ["plus", "+5"]]), "numeric-looking strings stay strings")
	t.Eq('{"n":7}', Json_Obj([["n", 7]]), "real integers stay numbers")
	t.Eq('{"f":3.3,"g":100.0}', Json_Obj([["f", 3.3], ["g", 100.0]]), "floats keep one decimal")
}

Test_Cli_Parse(t) {
	o := Cli_ParseArgs(["--type", "striphtml,title", "--json", "--no-protect", "hello", "world"])
	t.Eq("striphtml,title", StrJoin(o["types"], ","))
	t.True(o["json"] && o["protect"] = false)
	t.Eq("hello world", o["text"])
	o := Cli_ParseArgs(["-t", "upper", "--in", "x.txt", "text"])
	t.Eq(1, o["errorCode"], "--in plus positional is a usage error")
	o := Cli_ParseArgs(["--bogus"])
	t.Eq(1, o["errorCode"])
	o := Cli_ParseArgs(["--list", "--json"])
	t.True(o["list"] && o["json"])
	o := Cli_ParseArgs(["-t", "pseudo", "--random", "--seed", "5", "--", "--not-an-option"])
	t.True(o["random"] && o["seed"] = 5 && o["text"] = "--not-an-option")
	o := Cli_ParseArgs(["--exit"])
	t.True(o["exit"] && o["errorCode"] = 0)
}

Test_Cli_Exit(t) {
	; --exit stops a real tray instance, so when one is running (James's own
	; TextAnvil, or a smoke test's) this case is skipped rather than run
	DetectHiddenWindows(true)
	live := WinExist("TextAnvil GUI ahk_class AutoHotkey")
	DetectHiddenWindows(false)
	if (live) {
		t.True(true, "skipped: a TextAnvil instance is running")
		return
	}
	io := FakeIo()
	t.Eq(0, Cli_Main(["--exit"], io))
	t.Eq("TextAnvil is not running`n", io["out"])
	io := FakeIo()
	t.Eq(0, Cli_Main(["--exit", "--json"], io))
	t.Eq('{"ok":true,"version":"' TA_VERSION '","stopped":false}' "`n", io["out"])
}

FakeIo(stdinText := "", redirected := false) {
	io := Map("out", "", "err", "")
	io["stdout"] := (s) => io["out"] .= s
	io["stderr"] := (s) => io["err"] .= s
	io["stdin"] := () => stdinText
	io["stdinRedirected"] := () => redirected
	return io
}

Test_Cli_Main(t) {
	io := FakeIo()
	t.Eq(0, Cli_Main(["--type", "title", "SOME SONG TITLE"], io))
	t.Eq("Some Song Title`n", io["out"])
	io := FakeIo()
	t.Eq(0, Cli_Main(["--type", "title", "--json", "SOME SONG TITLE"], io))
	t.Eq('{"ok":true,"version":"' TA_VERSION '","type":"title","protect":true,"inputLength":15,"outputLength":15,"text":"Some Song Title"}' "`n", io["out"])
	io := FakeIo("from stdin", true)
	t.Eq(0, Cli_Main(["--type", "upper"], io))
	t.Eq("FROM STDIN`n", io["out"])
	io := FakeIo()
	Cli_Main(["--version"], io)
	t.Eq("TextAnvil " TA_VERSION "`n", io["out"])
	io := FakeIo()
	Cli_Main(["--list"], io)
	t.True(InStr(io["out"], "upper`tUPPERCASE`n") = 1)
}

Test_Cli_Errors(t) {
	io := FakeIo()
	t.Eq(2, Cli_Main(["--type", "bogus", "x"], io))
	t.True(InStr(io["err"], "textanvil: Unknown transform type 'bogus'") = 1 && io["out"] = "")
	io := FakeIo()
	t.Eq(2, Cli_Main(["--type", "bogus", "--json", "x"], io))
	t.True(InStr(io["out"], '{"ok":false,"version":"' TA_VERSION '","errorCode":2,"error":"Unknown transform type ' "'bogus'" '","types":["upper",') = 1)
	io := FakeIo()
	t.Eq(1, Cli_Main([], io), "no args in Cli_Main is a usage error; mode detection lives in Main()")
	io := FakeIo()
	t.Eq(3, Cli_Main(["--type", "upper", "--in", A_Temp "\does-not-exist.txt"], io))
}

Test_Cli_Count(t) {
	io := FakeIo()
	t.Eq(0, Cli_Main(["--count", "Hello big  world"], io))
	t.Eq("3 words, 16 characters, 13 without spaces`n", io["out"])
	io := FakeIo()
	t.Eq(0, Cli_Main(["--count", "--json", "Hello big  world"], io))
	t.Eq('{"ok":true,"version":"' TA_VERSION '","words":3,"characters":16,"charactersNoSpaces":13}' "`n", io["out"])
	io := FakeIo()
	t.Eq(1, Cli_Main(["--count", "--type", "upper", "x"], io))
	io := FakeIo()
	t.Eq(0, Cli_Main(["--count", ""], io))
	t.Eq("0 words, 0 characters, 0 without spaces`n", io["out"], "empty input counts zeros")
	io := FakeIo("from stdin", true)
	t.Eq(0, Cli_Main(["--count"], io))
	t.Eq("2 words, 10 characters, 9 without spaces`n", io["out"], "stdin input")
	io := FakeIo()
	Cli_Main(["--help"], io)
	t.True(InStr(io["out"], "--count"), "usage lists --count")
}

Test_Main_Mode(t) {
	m := Main_Mode([])
	t.Eq("gui", m["mode"])
	t.True(!m["hideTray"])
	t.Eq("", m["iniPath"])
	m := Main_Mode(["/child"])
	t.Eq("gui", m["mode"])
	t.True(m["hideTray"])
	m := Main_Mode(["/ini", "C:\x\a.ini", "/CHILD"])
	t.Eq("gui", m["mode"])
	t.True(m["hideTray"])
	t.Eq("C:\x\a.ini", m["iniPath"])
	t.Eq("cli", Main_Mode(["--type", "upper", "x"])["mode"])
	t.Eq("cli", Main_Mode(["/ini"])["mode"], "a dangling /ini is not a gui launch")
	t.Eq("cli", Main_Mode(["/child", "x"])["mode"])
}

Test_Cli_Stats(t) {
	io := FakeIo()
	t.Eq(0, Cli_Main(["--stats", "Hi there. Bye"], io))
	t.True(InStr(io["out"], "Words: 3`nCharacters: 13`n") = 1, io["out"])
	t.True(InStr(io["out"], "`nHidden whitespace: 0`n") > 0)
	io := FakeIo()
	t.Eq(0, Cli_Main(["--stats", "--json", "Hi there. Bye"], io))
	t.Eq('{"ok":true,"version":"' TA_VERSION '","words":3,"characters":13,"charactersNoSpaces":11,"bytesUtf8":13,"lines":1,"sentences":2,"paragraphs":1,"uniqueWords":3,"readingSeconds":1,"averageWordLength":3.3,"averageSentenceLength":1.5,"longestWord":"there","fleschScore":100.0,"fleschLabel":"very easy","urls":0,"emails":0,"numbers":0,"nonAscii":0,"htmlTags":0,"hiddenWhitespaceCount":0,"hiddenWhitespace":[]}' "`n", io["out"])
	io := FakeIo()
	t.Eq(0, Cli_Main(["--stats", "--json", "CA" Chr(0xA0) "TX"], io))
	t.True(InStr(io["out"], '"hiddenWhitespaceCount":1,"hiddenWhitespace":[{"codePoint":"U+00A0","code":"NBSP","name":"no-break space","tier":1,"count":1}]}') > 0, io["out"])
	io := FakeIo()
	t.Eq(1, Cli_Main(["--stats", "--type", "upper", "x"], io), "--stats cannot be combined with --type")
	io := FakeIo()
	t.Eq(1, Cli_Main(["--stats", "--count", "x"], io), "nor with --count")
	io := FakeIo()
	t.Eq(0, Cli_Main(["--count", "Hello big  world"], io))
	t.Eq("3 words, 16 characters, 13 without spaces`n", io["out"], "--count output is unchanged")
	io := FakeIo()
	Cli_Main(["--help"], io)
	t.True(InStr(io["out"], "--stats"), "usage lists --stats")
}
