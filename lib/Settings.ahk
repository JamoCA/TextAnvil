; Settings window (spec 2026-10-26 section 7): one captioned window with a
; section list on the left and a page on the right. The ini stays the source
; of truth: pages are filled from Config_Load, Apply validates, writes only
; the keys it owns through Config_Write, and re-applies the configuration
; live through Gui_Reload. Quick start, Help, and About share the window
; (section 8). The pure parts (names, choices, validation, the Menu page
; model) live in lib\SettingsModel.ahk.

Settings_State() {
	static ss := ""
	if (!IsObject(ss)) {
		ss := Map()
		ss["gui"] := ""
		ss["page"] := ""
		ss["pages"] := Map()     ; page key -> Array of controls
		ss["ctrls"] := Map()     ; field name -> control
		ss["loaded"] := Map()    ; Section.Key -> value as loaded (dirty check)
		ss["list"] := ""
		ss["status"] := ""
		ss["custGesture"] := ""  ; an ini gesture outside the dropdown, kept unless changed
		ss["hkRaw"] := ""        ; the ini hotkey as written (the box may not show it)
		ss["hkShown"] := ""      ; what the box showed for it at fill time
		ss["menuIds"] := []      ; catalog id per Menu page ListView row
		ss["menuReadOnly"] := false
	}
	return ss
}

; The section list, in order: [key, label]. "sep" is the separator line.
Settings_Pages() {
	return [["hotkeys", "Hotkeys"], ["behavior", "Behavior"], ["menu", "Menu and columns"], ["appearance", "Appearance"], ["typeout", "Type it out"], ["apps", "Terminal apps"], ["titlecase", "Title case words"], ["sep", "----------"], ["quickstart", "Quick start"], ["help", "Help"], ["about", "About"]]
}

Settings_PageIndex(key) {
	for i, p in Settings_Pages() {
		if (p[1] = key)
			return i
	}
	return 1
}

Settings_IsInfoPage(key) {
	return key = "quickstart" || key = "help" || key = "about"
}

; Open the window on a page, or bring the open one to the front and switch.
Settings_Show(page := "") {
	ss := Settings_State()
	if (page = "")
		page := "hotkeys"
	if (IsObject(ss["gui"])) {
		ss["gui"].Show()
		try WinActivate(ss["gui"].Hwnd)
		Settings_SelectPage(page)
		return
	}
	Settings_Build()
	Settings_Fill(Config_Load(Gui_State()["iniPath"]))
	ss["loaded"] := Settings_Collect()
	Settings_SelectPage(page)
	ss["gui"].Show("w620 h470")
}

; ------------------------------------------------------------------ build

Settings_Build() {
	ss := Settings_State()
	ss["pages"] := Map()
	ss["ctrls"] := Map()
	g := Gui("+MinSize620x470 -MaximizeBox", TA_NAME)
	; Settings_Cancel returns 1 when the window stays, which tells the Close
	; and Escape events not to hide it
	g.OnEvent("Close", (*) => Settings_Cancel())
	g.OnEvent("Escape", (*) => Settings_Cancel())
	g.SetFont("s9", "Segoe UI")
	labels := []
	for p in Settings_Pages()
		labels.Push(p[2])
	list := g.AddListBox("x10 y10 w150 h385 vSection", labels)
	list.OnEvent("Change", (*) => Settings_OnList())
	ss["list"] := list
	Settings_BuildHotkeys(g)
	Settings_BuildBehavior(g)
	Settings_BuildMenu(g)
	Settings_BuildAppearance(g)
	Settings_BuildTypeOut(g)
	Settings_BuildApps(g)
	Settings_BuildTitleCase(g)
	Settings_BuildQuickStart(g)
	Settings_BuildHelp(g)
	Settings_BuildAbout(g)
	link := g.AddLink("x10 y412 w260", '<a href="ini">Open TextAnvil.ini in Notepad</a>')
	link.OnEvent("Click", (ctrl, info, href) => Run('notepad.exe "' Gui_State()["iniPath"] '"'))
	ss["btnReset"] := g.AddButton("x300 y405 w120 h26", "Reset this section")
	ss["btnReset"].OnEvent("Click", (*) => Settings_Reset())
	ss["btnCancel"] := g.AddButton("x430 y405 w80 h26", "Cancel")
	ss["btnCancel"].OnEvent("Click", (*) => Settings_Cancel())
	ss["btnApply"] := g.AddButton("x520 y405 w80 h26 +Default", "Apply")
	ss["btnApply"].OnEvent("Click", (*) => Settings_Apply())
	ss["status"] := g.AddText("x10 y440 w600 h20 -Wrap", "")
	ss["gui"] := g
}

