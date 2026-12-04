; Menu model: item order and Hide, preferred accelerators, column layout,
; the temporary key map, input resolution, and the terminal capture mode.
Register_MenuModelTests(t) {
	t.Add("menu: items follow Items order, unlisted appended, Hide removes", Test_Menu_ItemsOrderAndHide)
	t.Add("menu: preferred accelerators and no duplicates", Test_Menu_PreferredAccelerators)
	t.Add("menu: columns layout", Test_Menu_Layout)
	t.Add("menu: stray keys close the menu", Test_Menu_KeyMap)
	t.Add("menu: resolve input", Test_Menu_ResolveInput)
	t.Add("menu: capture mode for terminals", Test_Menu_CaptureMode)
	t.Add("menu: window clamped to a work area", Test_Menu_ClampToRect)
	t.Add("menu: stats rows appended with their accelerators", Test_Menu_StatsRows)
	t.Add("menu: count id is ignored silently", Test_Menu_CountIgnored)
}

Test_Menu_ItemsOrderAndHide(t) {
	cfg := Config_Parse("[Menu]`nItems=title,bogus,-,upper`nHide=toggle,count`n")
	items := Gui_MenuItems(cfg)
	t.Eq("title", items[1]["id"])
	t.Eq("upper", items[2]["id"])
	t.Eq("lower", items[3]["id"], "unlisted catalog items follow in catalog order")
	t.Eq(Menu_Catalog().Length - 1 + 2, items.Length, "one hidden, count ignored, two stats rows appended")
	t.Eq("bogus", Gui_MenuItems_Skipped[1])
	for item in items
		t.True(item["id"] != "toggle" && item["id"] != "count", "hidden stays hidden")
	t.Eq("case", items[1]["group"])
	t.Eq("transform", items[1]["kind"])
}

Test_Menu_PreferredAccelerators(t) {
	items := Gui_MenuItems(Config_Defaults())
	byId := Map()
	for item in items
		byId[item["id"]] := item
	t.Eq("x", byId["spaces"]["accel"])
	t.Eq("g", byId["plain"]["accel"])
	t.Eq("j", byId["typeout"]["accel"])
	t.Eq("b", byId["copystats"]["accel"])
	t.Eq("u", byId["upper"]["accel"])
	; every item has a key except list items, which are keyed last from what
	; remains: the first four (the ones most used) get the last four digits
	for item in items {
		if (item["group"] != "list" && item["group"] != "align")
			t.True(item["accel"] != "" && item["accel"] != "p", item["id"] " accelerator")
	}
	for id in ["sort", "sortnocase", "dedupe", "blanks"]
		t.True(Gui_MenuItemAccel(items, id) != "", id " has a key")
	t.True(Gui_MenuItemAccel(items, "hardwrap") = "", "the last list items have no key")
	used := Map()
	for item in items {
		if (item["accel"] = "")
			continue
		t.True(!used.Has(item["accel"]), "duplicate accelerator " item["accel"])
		used[item["accel"]] := true
	}
	t.Eq(Menu_Catalog().Length + 2, items.Length, "every catalog item is shown by default, plus the two stats rows")
}

Test_Menu_Layout(t) {
	cfg := Config_Defaults()
	cols := Gui_Layout(cfg, Gui_MenuItems(cfg))
	t.Eq(3, cols.Length)
	t.Eq("list", cols[3][1]["group"])
	t.Eq("sort", cols[3][1]["items"][1]["id"])
	t.Eq("case", cols[1][1]["group"])
	t.Eq("code", cols[1][2]["group"])
	t.Eq("cleanup", cols[2][1]["group"])
	t.Eq("special", cols[2][2]["group"])
	t.Eq("output", cols[2][3]["group"])
	t.Eq("upper", cols[1][1]["items"][1]["id"])
	t.Eq("typeout", cols[2][3]["items"][2]["id"])
	t.Eq(0, Gui_Layout_Skipped.Length)
	cfg := Config_Parse("[Menu]`nColumns=case,case,nosuch | code`n")
	cols := Gui_Layout(cfg, Gui_MenuItems(cfg))
	t.Eq("nosuch", Gui_Layout_Skipped[1])
	t.Eq(1, cols[1].Length, "repeated group appears once")
	t.Eq("code", cols[2][1]["group"])
	t.Eq("cleanup", cols[2][2]["group"], "omitted groups appended to the last column")
	total := 0
	for col in cols
		for grp in col
			total += grp["items"].Length
	t.Eq(Menu_Catalog().Length, total, "every item exactly once")
	cfg := Config_Parse("[Menu]`nColumns=case | code`nHide=camel,pascal,snake,kebab,constant,slug,keystring`n")
	cols := Gui_Layout(cfg, Gui_MenuItems(cfg))
	t.Eq("cleanup", cols[2][1]["group"], "a group with no items is not drawn")
}

Test_Menu_KeyMap(t) {
	items := Gui_MenuItems(Config_Parse("[Menu]`nItems=upper,title`n"))
	keys := Gui_TempKeyMap(items)
	t.Eq("upper", keys["u"])
	t.Eq("title", keys["t"])
	t.Eq("protect", keys["p"])
	taken := Map()
	taken.CaseSense := "Off"
	for item in items
		taken[item["accel"]] := item["id"]
	Loop 26 {
		c := Chr(96 + A_Index)
		if (c = "p")
			continue
		t.Eq(taken.Has(c) ? taken[c] : "close", keys[c], "letter " c " goes to its item or closes the menu")
	}
	t.Eq("close", keys["Space"])
	t.Eq("close", keys["BackSpace"])
	t.Eq("close", keys["Escape"])
	t.Eq("activate", keys["Enter"])
	t.Eq("move-up", keys["Up"])
	t.Eq("move-down", keys["Down"])
	t.Eq("move-left", keys["Left"])
	t.Eq("move-right", keys["Right"])
	t.Eq("pin", keys["^p"])
	; Shift variants: a shifted accelerator types the result, a shifted stray
	; key closes the menu instead of typing a capital letter over the selection
	t.Eq("type:upper", keys["+u"])
	t.Eq("close", keys["+Tab"])
	t.Eq("close", keys["+Space"])
	t.Eq("close", keys["+BackSpace"])
	t.Eq("close", keys["+p"], "Shift+P is a stray key, not the protect toggle")
	t.Eq("activate-type", keys["+Enter"])
}

