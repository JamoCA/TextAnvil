; Config loading: defaults, parsing, word lists, menu items, overlay.
Register_ConfigTests(t) {
	t.Add("config: defaults parse", Test_Config_Defaults)
	t.Add("config: parse comments and trimming", Test_Config_Parse)
	t.Add("config: word set and menu items", Test_Config_Lists)
	t.Add("config: overlay keeps defaults", Test_Config_Overlay)
	t.Add("config: menu v2 sections", Test_Config_MenuV2)
	t.Add("config: write keeps comments, foreign keys, and line endings", Test_Config_Write)
	t.Add("config: write round trip of the defaults", Test_Config_WriteRoundTrip)
	t.Add("config: write handles hash and semicolon inside values", Test_Config_WriteHashValues)
}

Test_Config_MenuV2(t) {
	cfg := Config_Defaults()
	cols := Config_MenuColumns(cfg)
	t.Eq(3, cols.Length)
	t.Eq("case,code", StrJoin(cols[1], ","))
	t.Eq("cleanup,special,output", StrJoin(cols[2], ","))
	t.Eq("list,align", StrJoin(cols[3], ","))
	t.Eq("graphite", Config_Get(cfg, "Appearance", "Theme"))
	t.Eq("space", Config_Get(cfg, "TypeOut", "LineBreaks"))
	t.Eq("3", Config_Get(cfg, "TypeOut", "SlowEvery"))
	t.Eq("", Config_Get(cfg, "Menu", "Hide"))
	t.True(Config_WordSetIn(cfg, "Apps", "ClipboardOnlyExes").Has("putty.exe"))
	hide := Config_MenuHide(Config_Parse("[Menu]`nHide=a b, c`n"))
	t.True(hide.Has("a") && hide.Has("B") && hide.Has("c") && !hide.Has("d"), "split on commas and spaces, case-insensitive")
	cols := Config_MenuColumns(Config_Parse("[Menu]`nColumns= Case , | code ,, `n"))
	t.Eq("case", cols[1][1])
	t.Eq(1, cols[1].Length, "empties dropped")
	t.Eq("code", cols[2][1])
}

Test_Config_Defaults(t) {
	cfg := Config_Defaults()
	t.Eq("^+e", Config_Get(cfg, "Hotkeys", "Menu"))
	t.Eq("^RButton", Config_Get(cfg, "Hotkeys", "Gesture"))
	t.True(Config_Bool(cfg, "Behavior", "Protect"))
	t.Eq("0.3", Config_Get(cfg, "Behavior", "CopyWaitSeconds"))
	t.True(Config_Bool(cfg, "Behavior", "ShowQuickStart"), "the quick start is on by default")
}

Test_Config_Parse(t) {
	cfg := Config_Parse("; comment`n[Hotkeys]`nMenu = ^+t  `n# another`n[behavior]`nprotect=no`n")
	t.Eq("^+t", Config_Get(cfg, "hotkeys", "menu"))
	t.True(!Config_Bool(cfg, "Behavior", "Protect", true))
	; Chr(59) is ";" - a space followed by a literal semicolon starts an AutoHotkey comment even inside a string
	semi := Chr(59)
	cfg := Config_Parse("[Hotkeys]`nMenu=^+e              " semi " ^ Ctrl, + Shift`n[Behavior]`nProtect=1             # shield things`n[TitleCase]`nAlwaysUpper=r&b ac/dc  " semi " keep`n")
	t.Eq("^+e", Config_Get(cfg, "Hotkeys", "Menu"), "trailing semicolon comment stripped")
	t.True(Config_Bool(cfg, "Behavior", "Protect", false), "trailing hash comment stripped")
	t.Eq("r&b ac/dc", Config_Get(cfg, "TitleCase", "AlwaysUpper"))
}

Test_Config_Lists(t) {
	cfg := Config_Defaults()
	small := Config_WordSet(cfg, "SmallWords")
	t.True(small.Has("of") && small.Has("VS.") && !small.Has("hello"))
	items := Config_MenuItems(cfg)
	t.Eq("upper", items[1])
	t.Eq("camel", items[7])
	t.Eq("typeout", items[items.Length])
}

