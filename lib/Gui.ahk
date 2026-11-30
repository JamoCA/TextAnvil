; GUI face (spec section 6 of the v1 design, section 4 of the menu v2 design):
; tray icon, hotkey and Ctrl+Right-click triggers, selection or clipboard
; capture, a themed two-column non-activating palette, and paste back over
; the selection with the clipboard restored afterward.
;
; The window is created with WS_EX_NOACTIVATE and shown with NoActivate so
; focus stays in the target edit control (the Explorer rename box commits its
; edit the moment it loses focus). While the transient menu is visible, the
; accelerator letters, arrows, Enter, Escape, and a click outside are handled
; through temporary hotkeys that are removed when it closes. The pure parts
; (items, accelerators, layout, key map, capture mode) live in MenuModel.ahk.

Gui_State() {
	static st := ""
	if (!IsObject(st)) {
		st := Map()
		st["cfg"] := ""
		st["protect"] := true
		st["items"] := []
		st["capture"] := ""
		st["gui"] := ""
		st["theme"] := ""
		st["rows"] := []          ; Array of Map(id, kind, accel, col, index, key, label)
		st["rowByHwnd"] := Map()  ; control hwnd -> row number
		st["colRows"] := []       ; per column, the row numbers in it
		st["barHwnds"] := Map()   ; hwnds of the draggable title-bar controls
		st["stats"] := ""         ; Stats_Basic of the current capture
		st["statWarn"] := ""      ; the warning slot control
		st["statValues"] := []    ; the nine value controls, in row order
		st["protectCtrl"] := ""
		st["protectGlyph"] := ""
		st["pinCtrl"] := ""
		st["helpCtrl"] := ""
		st["closeCtrl"] := ""
		st["glyphHwnds"] := Map()  ; hwnd -> "pin" | "help" | "close" (hover recolor)
		st["modeCtrl"] := ""
		st["selected"] := 0
		st["hover"] := 0
		st["pinned"] := false
		st["visible"] := false
		st["busy"] := false
		st["tempKeys"] := []
		st["iniPath"] := ""
		st["messagesOn"] := false
		st["menuKey"] := ""       ; the registered menu hotkey, for Gui_Reload
		st["gesture"] := ""       ; the registered gesture
	}
	return st
}

; Register a hotkey; false (never an exception) when the name is blank,
; malformed, or already taken by something that cannot be overridden.
Gui_RegisterHotkey(keyName, fn) {
	if (keyName = "")
		return false
	try {
		Hotkey(keyName, fn, "On")
		return true
	} catch {
		return false
	}
}

; ------------------------------------------------------------------ startup

; iniPath empty: TextAnvil.ini next to the exe, created from the defaults when
; missing. A given path (the /ini switch) is used as-is and never created.
Gui_Start(hideTray, iniPath := "") {
	st := Gui_State()
	CoordMode("Mouse", "Screen")
	CoordMode("Caret", "Screen")
	CoordMode("ToolTip", "Screen")
	Gui_EnsureSingleInstance()
	if (!A_IsCompiled) {
		; the compiled exe carries the icon as its main icon
		try TraySetIcon(Config_SourceDir() "\build\TextAnvil.ico")
	}
	if (hideTray)
		A_IconHidden := true
	st["iniPath"] := iniPath != "" ? iniPath : A_ScriptDir "\TextAnvil.ini"
	if (iniPath = "" && !FileExist(st["iniPath"])) {
		try {
			FileOpen(st["iniPath"], "w", "UTF-8-RAW").Write(Config_DefaultText())
		} catch {
			TrayTip("Could not create TextAnvil.ini here; running with the built-in defaults.", TA_NAME, "Icon!")
		}
	}
	Gui_Reload(Config_Load(st["iniPath"]))
	if (!st["messagesOn"]) {
		OnMessage(0x200, Gui_OnMouseMove)     ; WM_MOUSEMOVE: hover highlight
		OnMessage(0x201, Gui_OnLButtonDown)   ; WM_LBUTTONDOWN: drag from the title bar
		st["messagesOn"] := true
	}
	Gui_BuildTray()
	; the quick start page, two seconds after the hotkeys are live, until the
	; person unchecks "Show this at startup" (spec 8.1); /child does not
	; suppress it
	if (Config_Bool(st["cfg"], "Behavior", "ShowQuickStart", true))
		SetTimer(() => Settings_Show("quickstart"), -2000)
	Persistent(true)
}

; Apply a configuration live: close any palette and More stats window,
; release the previous hotkey and gesture, then take the items, theme,
; layout, and hotkeys from cfg, as startup does. Returns Map(menuOk,
; gestureOk). A pinned palette is closed too; the person re-pins.
Gui_Reload(cfg) {
	st := Gui_State()
	Gui_Close()
	StatsWin_Close()
	for key in ["menuKey", "gesture"] {
		if (st[key] != "") {
			try Hotkey(st[key], "Off")
		}
	}
	st["cfg"] := cfg
	st["protect"] := Config_Bool(cfg, "Behavior", "Protect", true)
	st["items"] := Gui_MenuItems(cfg)
	if (Gui_MenuItems_Skipped.Length)
		TrayTip("Unknown menu items ignored: " StrJoin(Gui_MenuItems_Skipped, ", "), TA_NAME, "Icon!")
	themeName := Config_Get(cfg, "Appearance", "Theme", "graphite")
	st["theme"] := Theme_Get(themeName)
	if (st["theme"]["fallback"])
		TrayTip("Unknown theme '" themeName "'; using graphite. Themes: " StrJoin(Theme_Names(), ", "), TA_NAME, "Icon!")
	Gui_Layout(cfg, st["items"])
	if (Gui_Layout_Skipped.Length)
		TrayTip("Unknown menu groups in Columns ignored: " StrJoin(Gui_Layout_Skipped, ", "), TA_NAME, "Icon!")
	menuKey := Config_Get(cfg, "Hotkeys", "Menu", "^+e")
	gesture := Config_Get(cfg, "Hotkeys", "Gesture", "^RButton")
	okMenu := Gui_RegisterHotkey(menuKey, (*) => Gui_Trigger("hotkey"))
	okGesture := Gui_RegisterHotkey(gesture, (*) => Gui_Trigger("gesture"))
	st["menuKey"] := okMenu ? menuKey : ""
	st["gesture"] := okGesture ? gesture : ""
	if (menuKey != "" && !okMenu)
		TrayTip("The menu hotkey '" menuKey "' could not be registered. Change it under Settings.", TA_NAME, "Icon!")
	if (gesture != "" && !okGesture)
		TrayTip("The gesture '" gesture "' could not be registered. Change it under Settings.", TA_NAME, "Icon!")
	return Map("menuOk", okMenu, "gestureOk", okGesture)
}