; Register a control on a page; it is hidden until the page is selected.
Settings_Reg(key, ctrl, name := "") {
	ss := Settings_State()
	if (!ss["pages"].Has(key))
		ss["pages"][key] := []
	ss["pages"][key].Push(ctrl)
	ctrl.Visible := false
	if (name != "")
		ss["ctrls"][name] := ctrl
	return ctrl
}

; A gray one-line hint under a field.
Settings_Hint(g, key, y, text) {
	c := g.AddText("x175 y" y " w430 h16 c606060", text)
	c.SetFont("s8")
	return Settings_Reg(key, c)
}

; ------------------------------------------------- quick start, help, about

; A read-only, scrolling RichEdit (Msftedit.dll) that shows generated RTF.
; Styles: ES_MULTILINE 0x4, ES_READONLY 0x800, WS_VSCROLL 0x200000,
; ES_AUTOVSCROLL 0x40, WS_EX_CLIENTEDGE 0x200.
Settings_RichEdit(g, opts) {
	static loaded := false
	if (!loaded) {
		DllCall("LoadLibrary", "Str", "Msftedit.dll")
		loaded := true
	}
	ctrl := g.AddCustom("ClassRICHEDIT50W " opts " +0x804 +0x200000 +0x40 +E0x200")
	; EM_SETBKGNDCOLOR 0x443 to the system window color so it matches the dialog
	SendMessage(0x443, 0, DllCall("GetSysColor", "Int", 5, "UInt"), ctrl.Hwnd)
	return ctrl
}

; EM_SETTEXTEX (0x461) with a SETTEXTEX of flags 0 and codepage CP_ACP: the
; RTF is pure ASCII, so the ANSI buffer is lossless.
Settings_SetRtf(ctrl, rtf) {
	setText := Buffer(8, 0)
	buf := Buffer(StrPut(rtf, "CP0"))
	StrPut(rtf, buf, "CP0")
	SendMessage(0x461, setText.Ptr, buf.Ptr, ctrl.Hwnd)
	SendMessage(0xB1, 0, 0, ctrl.Hwnd)    ; EM_SETSEL to the top
}

; Scroll the character at offset to the top line: EM_LINEFROMCHAR (0xC9)
; gives its line, EM_GETFIRSTVISIBLELINE (0xCE) the current top, and
; EM_LINESCROLL (0xB6) moves by the difference; the caret follows.
Settings_ScrollToOffset(ctrl, offset) {
	line := SendMessage(0xC9, offset, 0, ctrl.Hwnd)
	first := SendMessage(0xCE, 0, 0, ctrl.Hwnd)
	SendMessage(0xB6, 0, line - first, ctrl.Hwnd)
	SendMessage(0xB1, offset, offset, ctrl.Hwnd)
}

Settings_BuildQuickStart(g) {
	k := "quickstart"
	Settings_Reg(k, Settings_RichEdit(g, "x175 y14 w430 h335"), "reQuick")
	cb := Settings_Reg(k, g.AddCheckBox("x175 y358 w430 h20", "Show this at startup"), "cbQuickShow")
	cb.OnEvent("Click", (*) => Settings_QuickToggle())
}

Settings_BuildHelp(g) {
	k := "help"
	Settings_Reg(k, g.AddText("x175 y16 w60 h20", "Jump to"))
	dd := Settings_Reg(k, g.AddDropDownList("x235 y12 w370"), "ddHelpJump")
	dd.OnEvent("Change", (*) => Settings_HelpJump())
	Settings_Reg(k, Settings_RichEdit(g, "x175 y42 w430 h348"), "reHelp")
}

Settings_BuildAbout(g) {
	k := "about"
	try Settings_Reg(k, g.AddPicture("x175 y16 w48 h48 Icon1", Gui_IconSource()))
	Settings_Reg(k, Settings_RichEdit(g, "x235 y14 w370 h310"), "reAbout")
	lnk := Settings_Reg(k, g.AddLink("x175 y336 w430 h20", Settings_AboutLinks()), "lnkAbout")
	lnk.OnEvent("Click", (ctrl, info, href) => Settings_AboutLink(href))
}

Settings_AboutLinks() {
	return '<a href="license">MIT License</a>      <a href="site">Web site</a>      <a href="url">Source code</a>      <a href="releases">Releases</a>      <a href="ahk">AutoHotkey</a>'
}

; Render a page file into a RichEdit with the ini values substituted.
Settings_RenderPage(ctrl, name, cfg) {
	blocks := Help_Parse(Help_Substitute(Help_PageText(name), cfg))
	Settings_SetRtf(ctrl, Help_Rtf(blocks))
	return blocks
}

