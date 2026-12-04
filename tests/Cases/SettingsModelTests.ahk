; Settings window model (spec 2026-10-26 section 7): hotkey names in human
; form, the gesture and theme choices, the Menu page rows and their ini
; round trip, field validation, and word lists.
Register_SettingsModelTests(t) {
	t.Add("settings: hotkey in human form", Test_Settings_HotkeyHuman)
	t.Add("settings: gesture and theme choices", Test_Settings_Choices)
	t.Add("settings: menu page rows round-trip the ini", Test_Settings_MenuRows)
	t.Add("settings: validation", Test_Settings_Validate)
	t.Add("settings: word lists", Test_Settings_WordLists)
	t.Add("settings: hotkey box round-trips what it cannot show", Test_Settings_HotkeyValue)
}

Test_Settings_HotkeyHuman(t) {
	t.Eq("Ctrl + Shift + E", Hotkey_Human("^+e"))
	t.Eq("Ctrl + right click", Hotkey_Human("^RButton"))
	t.Eq("Alt + middle click", Hotkey_Human("!MButton"))
	t.Eq("Win + Shift + A", Hotkey_Human("#+a"))
	t.Eq("Alt + F12", Hotkey_Human("!F12"))
	t.Eq("Ctrl + Alt + Space", Hotkey_Human("^!Space"))
	t.Eq("none", Hotkey_Human(""))
}

Test_Settings_Choices(t) {
	g := Settings_Gestures()
	t.Eq(7, g.Length)
	t.Eq("None", g[1][1])
	t.Eq("^RButton", g[2][2])
	t.Eq(2, Settings_GestureIndex("^RButton"))
	t.Eq(1, Settings_GestureIndex(""))
	t.Eq(0, Settings_GestureIndex("MButton"), "a bare button is not offered")
	t.Eq(3, Settings_ThemeIndex("Phosphor"))
	t.Eq(1, Settings_ThemeIndex("nope"))
}

Test_Settings_MenuRows(t) {
	cfg := Config_Defaults()
	rows := Settings_MenuRows(cfg)
	t.Eq(Menu_Catalog().Length, rows.Length)
	t.Eq("upper", rows[1]["id"])
	t.True(rows[1]["shown"])
	t.Eq(1, rows[1]["col"])
	t.Eq(2, rows[rows.Length]["col"], "typeout sits in column 2")
	ini := Settings_MenuIni(rows)
	t.Eq(Config_Get(cfg, "Menu", "Items"), ini["Items"])
	t.Eq("", ini["Hide"])
	t.Eq("case,code | cleanup,special,output | list,align", ini["Columns"])
	cfg := Config_Parse("[Menu]`nItems=title,upper`nHide=toggle`nColumns=case | code,cleanup | special | output`n")
	rows := Settings_MenuRows(cfg)
	t.Eq("title", rows[1]["id"])
	t.Eq("upper", rows[2]["id"])
	t.True(!rows[6]["shown"] && rows[6]["id"] = "toggle", "hidden item listed in catalog order")
	ini := Settings_MenuIni(rows)
	t.Eq("toggle", ini["Hide"])
	t.Eq("case | code,cleanup | special | output,list,align", ini["Columns"], "the list and align groups, in no column, join the last one")
	t.True(!Settings_MenuTooManyColumns(cfg))
	t.True(Settings_MenuTooManyColumns(Config_Parse("[Menu]`nColumns=case | code | cleanup | special | output`n")))
	rows[1]["col"] := 0
	t.True(InStr(Settings_MenuIni(rows)["Columns"], "output,case") > 0, "a group with no column joins the last one")
}

Test_Settings_Validate(t) {
	ok := Map("Behavior.CopyWaitSeconds", "0.3", "Behavior.PasteDelayMs", "100", "TypeOut.MinMs", "50", "TypeOut.MaxMs", "150", "TypeOut.SlowEvery", "3", "TypeOut.SlowMinMs", "150", "TypeOut.SlowMaxMs", "350", "Menu.Items", "upper")
	t.Eq(0, Settings_Validate(ok).Length)
	bad := ok.Clone()
	bad["Behavior.CopyWaitSeconds"] := "9"
	bad["TypeOut.MinMs"] := "200"
	bad["Menu.Items"] := ""
	errs := Settings_Validate(bad)
	t.Eq(3, errs.Length)
	t.True(InStr(errs[1], "Wait for copy") > 0, errs[1])
	bad := ok.Clone()
	bad["Behavior.PasteDelayMs"] := "1.5"
	t.Eq(1, Settings_Validate(bad).Length, "milliseconds are integers")
}

Test_Settings_WordLists(t) {
	t.Eq("a|b|c", StrJoin(Settings_SplitLines("a`r`nb  c`n`n"), "|"))
	t.Eq("a b c", Settings_JoinWords(["a", "b", "c"]))
	t.Eq("a`nb", Settings_LinesFromWords("a b"))
}

Test_Settings_HotkeyValue(t) {
	; the Windows hotkey control shows "" for a Win-key chord and reorders
	; modifiers; the ini value is written back unless the person changed it
	t.Eq("#e", Settings_HotkeyValue("", "", "#e"), "unshowable chord kept")
	t.Eq("^+e", Settings_HotkeyValue("+^e", "+^e", "^+e"), "reordered modifiers kept as written")
	t.Eq("^!x", Settings_HotkeyValue("^!x", "", "#e"), "a new chord wins")
	t.Eq("", Settings_HotkeyValue("", "+^e", "^+e"), "cleared on purpose stays cleared")
}