; One tray utility at a time: a new start replaces the running one. The
; script's hidden main window carries the title "TextAnvil GUI" as the marker.
Gui_EnsureSingleInstance() {
	DetectHiddenWindows(true)
	old := WinExist("TextAnvil GUI ahk_class AutoHotkey")
	if (old && old != A_ScriptHwnd) {
		try WinClose(old)
		try WinWaitClose(old, , 2)
	}
	WinSetTitle("TextAnvil GUI", A_ScriptHwnd)
}

; Stop a running tray utility (the --exit switch). True when one was found.
Gui_StopRunningInstance() {
	DetectHiddenWindows(true)
	w := WinExist("TextAnvil GUI ahk_class AutoHotkey")
	if (!w || w = A_ScriptHwnd)
		return false
	try WinClose(w)
	try WinWaitClose(w, , 3)
	return true
}

Gui_BuildTray() {
	st := Gui_State()
	tray := A_TrayMenu
	tray.Delete()
	tray.Add("Open menu now", (*) => Gui_Trigger("tray"))
	tray.Add("Settings...", (*) => Settings_Show("hotkeys"))
	tray.Add("Reload", (*) => Reload())
	tray.Add("About", (*) => Settings_Show("about"))
	tray.Add()
	tray.Add("Exit", (*) => ExitApp())
	tray.Default := "Open menu now"
	A_IconTip := TA_NAME
}

; ------------------------------------------------------------------ capture

Gui_Trigger(source) {
	st := Gui_State()
	if (Gui_Busy())
		return
	if (st["visible"]) {
		if (st["pinned"]) {
			; pinned: bring the palette to the front where it is
			try WinMoveTop(st["gui"].Hwnd)
			return
		}
		Gui_Close()
		return
	}
	Gui_WaitModifiers()
	cap := Gui_Capture()
	if (cap["mode"] = "none") {
		Gui_Tip("Nothing selected and clipboard has no text")
		return
	}
	st["capture"] := cap
	StatsWin_Close()    ; a new transient menu replaces an open More stats window
	Gui_ShowMenu(cap, source)
}

; True (with a tooltip) while a type-out or paste is in progress: a second
; activation would send Ctrl+C into the document mid-typing and interleave
; two runs of keystrokes.
Gui_Busy() {
	st := Gui_State()
	if (!st["busy"])
		return false
	Gui_Tip("Still typing (Escape stops it)")
	return true
}

; Let the triggering chord finish before sending Ctrl+C: a modifier still
; down (or still being released) would turn the copy into a bare "c" or the
; later paste into Ctrl+Shift+V.
Gui_WaitModifiers() {
	for key in ["Ctrl", "Shift", "Alt", "LWin", "RWin", "RButton"]
		KeyWait(key)
	Sleep(30)
}

; Capture the input from the active window. Returns Map with mode
; (selection / clipboard / none), text, hwnd, saved (ClipboardAll for the
; restore), captureMode (copy / clipboard), and terminal (Bool).
; Terminal windows (captureMode "clipboard") never receive Ctrl+C: the
; clipboard text is the input as-is. While pinned, the clipboard fallback is
; off for ordinary windows, so a click with nothing selected does nothing.
Gui_Capture(pinned := false) {
	st := Gui_State()
	cfg := st["cfg"]
	hwnd := WinExist("A")
	winClass := ""
	exeName := ""
	if (hwnd) {
		try winClass := WinGetClass(hwnd)
		try exeName := WinGetProcessName(hwnd)
	}
	captureMode := Gui_CaptureMode(cfg, winClass, exeName)
	terminal := (captureMode = "clipboard")
	saved := ClipboardAll()
	savedHasText := DllCall("IsClipboardFormatAvailable", "UInt", 13) ? true : false
	savedText := savedHasText ? A_Clipboard : ""
	if (terminal) {
		r := Gui_ResolveInput("", savedHasText, savedText, true)
	} else {
		A_Clipboard := ""
		Send("^c")
		waitSeconds := Config_Get(cfg, "Behavior", "CopyWaitSeconds", "0.3")
		got := ClipWait(IsNumber(waitSeconds) ? waitSeconds : 0.3)
		selection := got ? A_Clipboard : ""
		A_Clipboard := saved
		fallback := pinned ? false : Config_Bool(cfg, "Behavior", "ClipboardFallback", true)
		r := Gui_ResolveInput(selection, savedHasText, savedText, fallback)
	}
	; clipText: the clipboard as it was before the capture, for "Type it out"
	return Map("mode", r["mode"], "text", r["text"], "hwnd", hwnd, "saved", saved, "captureMode", captureMode, "terminal", terminal, "clipText", savedText)
}