Settings_FillInfo(cfg, pageKey) {
	ss := Settings_State()
	c := ss["ctrls"]
	if (pageKey = "" || pageKey = "quickstart") {
		Settings_RenderPage(c["reQuick"], "quickstart", cfg)
		c["cbQuickShow"].Value := Config_Bool(cfg, "Behavior", "ShowQuickStart", true) ? 1 : 0
	}
	if (pageKey = "" || pageKey = "help") {
		blocks := Settings_RenderPage(c["reHelp"], "help", cfg)
		ss["helpOffsets"] := Help_HeadingOffsets(blocks)
		dd := c["ddHelpJump"]
		dd.Delete()
		dd.Add(Help_Headings(blocks))
	}
	if (pageKey = "" || pageKey = "about") {
		Settings_RenderPage(c["reAbout"], "about", cfg)
		c["lnkAbout"].Text := Settings_AboutLinks()
	}
}

; The quick start checkbox writes its key at once (Apply is disabled on
; that page) and keeps the Behavior page's box in step.
Settings_QuickToggle() {
	ss := Settings_State()
	st := Gui_State()
	value := ss["ctrls"]["cbQuickShow"].Value ? "1" : "0"
	ss["ctrls"]["cbQuickStart"].Value := Integer(value)
	cfg := Config_Load(st["iniPath"])
	if (!cfg.Has("Behavior")) {
		m := Map()
		m.CaseSense := "Off"
		cfg["Behavior"] := m
	}
	cfg["Behavior"]["ShowQuickStart"] := value
	try {
		Config_Write(st["iniPath"], cfg, ["Behavior.ShowQuickStart"])
		st["cfg"]["Behavior"]["ShowQuickStart"] := value
		ss["loaded"]["Behavior.ShowQuickStart"] := value
		Settings_Status(value = "1" ? "The quick start will show at startup" : "The quick start will not show again; it stays in this list")
	} catch Error as e {
		Settings_Status("Could not write TextAnvil.ini: " e.Message, true)
	}
}

; The dropdown lists the headings in page order, so its index picks the
; matching entry of Help_HeadingOffsets (the same heading text can appear
; in body paragraphs, which a text search would land on).
Settings_HelpJump() {
	ss := Settings_State()
	dd := ss["ctrls"]["ddHelpJump"]
	idx := dd.Value
	offsets := ss.Has("helpOffsets") ? ss["helpOffsets"] : []
	if (idx >= 1 && idx <= offsets.Length)
		Settings_ScrollToOffset(ss["ctrls"]["reHelp"], offsets[idx][2])
}

Settings_AboutLink(href) {
	ss := Settings_State()
	c := ss["ctrls"]
	if (href = "license") {
		Settings_SetRtf(c["reAbout"], Help_Rtf(Help_Parse(Help_PageText("license"))))
		c["lnkAbout"].Text := '<a href="about">Back to About</a>'
	} else if (href = "about") {
		Settings_FillInfo(Config_Load(Gui_State()["iniPath"]), "about")
	} else if (href = "site") {
		Run(TA_SITE)
	} else if (href = "url") {
		Run(TA_URL)
	} else if (href = "releases") {
		Run(TA_URL "releases")
	} else if (href = "ahk") {
		Run("https://www.autohotkey.com/")
	}
}

Settings_BuildHotkeys(g) {
	k := "hotkeys"
	Settings_Reg(k, g.AddText("x175 y14 w430 h20", "Open the menu"))
	Settings_Reg(k, g.AddHotkey("x175 y36 w220 h22"), "hkMenu")
	Settings_Hint(g, k, 62, "Click the box and press the keys you want; Backspace clears it. Ctrl, Shift, and Alt combinations. A Win-key chord set in the ini shows as empty here but is kept.")
	Settings_Reg(k, g.AddText("x175 y92 w430 h20", "Mouse gesture"))
	labels := []
	for pair in Settings_Gestures()
		labels.Push(pair[1])
	Settings_Reg(k, g.AddDropDownList("x175 y114 w220", labels), "ddGesture")
	Settings_Hint(g, k, 140, "Opens the menu at the mouse. A bare middle click is not offered: it would block tab-close and autoscroll everywhere.")
	if (A_IsCompiled) {
		; only the compiled exe can be a startup target
		Settings_Reg(k, g.AddCheckBox("x175 y176 w430 h20", "Start TextAnvil when I sign in"), "cbStartup")
		Settings_Hint(g, k, 198, "Adds a shortcut to your Startup folder.")
	}
}