Test_Config_Overlay(t) {
	path := A_Temp "\textanvil_test.ini"
	FileOpen(path, "w", "UTF-8-RAW").Write("[Behavior]`nProtect=0`n")
	cfg := Config_Load(path)
	t.True(!Config_Bool(cfg, "Behavior", "Protect", true))
	t.Eq("^+e", Config_Get(cfg, "Hotkeys", "Menu"))
	FileDelete(path)
}

Test_Config_Write(t) {
	semi := Chr(59)
	src := "; top comment`r`n[Hotkeys]`r`nMenu=^+e   " semi " the key`r`nGesture=^RButton`r`n`r`n[Custom]`r`nMine=1`r`n`r`n[Behavior]`r`nProtect=1`r`n"
	cfg := Config_Parse(src)
	cfg["Hotkeys"]["Menu"] := "^+t"
	cfg["Behavior"]["ShowQuickStart"] := "0"
	out := Config_WriteText(src, cfg, ["Hotkeys.Menu", "Behavior.ShowQuickStart", "Behavior.Protect"])
	t.Eq("; top comment`r`n[Hotkeys]`r`nMenu=^+t   " semi " the key`r`nGesture=^RButton`r`n`r`n[Custom]`r`nMine=1`r`n`r`n[Behavior]`r`nProtect=1`r`nShowQuickStart=0`r`n", out)
	cfg2 := Config_Parse("[Menu]`nHide=x`n")
	out := Config_WriteText("[Hotkeys]`nMenu=^+e`n", cfg2, ["Menu.Hide"])
	t.Eq("[Hotkeys]`nMenu=^+e`n`n[Menu]`nHide=x`n", out, "missing section appended with LF endings")
	out := Config_WriteText("[Behavior]`nProtect=1", Config_Parse("[Behavior]`nProtect=0`n"), ["Behavior.Protect"])
	t.Eq("[Behavior]`nProtect=0`n", out, "a file without a final newline gets one")
	t.Throws(() => Config_Write(A_Temp "\no-such-dir-" A_TickCount "\x.ini", cfg, ["Hotkeys.Menu"]))
}

Test_Config_WriteRoundTrip(t) {
	text := Config_DefaultText()
	cfg := Config_Parse(text)
	t.Eq(text, Config_WriteText(text, cfg, Config_AllKeys(cfg)), "defaults in, defaults out")
	path := A_Temp "\textanvil_write_test.ini"
	try FileDelete(path)
	cfg["Appearance"]["Theme"] := "ember"
	Config_Write(path, cfg, ["Appearance.Theme"])
	back := FileRead(path, "UTF-8")
	t.True(RegExMatch(back, "m)^Theme=ember$") > 0, "written on any checkout line ending")
	t.True(InStr(back, "; graphite (neutral dark)") > 0, "default comments kept when the file is created")
	bytes := FileRead(path, "RAW")
	t.True(NumGet(bytes, 0, "UChar") != 0xEF, "no BOM")
	FileDelete(path)
}

Test_Config_WriteHashValues(t) {
	semi := Chr(59)
	src := "[Hotkeys]`nMenu=#e`nGesture=#RButton`n[TitleCase]`nAlwaysUpper=usa C#`n[Menu]`nItems=a,b" semi "c`n[Behavior]`nProtect = 1   " semi " keep`n"
	cfg := Config_Parse(src)
	cfg["Hotkeys"]["Menu"] := "^+e"
	cfg["TitleCase"]["AlwaysUpper"] := "usa C# F#"
	cfg["Menu"]["Items"] := "a,b" semi "c,d"
	cfg["Behavior"]["Protect"] := "0"
	out := Config_WriteText(src, cfg, ["Hotkeys.Menu", "Hotkeys.Gesture", "TitleCase.AlwaysUpper", "Menu.Items", "Behavior.Protect"])
	t.Eq("[Hotkeys]`nMenu=^+e`nGesture=#RButton`n[TitleCase]`nAlwaysUpper=usa C# F#`n[Menu]`nItems=a,b" semi "c,d`n[Behavior]`nProtect = 0   " semi " keep`n", out)
	t.Eq(1, StrSplit(out, "Menu=").Length - 1, "no duplicate Menu line")
	back := Config_Parse(out)
	t.Eq("usa C# F#", Config_Get(back, "TitleCase", "AlwaysUpper"), "the parser reads back what the writer wrote")
	t.Eq("0", Config_Get(back, "Behavior", "Protect"))
}