; Title-bar mode text for a capture.
Gui_ModeText(cap) {
	s := (cap["mode"] = "selection" ? "Selection" : "Clipboard") " (" StrLen(cap["text"]) " chars)"
	if (cap["terminal"])
		s .= " - terminal"
	return s
}

; ------------------------------------------------------------------- window

; Metrics in logical pixels (AutoHotkey scales the whole window for DPI).
Gui_Metrics() {
	return Map("row", 20, "head", 18, "bar", 26, "pad", 8, "key", 18, "colMin", 185, "gap", 4, "glyph", 20)
}

; Segoe Fluent Icons (Windows 11) or Segoe MDL2 Assets (Windows 10); the
; code points below exist in both.
Gui_GlyphFont() {
	static name := ""
	if (name = "")
		name := Gui_FontInstalled("Segoe Fluent Icons") ? "Segoe Fluent Icons" : "Segoe MDL2 Assets"
	return name
}

; True when a font family of this name is installed (EnumFontFamiliesExW).
Gui_FontInstalled(fontName) {
	found := false
	lf := Buffer(92, 0)             ; LOGFONTW
	NumPut("UChar", 1, lf, 23)      ; lfCharSet = DEFAULT_CHARSET
	StrPut(fontName, lf.Ptr + 28, 32, "UTF-16")
	cb := CallbackCreate((lpelfe, lpntme, fontType, lParam) => (found := true, 0), "F", 4)
	hdc := DllCall("GetDC", "Ptr", 0, "Ptr")
	DllCall("EnumFontFamiliesExW", "Ptr", hdc, "Ptr", lf, "Ptr", cb, "Ptr", 0, "UInt", 0)
	DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdc)
	CallbackFree(cb)
	return found
}

; Title bar and footer glyphs by role.
Gui_Glyph(name) {
	static glyphs := Map("pin", 0xE718, "pinned", 0xE840, "help", 0xE897, "close", 0xE8BB, "copy", 0xE8C8, "checkbox", 0xE739, "checked", 0xE73A)
	return Chr(glyphs[name])
}

; The anvil icon: the exe's own icon when compiled, build\TextAnvil.ico otherwise.
Gui_IconSource() {
	return A_IsCompiled ? A_ScriptFullPath : Config_SourceDir() "\build\TextAnvil.ico"
}

; Add a Text control with its own font, restoring the window's default font
; afterward so later controls (and their auto-sizing) use Segoe UI 9.
Gui_Text(g, opts, text, fontOpts := "", fontName := "") {
	if (fontOpts != "" || fontName != "")
		g.SetFont(fontOpts != "" ? fontOpts : "s9", fontName != "" ? fontName : "Segoe UI")
	c := g.AddText(opts, text)
	if (fontOpts != "" || fontName != "")
		g.SetFont("s9 norm", "Segoe UI")
	return c
}

; A filled rectangle (an empty Text control with a background color).
; SS_NOTIFY (0x100) so the title bar's blank parts receive the mouse-down
; that starts a drag instead of passing it to the window.
Gui_Fill(g, x, y, w, h, color) {
	return g.AddText("x" x " y" y " w" w " h" h " +0x100 Background" color)
}