Settings_BuildBehavior(g) {
	k := "behavior"
	Settings_Reg(k, g.AddCheckBox("x175 y14 w430 h20", "Protect URLs, emails, and {placeholders} by default"), "cbProtect")
	Settings_Reg(k, g.AddCheckBox("x175 y40 w430 h20", "Use the clipboard when nothing is selected"), "cbClipFallback")
	Settings_Reg(k, g.AddCheckBox("x175 y66 w430 h20", "Open the menu at the text caret"), "cbMenuAtCaret")
	Settings_Hint(g, k, 86, "Otherwise it opens at the mouse.")
	Settings_Reg(k, g.AddCheckBox("x175 y108 w430 h20", "Show tooltips after a transform"), "cbTooltips")
	Settings_Reg(k, g.AddText("x175 y140 w200 h20", "Wait for copy, seconds"))
	Settings_Reg(k, g.AddEdit("x380 y137 w60 h22"), "edCopyWait")
	Settings_Hint(g, k, 162, "How long to wait for the program to hand over the selection (0.1 to 5).")
	Settings_Reg(k, g.AddText("x175 y190 w200 h20", "Pause before paste, milliseconds"))
	Settings_Reg(k, g.AddEdit("x380 y187 w60 h22 Number"), "edPasteDelay")
	Settings_Hint(g, k, 212, "Pause after Ctrl+V before the clipboard is restored (0 to 2000).")
	Settings_Reg(k, g.AddCheckBox("x175 y244 w430 h20", "Show the quick start at startup"), "cbQuickStart")
}

; The Menu page: a checked ListView of every catalog item in display order
; with its group and column, Move up/down within the group, and a column
; dropdown that moves the whole group.
Settings_BuildMenu(g) {
	k := "menu"
	lv := g.AddListView("x175 y14 w325 h320 Checked -Multi NoSortHdr", ["Item", "Group", "Column"])
	lv.OnEvent("ItemSelect", (ctrl, item, selected) => Settings_MenuSelected(item, selected))
	Settings_Reg(k, lv, "lvMenu")
	up := Settings_Reg(k, g.AddButton("x510 y14 w95 h26", "Move up"), "btnMenuUp")
	up.OnEvent("Click", (*) => Settings_MenuMove(-1))
	down := Settings_Reg(k, g.AddButton("x510 y46 w95 h26", "Move down"), "btnMenuDown")
	down.OnEvent("Click", (*) => Settings_MenuMove(1))
	Settings_Reg(k, g.AddText("x510 y86 w95 h20", "Column"))
	dd := Settings_Reg(k, g.AddDropDownList("x510 y106 w60", ["1", "2", "3", "4"]), "ddMenuColumn")
	dd.OnEvent("Change", (*) => Settings_MenuColumnChanged())
	note := Settings_Reg(k, g.AddText("x510 y150 w95 h80 cB00020", "More than four columns; edit the ini by hand"), "txtMenuNote")
	note.Visible := false
	Settings_Hint(g, k, 340, "Checked items show in the menu. Letters are assigned automatically; the first free letter in the label wins.")
}

Settings_BuildAppearance(g) {
	k := "appearance"
	Settings_Reg(k, g.AddText("x175 y14 w430 h20", "Theme"))
	table := Theme_Table()
	y := 40
	for i, name in Theme_Names() {
		label := StrUpper(SubStr(name, 1, 1)) SubStr(name, 2)
		r := g.AddRadio("x175 y" y " w120 h24" (i = 1 ? " Group" : ""), label)
		Settings_Reg(k, r, "rdTheme" i)
		row := table[name]
		x := 300
		for role in ["bg", "accent", "sel"] {
			Settings_Reg(k, g.AddText("x" x " y" y " w20 h24 Background" row[role], ""))
			x += 20
		}
		y += 32
	}
	Settings_Hint(g, k, y + 4, "The palette's colors: background, accent, and the selected row. The Settings window itself keeps the Windows look.")
}