Test_Menu_ResolveInput(t) {
	r := Gui_ResolveInput("sel", true, "clip", true)
	t.Eq("selection", r["mode"])
	t.Eq("sel", r["text"])
	r := Gui_ResolveInput("", true, "clip", true)
	t.Eq("clipboard", r["mode"])
	t.Eq("clip", r["text"])
	r := Gui_ResolveInput("", false, "", true)
	t.Eq("none", r["mode"], "image on clipboard and nothing selected")
	r := Gui_ResolveInput("", true, "clip", false)
	t.Eq("none", r["mode"], "fallback disabled")
}

Test_Menu_CaptureMode(t) {
	cfg := Config_Defaults()
	t.Eq("clipboard", Gui_CaptureMode(cfg, "CASCADIA_HOSTING_WINDOW_CLASS", "WindowsTerminal.exe"))
	t.Eq("clipboard", Gui_CaptureMode(cfg, "ConsoleWindowClass", "cmd.exe"))
	t.Eq("clipboard", Gui_CaptureMode(cfg, "PuTTY", "putty.exe"))
	t.Eq("clipboard", Gui_CaptureMode(cfg, "Chrome_WidgetWin_1", "WARP.EXE"), "exe match is case-insensitive")
	t.Eq("copy", Gui_CaptureMode(cfg, "Notepad", "notepad.exe"))
	t.Eq("copy", Gui_CaptureMode(cfg, "Chrome_WidgetWin_1", "Code.exe"))
	custom := Config_Parse("[Apps]`nClipboardOnlyClasses=`nClipboardOnlyExes=myterm.exe`n")
	t.Eq("clipboard", Gui_CaptureMode(custom, "Whatever", "MyTerm.exe"))
	t.Eq("copy", Gui_CaptureMode(custom, "ConsoleWindowClass", "cmd.exe"), "emptied class list no longer matches")
}

Test_Menu_ClampToRect(t) {
	; work area 0,0-1920,1140 (a 1200-tall screen with a 60 px taskbar)
	x := 1700, y := 1000
	Gui_ClampToRect(&x, &y, 500, 550, 0, 0, 1920, 1140)
	t.Eq(1420, x, "pushed left to fit")
	t.Eq(590, y, "pushed up to fit, above the taskbar")
	; a point in the taskbar strip (below the work area) still lands inside it
	x := 100, y := 1170
	Gui_ClampToRect(&x, &y, 500, 550, 0, 0, 1920, 1140)
	t.Eq(100, x)
	t.Eq(590, y)
	; a point left of or above the area snaps to its edge
	x := -40, y := -10
	Gui_ClampToRect(&x, &y, 500, 550, 0, 0, 1920, 1140)
	t.Eq(0, x)
	t.Eq(0, y)
	; a second monitor to the left: coordinates may be negative
	x := -200, y := 900
	Gui_ClampToRect(&x, &y, 500, 550, -1920, 0, 0, 1040)
	t.Eq(-500, x)
	t.Eq(490, y)
}

Test_Menu_StatsRows(t) {
	items := Gui_MenuItems(Config_Defaults())
	n := items.Length
	t.Eq("copystats", items[n - 1]["id"])
	t.Eq("b", items[n - 1]["accel"])
	t.Eq("stats", items[n - 1]["kind"])
	t.Eq("morestats", items[n]["id"])
	t.Eq("More stats...", items[n]["label"])
	t.True(items[n]["accel"] != "", "More stats gets some key")
	t.Eq("f", Gui_MenuItemAccel(items, "fixspaces"))
	t.Eq("m", Gui_MenuItemAccel(items, "striphtml"), "Strip HTML keeps m")
	seen := Map()
	for item in items {
		if (item["accel"] = "")
			continue
		t.True(!seen.Has(item["accel"]), "duplicate accelerator " item["accel"])
		seen[item["accel"]] := true
	}
	stats := Gui_StatsItems(items)
	t.Eq(2, stats.Length)
	cols := Gui_Layout(Config_Defaults(), items)
	for col in cols {
		for grp in col
			t.True(grp["group"] != "stats", "stats never lands in a column")
	}
	keys := Gui_TempKeyMap(items)
	t.Eq("copystats", keys["b"])
	t.Eq("type:copystats", keys["+b"])
	items := Gui_MenuItems(Config_Parse("[Menu]`nHide=copystats`n"))
	t.Eq("copystats", items[items.Length - 1]["id"], "Hide cannot remove the stats rows")
}

Gui_MenuItemAccel(items, id) {
	for item in items {
		if (item["id"] = id)
			return item["accel"]
	}
	return "?"
}

Test_Menu_CountIgnored(t) {
	items := Gui_MenuItems(Config_Parse("[Menu]`nItems=count,upper,bogus`nHide=count`n"))
	t.Eq("upper", items[1]["id"])
	t.Eq("bogus", StrJoin(Gui_MenuItems_Skipped, ","), "count is not reported")
}