; Build and show the palette for a capture (spec 4.1): title bar with mode
; text, pin, and close; two columns of grouped rows; the protect footer.
Gui_ShowMenu(cap, source) {
	st := Gui_State()
	cfg := st["cfg"]
	th := st["theme"]
	m := Gui_Metrics()
	cols := Gui_Layout(cfg, st["items"])
	; the basic stats are computed before the window exists (spec 4.4); above
	; the cap Stats_Basic takes its one-pass path and the column says so
	stats := Stats_Basic(cap["text"])
	st["stats"] := stats
	g := Gui("+AlwaysOnTop -Caption +ToolWindow +Border +E0x08000000")
	g.MarginX := 0
	g.MarginY := 0
	g.BackColor := th["bg"]
	g.SetFont("s9 norm", "Segoe UI")
	st["rows"] := []
	st["rowByHwnd"] := Map()
	st["colRows"] := []
	st["barHwnds"] := Map()
	st["selected"] := 0
	st["hover"] := 0
	; --- create the body controls first so the labels can be measured ---
	headers := []
	colW := []
	for ci, col in cols {
		width := m["colMin"]
		st["colRows"].Push([])
		for grp in col {
			hdr := Gui_Text(g, "-Wrap +0x200 c" th["head"] " Background" th["bg"], StrUpper(grp["group"]), "s8", "Segoe UI")
			headers.Push(Map("ctrl", hdr, "col", ci, "first", st["rows"].Length + 1))
			for item in grp["items"] {
				key := Gui_Text(g, "-Wrap +0x200 +0x100 c" th["accent"] " Background" th["bg"], item["accel"], "s9", "Consolas")
				lbl := g.AddText("-Wrap +0x200 +0x100 c" th["fg"] " Background" th["bg"], item["label"])
				lbl.GetPos(, , &lw)
				width := Max(width, m["pad"] + m["key"] + lw + m["pad"])
				key.OnEvent("Click", Gui_ItemClick.Bind(item["id"]))
				lbl.OnEvent("Click", Gui_ItemClick.Bind(item["id"]))
				row := Map("id", item["id"], "kind", item["kind"], "accel", item["accel"], "col", ci, "index", st["colRows"][ci].Length + 1, "key", key, "label", lbl)
				st["rows"].Push(row)
				st["colRows"][ci].Push(st["rows"].Length)
				st["rowByHwnd"][key.Hwnd] := st["rows"].Length
				st["rowByHwnd"][lbl.Hwnd] := st["rows"].Length
			}
		}
		colW.Push(width)
	}
	; --- place the body ---
	x := 0
	bodyH := 0
	colX := []
	for ci, col in cols {
		colX.Push(x)
		y := m["bar"] + m["gap"]
		for grp in col {
			for h in headers {
				if (h["col"] = ci && st["rows"][h["first"]]["id"] = grp["items"][1]["id"])
					h["ctrl"].Move(x + m["pad"], y, colW[ci] - 2 * m["pad"], m["head"])
			}
			y += m["head"]
			for item in grp["items"] {
				row := st["rows"][st["rowByHwnd"][Gui_RowHwnd(st, item["id"])]]
				row["key"].Move(x + m["pad"], y, m["key"], m["row"])
				row["label"].Move(x + m["pad"] + m["key"], y, colW[ci] - 2 * m["pad"] - m["key"], m["row"])
				y += m["row"]
			}
			y += m["gap"]
		}
		bodyH := Max(bodyH, y)
		x += colW[ci]
	}
	; --- the Stats column, fixed, after the item columns ---
	colX.Push(x)
	statsH := 0
	x += Gui_StatsColumn(g, x, m["bar"] + m["gap"], st["items"], stats, &statsH)
	bodyH := Max(bodyH, statsH)
	totalW := x
	; column separators
	for ci, cx in colX {
		if (ci > 1)
			Gui_Fill(g, cx, m["bar"], 1, bodyH - m["bar"], th["line"])
	}
	; --- footer: protect toggle ---
	Gui_Fill(g, 0, bodyH, totalW, 1, th["line"])
	fy := bodyH + 1 + 2
	pk := Gui_Text(g, "x" m["pad"] " y" fy " w" m["key"] " h" m["row"] " -Wrap +0x200 +0x100 c" th["accent"] " Background" th["bg"], "p", "s9", "Consolas")
	pg := Gui_Text(g, "x" (m["pad"] + m["key"]) " y" fy " w" m["key"] " h" m["row"] " -Wrap +0x200 +0x100 c" th["dim"] " Background" th["bg"], Gui_ProtectGlyph(), "s9", Gui_GlyphFont())
	pc := g.AddText("x" (m["pad"] + 2 * m["key"]) " y" fy " w" (totalW - 2 * m["pad"] - 2 * m["key"]) " h" m["row"] " -Wrap +0x200 +0x100 c" th["dim"] " Background" th["bg"], Gui_ProtectLabel())
	pk.OnEvent("Click", (*) => Gui_ToggleProtect())
	pg.OnEvent("Click", (*) => Gui_ToggleProtect())
	pc.OnEvent("Click", (*) => Gui_ToggleProtect())
	st["protectCtrl"] := pc
	st["protectGlyph"] := pg
	totalH := fy + m["row"] + 2
	; --- title bar: tiles of the bar color, no overlap. Left to right: the
	; anvil icon, the title, the mode text, a filler, then the pin, help,
	; and close glyphs (Segoe Fluent Icons / MDL2 Assets) ---
	gy := (m["bar"] - m["glyph"]) // 2
	iconW := m["glyph"] + 4
	title := Gui_Text(g, "-Wrap +0x200 +0x100 c" th["fg"] " Background" th["bar"], TA_NAME, "s9 bold", "Segoe UI")
	title.GetPos(, , &tw)
	mode := g.AddText("-Wrap +0x200 +0x100 c" th["dim"] " Background" th["bar"], Gui_ModeText(cap))
	mode.GetPos(, , &mw)
	glyphsX := totalW - 3 * m["glyph"] - 8
	modeX := iconW + tw + 6
	modeW := Max(0, Min(mw + 4, glyphsX - modeX))
	lead := Gui_Fill(g, 0, 0, iconW, m["bar"], th["bar"])
	icon := ""
	try icon := g.AddPicture("x4 y" ((m["bar"] - 16) // 2) " w16 h16 +0x100 Icon1 Background" th["bar"], Gui_IconSource())
	title.Move(iconW, 0, tw + 6, m["bar"])
	mode.Move(modeX, 0, modeW, m["bar"])
	fill := Gui_Fill(g, modeX + modeW, 0, Max(0, glyphsX - modeX - modeW), m["bar"], th["bar"])
	Gui_Fill(g, glyphsX, 0, 3 * m["glyph"] + 8, gy, th["bar"])
	Gui_Fill(g, glyphsX, gy + m["glyph"], 3 * m["glyph"] + 8, m["bar"] - gy - m["glyph"], th["bar"])
	glyphFont := Gui_GlyphFont()
	pin := Gui_Text(g, "x" glyphsX " y" gy " w" m["glyph"] " h" m["glyph"] " Center +0x200 +0x100 c" th["dim"] " Background" th["bar"], Gui_Glyph("pin"), "s10", glyphFont)
	Gui_Fill(g, glyphsX + m["glyph"], gy, 4, m["glyph"], th["bar"])
	help := Gui_Text(g, "x" (glyphsX + m["glyph"] + 4) " y" gy " w" m["glyph"] " h" m["glyph"] " Center +0x200 +0x100 c" th["dim"] " Background" th["bar"], Gui_Glyph("help"), "s10", glyphFont)
	Gui_Fill(g, glyphsX + 2 * m["glyph"] + 4, gy, 4, m["glyph"], th["bar"])
	close := Gui_Text(g, "x" (glyphsX + 2 * m["glyph"] + 8) " y" gy " w" m["glyph"] " h" m["glyph"] " Center +0x200 +0x100 c" th["dim"] " Background" th["bar"], Gui_Glyph("close"), "s10", glyphFont)
	pin.OnEvent("Click", (*) => Gui_TogglePin())
	help.OnEvent("Click", (*) => Settings_Show("help"))
	close.OnEvent("Click", (*) => Gui_Close())
	for c in [lead, title, mode, fill]
		st["barHwnds"][c.Hwnd] := true
	if (IsObject(icon))
		st["barHwnds"][icon.Hwnd] := true
	st["pinCtrl"] := pin
	st["helpCtrl"] := help
	st["closeCtrl"] := close
	st["glyphHwnds"] := Map(pin.Hwnd, "pin", help.Hwnd, "help", close.Hwnd, "close")
	st["modeCtrl"] := mode
	Gui_StylePin()
	; --- place and show ---
	g.Show("Hide w" totalW " h" totalH)
	; WinGetPos: physical pixels, the frame the clamp and Show("x y") use.
	; Gui.GetPos would return logical (DPI-scaled) sizes, too small at 125%.
	WinGetPos(, , &w, &h, g.Hwnd)
	x := 0
	y := 0
	placed := false
	if (source = "hotkey" && Config_Bool(cfg, "Behavior", "MenuAtCaret", true)) {
		if (CaretGetPos(&x, &y)) {
			y += 20
			placed := true
		}
	}
	if (!placed)
		MouseGetPos(&x, &y)
	Gui_ClampToMonitor(&x, &y, w, h)
	g.Show("NoActivate x" x " y" y)
	st["gui"] := g
	st["visible"] := true
	if (cap["terminal"])
		Gui_Tip("Terminal: using the clipboard (copy first)")
	Gui_TempHotkeys(true)
	SetTimer(Gui_Tick, 100)
}

; The key control hwnd of the row with this id (rows are unique by id).
Gui_RowHwnd(st, id) {
	for row in st["rows"] {
		if (row["id"] = id)
			return row["key"].Hwnd
	}
	return 0
}

; Build the Stats column at x (spec 4.1 and 4.2): the STATS header, the
; warning slot (always reserved so the rows never move), nine label/value
; rows, a gap, then the Copy stats and More stats rows registered like
; items in a column of their own so the arrow keys reach them. Returns the
; column width; height receives the y where the column ends.
Gui_StatsColumn(g, x, y0, items, stats, &height) {
	st := Gui_State()
	th := st["theme"]
	m := Gui_Metrics()
	rows := Stats_ColumnRows(stats)
	hdr := Gui_Text(g, "-Wrap +0x200 c" th["head"] " Background" th["bg"], "STATS", "s8", "Segoe UI")
	warn := g.AddText("-Wrap +0x200 c" th["accent"] " Background" th["bg"], "")
	labels := []
	values := []
	labelW := 0
	; the value column is as wide as the widest value now or a seven-digit
	; number, so a pinned update to a bigger selection still fits
	probe := Gui_Text(g, "-Wrap +0x200 Hidden", "9,999,999", "s9", "Consolas")
	probe.GetPos(, , &valueW)
	for row in rows {
		lbl := g.AddText("-Wrap +0x200 c" th["dim"] " Background" th["bg"], row[1])
		lbl.GetPos(, , &lw)
		labelW := Max(labelW, lw)
		val := Gui_Text(g, "-Wrap +0x200 +Right c" th["fg"] " Background" th["bg"], row[2], "s9", "Consolas")
		val.GetPos(, , &vw)
		valueW := Max(valueW, vw)
		labels.Push(lbl)
		values.Push(val)
	}
	width := Max(150, m["pad"] + labelW + 8 + valueW + m["pad"])
	y := y0
	hdr.Move(x + m["pad"], y, width - 2 * m["pad"], m["head"])
	y += m["head"]
	warn.Move(x + m["pad"], y, width - 2 * m["pad"], m["row"])
	y += m["row"]
	for i, lbl in labels {
		lbl.Move(x + m["pad"], y, labelW + 4, m["row"])
		values[i].Move(x + width - m["pad"] - valueW, y, valueW, m["row"])
		y += m["row"]
	}
	y += m["gap"] + m["row"] // 2
	ci := st["colRows"].Length + 1
	st["colRows"].Push([])
	for item in Gui_StatsItems(items) {
		key := Gui_Text(g, "x" (x + m["pad"]) " y" y " w" m["key"] " h" m["row"] " -Wrap +0x200 +0x100 c" th["accent"] " Background" th["bg"], item["accel"], "s9", "Consolas")
		lbl := g.AddText("x" (x + m["pad"] + m["key"]) " y" y " w" (width - 2 * m["pad"] - m["key"]) " h" m["row"] " -Wrap +0x200 +0x100 c" th["fg"] " Background" th["bg"], item["label"])
		key.OnEvent("Click", Gui_ItemClick.Bind(item["id"]))
		lbl.OnEvent("Click", Gui_ItemClick.Bind(item["id"]))
		row := Map("id", item["id"], "kind", item["kind"], "accel", item["accel"], "col", ci, "index", st["colRows"][ci].Length + 1, "key", key, "label", lbl)
		st["rows"].Push(row)
		st["colRows"][ci].Push(st["rows"].Length)
		st["rowByHwnd"][key.Hwnd] := st["rows"].Length
		st["rowByHwnd"][lbl.Hwnd] := st["rows"].Length
		y += m["row"]
	}
	y += m["gap"]
	height := y
	st["statWarn"] := warn
	st["statValues"] := values
	Gui_UpdateStats(stats)
	return width
}

; Rewrite the Stats column in place for a new capture (pinned clicks). The
; warning slot takes the unsafe warning in accent, "large selection" in
; dim, or nothing; the Hidden whitespace value turns accent when not zero.
Gui_UpdateStats(stats) {
	st := Gui_State()
	th := st["theme"]
	st["stats"] := stats
	if (!IsObject(st["statWarn"]) || !st["statValues"].Length)
		return
	for i, row in Stats_ColumnRows(stats) {
		if (i <= st["statValues"].Length)
			st["statValues"][i].Text := row[2]
	}
	warn := Stats_WarningText(stats)
	st["statWarn"].Text := warn
	st["statWarn"].SetFont("s9 c" (SubStr(warn, 1, 1) = "!" ? th["accent"] : th["dim"]), "Segoe UI")
	st["statWarn"].Redraw()
	flagged := stats.Has("hiddenWhitespaceCount") && stats["hiddenWhitespaceCount"] > 0
	hidden := st["statValues"][7]
	hidden.SetFont("s9 c" (flagged ? th["accent"] : th["fg"]), "Consolas")
	hidden.Redraw()
}

; The entry for a menu id: a catalog item or one of the Stats rows.
Gui_EntryFor(id) {
	if (Menu_Has(id))
		return Menu_Get(id)
	for entry in Gui_StatsCatalog() {
		if (entry["id"] = id)
			return entry
	}
	throw Error("Unknown menu item '" id "'")
}

; 100 ms housekeeping while the window is visible: clear the hover highlight
; when the mouse leaves the window; in transient mode, close when focus
; moves to a window that is neither the target nor ours.
Gui_Tick() {
	st := Gui_State()
	if (!st["visible"] || !IsObject(st["gui"]))
		return
	MouseGetPos(, , &win)
	if (win != st["gui"].Hwnd && st["hover"])
		Gui_SetHover(0)
	if (win != st["gui"].Hwnd)
		Gui_SetGlyphHover(0)
	if (st["pinned"] || !IsObject(st["capture"]))
		return
	active := WinExist("A")
	if (!active)
		return
	if (active != st["capture"]["hwnd"] && active != st["gui"].Hwnd)
		Gui_Close()
}

Gui_OnMouseMove(wParam, lParam, msg, hwnd) {
	st := Gui_State()
	if (!st["visible"])
		return
	if (st["rowByHwnd"].Has(hwnd))
		Gui_SetHover(st["rowByHwnd"][hwnd])
	else if (st["hover"])
		Gui_SetHover(0)
	Gui_SetGlyphHover(st["glyphHwnds"].Has(hwnd) ? hwnd : 0)
}

; The title-bar glyph under the mouse takes the fg color; the others fall
; back to dim (the pin to accent while pinned).
Gui_SetGlyphHover(hwnd) {
	st := Gui_State()
	if (st.Has("glyphHover") && st["glyphHover"] = hwnd)
		return
	st["glyphHover"] := hwnd
	th := st["theme"]
	for h, role in st["glyphHwnds"] {
		ctrl := (role = "pin") ? st["pinCtrl"] : (role = "help") ? st["helpCtrl"] : st["closeCtrl"]
		if (!IsObject(ctrl))
			continue
		color := (h = hwnd) ? th["fg"] : ((role = "pin" && st["pinned"]) ? th["accent"] : th["dim"])
		ctrl.SetFont("s10 c" color, Gui_GlyphFont())
		ctrl.Redraw()
	}
}

; A press on the title bar starts a window drag. The window has no caption
; and must never activate, so instead of handing the press to the system's
; caption-drag loop, a timer follows the mouse while the button is held.
Gui_OnLButtonDown(wParam, lParam, msg, hwnd) {
	st := Gui_State()
	if (!st["visible"] || !st["barHwnds"].Has(hwnd))
		return
	MouseGetPos(&mx, &my)
	st["gui"].GetPos(&wx, &wy)
	st["drag"] := [mx, my, wx, wy]
	SetTimer(Gui_DragTick, 15)
	return 0
}

Gui_DragTick() {
	st := Gui_State()
	if (!st["visible"] || !st.Has("drag") || !IsObject(st["drag"]) || !GetKeyState("LButton")) {
		SetTimer(Gui_DragTick, 0)
		st["drag"] := ""
		return
	}
	d := st["drag"]
	MouseGetPos(&mx, &my)
	try st["gui"].Move(d[3] + (mx - d[1]), d[4] + (my - d[2]))
}

; Keep a w x h window (physical pixels, from WinGetPos) inside the work area
; of the monitor that holds the point x,y. The monitor is found by its full
; bounds, so a mouse over the taskbar still counts; a point on no monitor
; (a stale caret position) falls back to the primary monitor.
Gui_ClampToMonitor(&x, &y, w, h) {
	Gui_MonitorWorkAreaFor(x, y, &mLeft, &mTop, &mRight, &mBottom)
	Gui_ClampToRect(&x, &y, w, h, mLeft, mTop, mRight, mBottom)
}

Gui_MonitorWorkAreaFor(x, y, &mLeft, &mTop, &mRight, &mBottom) {
	loop MonitorGetCount() {
		MonitorGet(A_Index, &fullLeft, &fullTop, &fullRight, &fullBottom)
		if (x >= fullLeft && x < fullRight && y >= fullTop && y < fullBottom) {
			MonitorGetWorkArea(A_Index, &mLeft, &mTop, &mRight, &mBottom)
			return
		}
	}
	MonitorGetWorkArea(MonitorGetPrimary(), &mLeft, &mTop, &mRight, &mBottom)
}

; --------------------------------------------------------------- highlights

; Recolor one row for its state: keyboard selection wins over hover.
Gui_StyleRow(i) {
	st := Gui_State()
	th := st["theme"]
	if (i < 1 || i > st["rows"].Length)
		return
	row := st["rows"][i]
	if (i = st["selected"]) {
		bg := th["sel"]
		fg := th["selfg"]
		kfg := th["selfg"]
	} else if (i = st["hover"]) {
		bg := th["hover"]
		fg := th["fg"]
		kfg := th["accent"]
	} else {
		bg := th["bg"]
		fg := th["fg"]
		kfg := th["accent"]
	}
	row["key"].Opt("Background" bg)
	row["key"].SetFont("s9 c" kfg, "Consolas")
	row["key"].Redraw()
	row["label"].Opt("Background" bg)
	row["label"].SetFont("s9 c" fg, "Segoe UI")
	row["label"].Redraw()
}

Gui_SetHover(i) {
	st := Gui_State()
	if (i = st["hover"])
		return
	old := st["hover"]
	st["hover"] := i
	Gui_StyleRow(old)
	Gui_StyleRow(i)
}

Gui_Select(i) {
	st := Gui_State()
	old := st["selected"]
	st["selected"] := i
	Gui_StyleRow(old)
	Gui_StyleRow(i)
}

Gui_StylePin() {
	st := Gui_State()
	th := st["theme"]
	if (!IsObject(st["pinCtrl"]))
		return
	st["pinCtrl"].Opt("Background" (st["pinned"] ? th["pinbg"] : th["bar"]))
	st["pinCtrl"].SetFont("s10 c" (st["pinned"] ? th["accent"] : th["dim"]), Gui_GlyphFont())
	st["pinCtrl"].Text := Gui_Glyph(st["pinned"] ? "pinned" : "pin")
	st["pinCtrl"].Redraw()
}

Gui_ProtectLabel() {
	return "Protect URLs and emails"
}

; The checkbox glyph for the protect row.
Gui_ProtectGlyph() {
	return Gui_Glyph(Gui_State()["protect"] ? "checked" : "checkbox")
}

Gui_ToggleProtect() {
	st := Gui_State()
	st["protect"] := !st["protect"]
	if (IsObject(st["protectGlyph"]))
		st["protectGlyph"].Text := Gui_ProtectGlyph()
}

; ----------------------------------------------------------------- keyboard

; Accelerators, arrows, Enter, Escape, Ctrl+P, and click-outside while the
; transient menu is visible.
Gui_TempHotkeys(on) {
	st := Gui_State()
	if (on) {
		st["tempKeys"] := []
		for key, action in Gui_TempKeyMap(st["items"]) {
			if (action = "close")
				fn := (*) => Gui_Close()
			else if (action = "protect")
				fn := (*) => Gui_ToggleProtect()
			else if (action = "activate")
				fn := (*) => Gui_ActivateSelected()
			else if (action = "move-up")
				fn := (*) => Gui_Move(-1)
			else if (action = "move-down")
				fn := (*) => Gui_Move(1)
			else if (action = "move-left")
				fn := (*) => Gui_MoveColumn(-1)
			else if (action = "move-right")
				fn := (*) => Gui_MoveColumn(1)
			else if (action = "pin")
				fn := (*) => Gui_TogglePin()
			else if (action = "activate-type")
				fn := (*) => Gui_ActivateSelected("type")
			else if (InStr(action, "type:") = 1)
				fn := Gui_AccelHandler.Bind(SubStr(action, 6), "type")
			else
				fn := Gui_AccelHandler.Bind(action, "paste")
			if (Gui_RegisterHotkey(key, fn))
				st["tempKeys"].Push(key)
		}
		if (Gui_RegisterHotkey("~LButton", (*) => Gui_ClickOutside()))
			st["tempKeys"].Push("~LButton")
	} else {
		for key in st["tempKeys"] {
			try Hotkey(key, "Off")
		}
		st["tempKeys"] := []
	}
}

Gui_AccelHandler(id, method, *) {
	Gui_Activate(id, method)
}

; A click with Shift held types the result instead of pasting it.
Gui_ItemClick(id, ctrl, info) {
	Gui_Activate(id, GetKeyState("Shift", "P") ? "type" : "paste")
}

; An item was picked by key or click: transient mode applies the capture
; taken when the menu opened and closes; pinned mode captures afresh.
; method is "paste" or "type".
Gui_Activate(id, method := "paste") {
	st := Gui_State()
	if (Gui_Busy())
		return
	if (st["pinned"])
		Gui_PinnedActivate(id, method)
	else
		Gui_Apply(st["capture"], id, method)
}

Gui_ClickOutside() {
	st := Gui_State()
	if (!st["visible"] || !IsObject(st["gui"]))
		return
	MouseGetPos(, , &win)
	if (win != st["gui"].Hwnd)
		Gui_Close()
}

; Up and Down move within the current column and wrap; with nothing
; selected they start at the top (or bottom) of the first column.
Gui_Move(delta) {
	st := Gui_State()
	if (!st["rows"].Length)
		return
	if (!st["selected"]) {
		col := st["colRows"][1]
		Gui_Select(delta > 0 ? col[1] : col[col.Length])
		return
	}
	row := st["rows"][st["selected"]]
	col := st["colRows"][row["col"]]
	i := row["index"] + delta
	if (i < 1)
		i := col.Length
	if (i > col.Length)
		i := 1
	Gui_Select(col[i])
}

; Left and Right jump to the same row index in the neighboring column,
; clamped to that column's length; with nothing selected they start at the
; top of the first (Left) or second (Right) column.
Gui_MoveColumn(delta) {
	st := Gui_State()
	n := st["colRows"].Length
	if (!n)
		return
	if (!st["selected"]) {
		target := delta > 0 ? Min(2, n) : 1
		if (st["colRows"][target].Length)
			Gui_Select(st["colRows"][target][1])
		return
	}
	row := st["rows"][st["selected"]]
	target := row["col"] + delta
	if (target < 1 || target > n || !st["colRows"][target].Length)
		return
	col := st["colRows"][target]
	Gui_Select(col[Min(row["index"], col.Length)])
}

Gui_ActivateSelected(method := "paste") {
	st := Gui_State()
	if (st["selected"] >= 1 && st["selected"] <= st["rows"].Length)
		Gui_Activate(st["rows"][st["selected"]]["id"], method)
}

; ------------------------------------------------------------------- pinned

; Pin (menu v2 spec 4.2): the palette stays open and on top, grabs no keys,
; ignores focus changes, and acts on the selection current at each click.
; Unpinning closes the window; there is no captured text left to act on.
Gui_TogglePin() {
	st := Gui_State()
	if (!st["visible"])
		return
	if (st["pinned"]) {
		Gui_Close()
		return
	}
	st["pinned"] := true
	Gui_TempHotkeys(false)
	Gui_Select(0)
	Gui_StylePin()
}

; A pinned click: capture from the window that is active right now (ours
; never activates) and apply without closing. Nothing selected means nothing
; happens; the clipboard fallback is off while pinned (except in terminals).
Gui_PinnedActivate(id, method := "paste") {
	st := Gui_State()
	Gui_WaitModifiers()
	cap := Gui_Capture(true)
	if (cap["mode"] = "none" && id != "typeout") {
		; Type it out needs no selection: it types the clipboard at the caret
		Gui_Tip("Nothing selected")
		return
	}
	st["capture"] := cap
	if (IsObject(st["modeCtrl"]))
		st["modeCtrl"].Text := Gui_ModeText(cap)
	if (cap["mode"] != "none")
		Gui_UpdateStats(Stats_Basic(cap["text"]))
	Gui_ApplyKeep(cap, id, method)
}

Gui_Close() {
	st := Gui_State()
	SetTimer(Gui_Tick, 0)
	SetTimer(Gui_DragTick, 0)
	st["drag"] := ""
	Gui_TempHotkeys(false)
	if (IsObject(st["gui"])) {
		try st["gui"].Destroy()
	}
	st["gui"] := ""
	st["rows"] := []
	st["rowByHwnd"] := Map()
	st["colRows"] := []
	st["barHwnds"] := Map()
	st["protectCtrl"] := ""
	st["protectGlyph"] := ""
	st["statWarn"] := ""
	st["statValues"] := []
	st["pinCtrl"] := ""
	st["helpCtrl"] := ""
	st["closeCtrl"] := ""
	st["glyphHwnds"] := Map()
	st["glyphHover"] := 0
	st["modeCtrl"] := ""
	st["selected"] := 0
	st["hover"] := 0
	st["pinned"] := false
	st["visible"] := false
}

; ------------------------------------------------------------------- apply

; Close the menu, then apply (transient mode).
Gui_Apply(cap, id, method := "paste") {
	Gui_Close()
	Gui_ApplyKeep(cap, id, method)
}

; Apply an item to a capture, leaving the window as it is. method "paste"
; replaces the selection (or transforms the clipboard); "type" types the
; result into the target instead and never touches the clipboard. The
; action "typeout" types the clipboard text as-is (copy first, then type it
; where Ctrl+V is refused). The Stats rows: "copystats" puts the column on
; the clipboard, "morestats" opens the More stats window.
Gui_ApplyKeep(cap, id, method := "paste") {
	st := Gui_State()
	if (!IsObject(cap))
		return
	cfg := st["cfg"]
	entry := Gui_EntryFor(id)
	label := entry["label"]
	if (entry["kind"] = "stats") {
		stats := IsObject(st["stats"]) ? st["stats"] : Stats_Basic(cap["text"])
		if (id = "copystats") {
			A_Clipboard := Stats_CopyText(stats)
			Gui_Tip("Stats copied")
		} else {
			StatsWin_Show(cap, stats)
		}
		return
	}
	if (entry["kind"] = "action") {
		result := cap["clipText"]
		if (result = "") {
			Gui_Tip("Clipboard has no text to type")
			return
		}
		method := "type"
	} else {
		ctx := Ctx_New(cfg, st["protect"])
		try {
			result := Transform_Run(id, cap["text"], ctx)
		} catch Error as e {
			Gui_Tip("Transform failed: " e.Message)
			return
		}
	}
	if (method = "type") {
		if (cap["hwnd"]) {
			try WinActivate(cap["hwnd"])
		}
		Gui_WaitModifiers()
		prepared := TypeOut_Prepare(result, Config_Get(cfg, "TypeOut", "LineBreaks", "space"))
		st["busy"] := true
		try {
			n := TypeOut_Send(prepared, cfg)
		} finally {
			st["busy"] := false
		}
		Gui_Tip(TypeOut_Abort() ? "Typing stopped after " n " characters" : "Typed " n " characters")
		return
	}
	if (cap["mode"] = "selection") {
		if (cap["hwnd"]) {
			try WinActivate(cap["hwnd"])
		}
		st["busy"] := true
		try {
			A_Clipboard := result
			Send("^v")
			delay := Config_Get(cfg, "Behavior", "PasteDelayMs", "100")
			Sleep(IsInteger(delay) ? Integer(delay) : 100)
			A_Clipboard := cap["saved"]
		} finally {
			st["busy"] := false
		}
		Gui_Tip(label " applied")
	} else {
		; clipboard mode, including every terminal capture: the result stays
		; on the clipboard for the user to paste where they want it
		A_Clipboard := result
		Gui_Tip("Clipboard transformed: " label)
	}
}

Gui_Tip(message) {
	st := Gui_State()
	if (IsObject(st["cfg"]) && !Config_Bool(st["cfg"], "Behavior", "ShowTooltips", true))
		return
	ToolTip(message)
	SetTimer(() => ToolTip(), -1200)
}