Settings_BuildTypeOut(g) {
	k := "typeout"
	Settings_Reg(k, g.AddText("x175 y14 w430 h20", "Delay per character, milliseconds"))
	Settings_Reg(k, g.AddText("x175 y40 w40 h20", "from"))
	Settings_Reg(k, g.AddEdit("x215 y37 w60 h22 Number"), "edMinMs")
	Settings_Reg(k, g.AddText("x285 y40 w20 h20", "to"))
	Settings_Reg(k, g.AddEdit("x305 y37 w60 h22 Number"), "edMaxMs")
	Settings_Reg(k, g.AddText("x175 y74 w300 h20", "Longer pause every N characters (0 for never)"))
	Settings_Reg(k, g.AddEdit("x480 y71 w60 h22 Number"), "edSlowEvery")
	Settings_Reg(k, g.AddText("x175 y108 w430 h20", "Longer pause, milliseconds"))
	Settings_Reg(k, g.AddText("x175 y134 w40 h20", "from"))
	Settings_Reg(k, g.AddEdit("x215 y131 w60 h22 Number"), "edSlowMinMs")
	Settings_Reg(k, g.AddText("x285 y134 w20 h20", "to"))
	Settings_Reg(k, g.AddEdit("x305 y131 w60 h22 Number"), "edSlowMaxMs")
	Settings_Reg(k, g.AddText("x175 y172 w430 h20", "Line breaks"))
	Settings_Reg(k, g.AddRadio("x175 y194 w300 h22 Group", "Type a space"), "rdLb1")
	Settings_Reg(k, g.AddRadio("x175 y218 w300 h22", "Shift+Enter"), "rdLb2")
	Settings_Reg(k, g.AddRadio("x175 y242 w300 h22", "Enter"), "rdLb3")
	Settings_Hint(g, k, 266, "Enter sends chat messages and commits renames. Use with care.")
}

Settings_BuildApps(g) {
	k := "apps"
	Settings_Reg(k, g.AddText("x175 y14 w430 h20", "Window classes, one per line"))
	Settings_Reg(k, g.AddEdit("x175 y36 w430 h120 Multi -Wrap VScroll"), "edClasses")
	Settings_Reg(k, g.AddText("x175 y166 w430 h20", "Programs, one per line"))
	Settings_Reg(k, g.AddEdit("x175 y188 w430 h120 Multi -Wrap VScroll"), "edExes")
	Settings_Hint(g, k, 316, "In these windows TextAnvil never sends Ctrl+C. Copy first, then open the menu.")
}

Settings_BuildTitleCase(g) {
	k := "titlecase"
	y := 14
	for pair in [["Small words (kept lowercase inside a title)", "edSmall"], ["Always lowercase", "edLower"], ["Always uppercase", "edUpper"], ["Roman numerals", "edRoman"]] {
		Settings_Reg(k, g.AddText("x175 y" y " w430 h18", pair[1]))
		Settings_Reg(k, g.AddEdit("x175 y" (y + 20) " w430 h62 Multi -Wrap VScroll"), pair[2])
		y += 92
	}
	Settings_Hint(g, k, y, "One word per line; Title Case checks these lists case-insensitively.")
}

; ------------------------------------------------------------------ pages

Settings_OnList() {
	ss := Settings_State()
	idx := ss["list"].Value
	pages := Settings_Pages()
	if (idx < 1 || idx > pages.Length)
		return
	if (pages[idx][1] = "sep") {
		ss["list"].Value := Settings_PageIndex(ss["page"])
		return
	}
	Settings_ShowPage(pages[idx][1])
}

Settings_SelectPage(key) {
	ss := Settings_State()
	ss["list"].Value := Settings_PageIndex(key)
	Settings_ShowPage(key)
}

Settings_ShowPage(key) {
	ss := Settings_State()
	ss["page"] := key
	for pageKey, ctrls in ss["pages"] {
		for c in ctrls
			c.Visible := (pageKey = key)
	}
	if (key = "menu" && ss["ctrls"].Has("txtMenuNote"))
		ss["ctrls"]["txtMenuNote"].Visible := ss["menuReadOnly"]
	info := Settings_IsInfoPage(key)
	ss["btnApply"].Enabled := !info
	ss["btnReset"].Enabled := !info
	ss["btnCancel"].Text := info ? "Close" : "Cancel"
}

; ------------------------------------------------------------- fill, read

; Set the controls of one page (or all) from a parsed configuration.
Settings_Fill(cfg, pageKey := "") {
	ss := Settings_State()
	c := ss["ctrls"]
	if (pageKey = "" || pageKey = "hotkeys") {
		ss["hkRaw"] := Config_Get(cfg, "Hotkeys", "Menu", "")
		c["hkMenu"].Value := ss["hkRaw"]
		ss["hkShown"] := c["hkMenu"].Value
		gesture := Config_Get(cfg, "Hotkeys", "Gesture", "")
		idx := Settings_GestureIndex(gesture)
		dd := c["ddGesture"]
		Settings_DropCustom(dd)
		if (idx) {
			ss["custGesture"] := ""
			dd.Value := idx
		} else {
			ss["custGesture"] := gesture
			dd.Add(["Custom: " gesture])
			dd.Value := Settings_Gestures().Length + 1
		}
		if (c.Has("cbStartup"))
			c["cbStartup"].Value := FileExist(A_Startup "\TextAnvil.lnk") ? 1 : 0
	}
	if (pageKey = "" || pageKey = "behavior") {
		c["cbProtect"].Value := Config_Bool(cfg, "Behavior", "Protect", true) ? 1 : 0
		c["cbClipFallback"].Value := Config_Bool(cfg, "Behavior", "ClipboardFallback", true) ? 1 : 0
		c["cbMenuAtCaret"].Value := Config_Bool(cfg, "Behavior", "MenuAtCaret", true) ? 1 : 0
		c["cbTooltips"].Value := Config_Bool(cfg, "Behavior", "ShowTooltips", true) ? 1 : 0
		c["edCopyWait"].Value := Config_Get(cfg, "Behavior", "CopyWaitSeconds", "0.3")
		c["edPasteDelay"].Value := Config_Get(cfg, "Behavior", "PasteDelayMs", "100")
		c["cbQuickStart"].Value := Config_Bool(cfg, "Behavior", "ShowQuickStart", true) ? 1 : 0
	}
	if (pageKey = "" || pageKey = "menu")
		Settings_MenuFill(cfg)
	if (pageKey = "" || pageKey = "appearance") {
		idx := Settings_ThemeIndex(Config_Get(cfg, "Appearance", "Theme", "graphite"))
		for i, name in Theme_Names()
			c["rdTheme" i].Value := (i = idx) ? 1 : 0
	}
	if (pageKey = "" || pageKey = "typeout") {
		c["edMinMs"].Value := Config_Get(cfg, "TypeOut", "MinMs", "50")
		c["edMaxMs"].Value := Config_Get(cfg, "TypeOut", "MaxMs", "150")
		c["edSlowEvery"].Value := Config_Get(cfg, "TypeOut", "SlowEvery", "3")
		c["edSlowMinMs"].Value := Config_Get(cfg, "TypeOut", "SlowMinMs", "150")
		c["edSlowMaxMs"].Value := Config_Get(cfg, "TypeOut", "SlowMaxMs", "350")
		lb := StrLower(Config_Get(cfg, "TypeOut", "LineBreaks", "space"))
		c["rdLb1"].Value := (lb != "shiftenter" && lb != "enter") ? 1 : 0
		c["rdLb2"].Value := (lb = "shiftenter") ? 1 : 0
		c["rdLb3"].Value := (lb = "enter") ? 1 : 0
	}
	if (pageKey = "" || pageKey = "apps") {
		c["edClasses"].Value := Settings_LinesFromWords(Config_Get(cfg, "Apps", "ClipboardOnlyClasses", ""))
		c["edExes"].Value := Settings_LinesFromWords(Config_Get(cfg, "Apps", "ClipboardOnlyExes", ""))
	}
	if (pageKey = "" || pageKey = "titlecase") {
		c["edSmall"].Value := Settings_LinesFromWords(Config_Get(cfg, "TitleCase", "SmallWords", ""))
		c["edLower"].Value := Settings_LinesFromWords(Config_Get(cfg, "TitleCase", "AlwaysLower", ""))
		c["edUpper"].Value := Settings_LinesFromWords(Config_Get(cfg, "TitleCase", "AlwaysUpper", ""))
		c["edRoman"].Value := Settings_LinesFromWords(Config_Get(cfg, "TitleCase", "RomanNumerals", ""))
	}
	if (pageKey = "" || Settings_IsInfoPage(pageKey))
		Settings_FillInfo(cfg, pageKey)
}

; Remove a "Custom: ..." entry from the gesture dropdown if present.
Settings_DropCustom(dd) {
	n := Settings_Gestures().Length
	try dd.Delete(n + 1)
}

; Fill the Menu page ListView from a configuration.
Settings_MenuFill(cfg) {
	ss := Settings_State()
	c := ss["ctrls"]
	lv := c["lvMenu"]
	lv.Delete()
	ss["menuIds"] := []
	ss["menuReadOnly"] := Settings_MenuTooManyColumns(cfg)
	for row in Settings_MenuRows(cfg) {
		lv.Add(row["shown"] ? "Check" : "", row["label"], row["group"], row["col"])
		ss["menuIds"].Push(row["id"])
	}
	lv.ModifyCol(1, 170)
	lv.ModifyCol(2, 80)
	lv.ModifyCol(3, 55)
	for name in ["lvMenu", "btnMenuUp", "btnMenuDown", "ddMenuColumn"]
		c[name].Enabled := !ss["menuReadOnly"]
	if (ss["page"] = "menu")
		c["txtMenuNote"].Visible := ss["menuReadOnly"]
}

; The Menu page rows as Settings_MenuRows would return them, read back
; from the ListView.
Settings_MenuRowsFromList() {
	ss := Settings_State()
	lv := ss["ctrls"]["lvMenu"]
	rows := []
	loop lv.GetCount() {
		i := A_Index
		rows.Push(Map("id", ss["menuIds"][i], "label", lv.GetText(i, 1), "group", lv.GetText(i, 2), "shown", lv.GetNext(i - 1, "Checked") = i, "col", Integer(lv.GetText(i, 3))))
	}
	return rows
}

Settings_MenuSelected(item, selected) {
	ss := Settings_State()
	if (!selected || !item)
		return
	col := Integer(ss["ctrls"]["lvMenu"].GetText(item, 3))
	ss["ctrls"]["ddMenuColumn"].Value := (col >= 1 && col <= 4) ? col : 4
}

; Move the selected row up or down within its group.
Settings_MenuMove(delta) {
	ss := Settings_State()
	lv := ss["ctrls"]["lvMenu"]
	i := lv.GetNext(0)
	if (!i)
		return
	j := i + delta
	if (j < 1 || j > lv.GetCount() || lv.GetText(i, 2) != lv.GetText(j, 2))
		return
	a := [lv.GetNext(i - 1, "Checked") = i, lv.GetText(i, 1), lv.GetText(i, 2), lv.GetText(i, 3), ss["menuIds"][i]]
	b := [lv.GetNext(j - 1, "Checked") = j, lv.GetText(j, 1), lv.GetText(j, 2), lv.GetText(j, 3), ss["menuIds"][j]]
	lv.Modify(i, (b[1] ? "Check" : "-Check"), b[2], b[3], b[4])
	lv.Modify(j, (a[1] ? "Check" : "-Check") " Select Focus", a[2], a[3], a[4])
	ss["menuIds"][i] := b[5]
	ss["menuIds"][j] := a[5]
}

; The column dropdown moves the selected row's whole group.
Settings_MenuColumnChanged() {
	ss := Settings_State()
	lv := ss["ctrls"]["lvMenu"]
	i := lv.GetNext(0)
	if (!i)
		return
	group := lv.GetText(i, 2)
	col := ss["ctrls"]["ddMenuColumn"].Value
	loop lv.GetCount() {
		if (lv.GetText(A_Index, 2) = group)
			lv.Modify(A_Index, "Col3", col)
	}
}

; Every field of the built pages as Section.Key -> value. The Menu keys are
; left out while the page is read-only, so Apply never rewrites them.
Settings_Collect() {
	ss := Settings_State()
	c := ss["ctrls"]
	f := Map()
	f.CaseSense := "Off"
	f["Hotkeys.Menu"] := Settings_HotkeyValue(c["hkMenu"].Value, ss["hkShown"], ss["hkRaw"])
	idx := c["ddGesture"].Value
	gestures := Settings_Gestures()
	f["Hotkeys.Gesture"] := (idx >= 1 && idx <= gestures.Length) ? gestures[idx][2] : ss["custGesture"]
	f["Behavior.Protect"] := c["cbProtect"].Value ? "1" : "0"
	f["Behavior.ClipboardFallback"] := c["cbClipFallback"].Value ? "1" : "0"
	f["Behavior.MenuAtCaret"] := c["cbMenuAtCaret"].Value ? "1" : "0"
	f["Behavior.ShowTooltips"] := c["cbTooltips"].Value ? "1" : "0"
	f["Behavior.CopyWaitSeconds"] := Trim(c["edCopyWait"].Value, " `t")
	f["Behavior.PasteDelayMs"] := Trim(c["edPasteDelay"].Value, " `t")
	f["Behavior.ShowQuickStart"] := c["cbQuickStart"].Value ? "1" : "0"
	if (!ss["menuReadOnly"]) {
		ini := Settings_MenuIni(Settings_MenuRowsFromList())
		f["Menu.Items"] := ini["Items"]
		f["Menu.Hide"] := ini["Hide"]
		f["Menu.Columns"] := ini["Columns"]
	}
	theme := Theme_Names()[1]
	for i, name in Theme_Names() {
		if (c["rdTheme" i].Value)
			theme := name
	}
	f["Appearance.Theme"] := theme
	f["TypeOut.MinMs"] := Trim(c["edMinMs"].Value, " `t")
	f["TypeOut.MaxMs"] := Trim(c["edMaxMs"].Value, " `t")
	f["TypeOut.SlowEvery"] := Trim(c["edSlowEvery"].Value, " `t")
	f["TypeOut.SlowMinMs"] := Trim(c["edSlowMinMs"].Value, " `t")
	f["TypeOut.SlowMaxMs"] := Trim(c["edSlowMaxMs"].Value, " `t")
	f["TypeOut.LineBreaks"] := c["rdLb3"].Value ? "enter" : (c["rdLb2"].Value ? "shiftenter" : "space")
	f["Apps.ClipboardOnlyClasses"] := Settings_JoinWords(Settings_SplitLines(c["edClasses"].Value))
	f["Apps.ClipboardOnlyExes"] := Settings_JoinWords(Settings_SplitLines(c["edExes"].Value))
	f["TitleCase.SmallWords"] := Settings_JoinWords(Settings_SplitLines(c["edSmall"].Value))
	f["TitleCase.AlwaysLower"] := Settings_JoinWords(Settings_SplitLines(c["edLower"].Value))
	f["TitleCase.AlwaysUpper"] := Settings_JoinWords(Settings_SplitLines(c["edUpper"].Value))
	f["TitleCase.RomanNumerals"] := Settings_JoinWords(Settings_SplitLines(c["edRoman"].Value))
	return f
}

Settings_Dirty() {
	ss := Settings_State()
	now := Settings_Collect()
	for k, v in now {
		if (!ss["loaded"].Has(k) || ss["loaded"][k] != v)
			return true
	}
	return false
}

Settings_Status(text, isError := false) {
	ss := Settings_State()
	ss["status"].SetFont(isError ? "cB00020" : "cDefault")
	ss["status"].Text := text
}

; ------------------------------------------------------------------ actions

Settings_Apply() {
	ss := Settings_State()
	st := Gui_State()
	fields := Settings_Collect()
	errs := Settings_Validate(fields)
	if (errs.Length) {
		Settings_Status(StrJoin(errs, "; "), true)
		return
	}
	menuKey := fields["Hotkeys.Menu"]
	if (menuKey != "" && !Gui_RegisterHotkey(menuKey, (*) => 0)) {
		ss["ctrls"]["hkMenu"].Value := ss["loaded"].Has("Hotkeys.Menu") ? ss["loaded"]["Hotkeys.Menu"] : ""
		Settings_Status("The hotkey could not be registered; the previous one is kept.", true)
		return
	}
	iniPath := st["iniPath"]
	cfg := Config_Load(iniPath)
	keys := []
	for k, v in fields {
		dot := InStr(k, ".")
		section := SubStr(k, 1, dot - 1)
		key := SubStr(k, dot + 1)
		if (!cfg.Has(section)) {
			m := Map()
			m.CaseSense := "Off"
			cfg[section] := m
		}
		cfg[section][key] := v
		keys.Push(k)
	}
	try {
		Config_Write(iniPath, cfg, keys)
	} catch Error as e {
		; the probe above bound a no-op to the chord; put the live one back
		Gui_Reload(st["cfg"])
		Settings_Status("Could not write TextAnvil.ini: " e.Message, true)
		return
	}
	Gui_Reload(Config_Load(iniPath))
	if (ss["ctrls"].Has("cbStartup"))
		Settings_StartupShortcut(ss["ctrls"]["cbStartup"].Value)
	ss["loaded"] := fields
	ss["hkRaw"] := fields["Hotkeys.Menu"]
	ss["hkShown"] := ss["ctrls"]["hkMenu"].Value
	Settings_Status("Settings saved")
}

; Create or remove the Startup-folder shortcut to the running exe.
Settings_StartupShortcut(wanted) {
	path := A_Startup "\TextAnvil.lnk"
	try {
		if (wanted)
			FileCreateShortcut(A_ScriptFullPath, path, A_ScriptDir, "", "Transform selected text in place")
		else if (FileExist(path))
			FileDelete(path)
	}
}

; The current page back to the shipped defaults, unsaved until Apply.
Settings_Reset() {
	ss := Settings_State()
	Settings_Fill(Config_Parse(Config_DefaultText()), ss["page"])
	Settings_Status("Shipped defaults restored on this page; click Apply to keep them")
}

; Returns 1 when the window is kept (the person answered No), else 0.
Settings_Cancel() {
	ss := Settings_State()
	if (!IsObject(ss["gui"]))
		return 0
	if (!Settings_IsInfoPage(ss["page"]) && Settings_Dirty()) {
		if (MsgBox("Discard your changes?", TA_NAME, "YesNo Icon?") != "Yes")
			return 1
	}
	Settings_Destroy()
	return 0
}

Settings_Destroy() {
	ss := Settings_State()
	if (IsObject(ss["gui"])) {
		try ss["gui"].Destroy()
	}
	ss["gui"] := ""
	ss["pages"] := Map()
	ss["ctrls"] := Map()
	ss["page"] := ""
}
