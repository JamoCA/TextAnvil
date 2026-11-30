; More stats window (spec 2026-10-26 section 6): a separate, caption-less,
; non-activating window in the current theme with the full stats set, the
; hidden whitespace offenders, and Copy as text / Copy as table / Fix hidden
; whitespace / Close buttons. The numbers are those of the capture the window
; opened with. Fix re-captures the current selection at click time, like a
; pinned palette click. Escape closes it through a temporary hotkey; there is
; no Ctrl+C shortcut because a global one would hijack copy everywhere.

StatsWin_State() {
	static ws := ""
	if (!IsObject(ws)) {
		ws := Map()
		ws["gui"] := ""
		ws["visible"] := false
		ws["escOn"] := false
		ws["cap"] := ""
		ws["full"] := ""
	}
	return ws
}

StatsWin_Visible() {
	return StatsWin_State()["visible"]
}

; Open (or replace) the window for a capture. Above the cap the window first
; shows a notice and computes the full set on a timer so it paints at once.
StatsWin_Show(cap, basic) {
	StatsWin_Close()
	ws := StatsWin_State()
	ws["cap"] := cap
	if (StrLen(cap["text"]) > Stats_LargeCap()) {
		StatsWin_Render(cap, "")
		SetTimer(StatsWin_ComputeLarge, -50)
		return
	}
	StatsWin_Render(cap, Stats_Full(cap["text"]))
}

StatsWin_ComputeLarge() {
	ws := StatsWin_State()
	if (!ws["visible"] || !IsObject(ws["cap"]))
		return
	x := ""
	y := ""
	try WinGetPos(&x, &y, , , ws["gui"].Hwnd)
	full := Stats_Full(ws["cap"]["text"])
	if (!ws["visible"])
		return
	StatsWin_Render(ws["cap"], full, x, y)
}

; Build the window. full is the Stats_Full Map, or "" for the notice while a
; large selection is being computed. x and y (physical) reuse a position.
StatsWin_Render(cap, full, x := "", y := "") {
	ws := StatsWin_State()
	st := Gui_State()
	th := st["theme"]
	m := Gui_Metrics()
	if (IsObject(ws["gui"])) {
		try ws["gui"].Destroy()
	}
	ws["full"] := full
	width := 420
	g := Gui("+AlwaysOnTop -Caption +ToolWindow +Border +E0x08000000", "TextAnvil stats")
	g.MarginX := 0
	g.MarginY := 0
	g.BackColor := th["bg"]
	g.SetFont("s9 norm", "Segoe UI")
	; --- title bar ---
	title := Gui_Text(g, "x" m["pad"] " y0 w60 h" m["bar"] " -Wrap +0x200 c" th["fg"] " Background" th["bar"], "Stats", "s9 bold", "Segoe UI")
	Gui_Fill(g, 0, 0, m["pad"], m["bar"], th["bar"])
	gy := (m["bar"] - m["glyph"]) // 2
	closeX := width - m["glyph"] - 4
	mode := g.AddText("x" (m["pad"] + 60) " y0 w" (closeX - m["pad"] - 60) " h" m["bar"] " -Wrap +0x200 c" th["dim"] " Background" th["bar"], Gui_ModeText(cap))
	Gui_Fill(g, closeX, 0, m["glyph"] + 4, gy, th["bar"])
	Gui_Fill(g, closeX, gy + m["glyph"], m["glyph"] + 4, m["bar"] - gy - m["glyph"], th["bar"])
	Gui_Fill(g, closeX + m["glyph"], gy, 4, m["glyph"], th["bar"])
	close := Gui_Text(g, "x" closeX " y" gy " w" m["glyph"] " h" m["glyph"] " Center +0x200 +0x100 c" th["dim"] " Background" th["bar"], Gui_Glyph("close"), "s10", Gui_GlyphFont())
	close.OnEvent("Click", (*) => StatsWin_Close())
	y0 := m["bar"] + m["gap"]
	if (!IsObject(full)) {
		g.AddText("x" m["pad"] " y" y0 " w" (width - 2 * m["pad"]) " h" m["row"] " -Wrap +0x200 c" th["dim"] " Background" th["bg"], "large selection, this may take a moment")
		totalH := y0 + m["row"] + m["gap"]
	} else {
		totalH := StatsWin_Body(g, full, y0, width)
	}
	g.Show("Hide w" width " h" totalH)
	WinGetPos(, , &w, &h, g.Hwnd)
	if (x = "" || y = "") {
		if (st["visible"] && IsObject(st["gui"])) {
			WinGetPos(&px, &py, &pw, , st["gui"].Hwnd)
			x := px + pw + 4
			y := py
		} else {
			MouseGetPos(&x, &y)
		}
	}
	Gui_ClampToMonitor(&x, &y, w, h)
	g.Show("NoActivate x" x " y" y)
	ws["gui"] := g
	ws["visible"] := true
	if (!ws["escOn"])
		ws["escOn"] := Gui_RegisterHotkey("Escape", (*) => StatsWin_Close())
}

; The four sections, the hidden whitespace list, and the button row.
; Returns the window height.
StatsWin_Body(g, full, y, width) {
	st := Gui_State()
	th := st["theme"]
	m := Gui_Metrics()
	rows := Stats_Report(full)
	hidden := full["hiddenWhitespaceCount"] > 0
	sections := [["Counts", 1, 8], ["Reading", 9, 13], ["Content", 14, 18]]
	for sec in sections {
		y := StatsWin_Header(g, sec[1], y, width)
		loop (sec[3] - sec[2] + 1) {
			row := rows[sec[2] + A_Index - 1]
			y := StatsWin_Row(g, row[1], row[2], y, width, th["fg"])
		}
		y += m["gap"]
	}
	y := StatsWin_Header(g, "Hidden whitespace", y, width)
	if (hidden)
		y := StatsWin_Row(g, "! " Stats_Num(full["hiddenWhitespaceCount"]) " unsafe whitespace", "", y, width, th["accent"], th["accent"])
	else
		y := StatsWin_Row(g, "none", "", y, width, th["dim"], th["dim"])
	shown := 0
	for h in full["hiddenWhitespace"] {
		if (shown >= 8) {
			more := full["hiddenWhitespace"].Length - shown
			y := StatsWin_Row(g, "and " more " more (Copy as text has them all)", "", y, width, th["dim"], th["dim"])
			break
		}
		y := StatsWin_Row(g, h["codePoint"] " " h["name"] " (" h["code"] ")", Stats_Num(h["count"]) (h["tier"] = 2 ? " (trimmed nowhere)" : " (trimmed by some)"), y, width, th["accent"])
		if (shown = 0) {
			ctx := g.AddText("x" (m["pad"] + m["key"]) " y" y " w" (width - 2 * m["pad"] - m["key"]) " h" m["row"] " -Wrap +0x200 c" th["dim"] " Background" th["bg"], "first at character " h["firstPos"] ": " Chr(34) h["context"] Chr(34))
			ctx.SetFont("s8", "Segoe UI")
			y += m["row"]
		}
		shown += 1
	}
	y += m["gap"]
	; --- buttons ---
	Gui_Fill(g, 0, y, width, 1, th["line"])
	y += 1 + 2
	bx := m["pad"]
	bx := StatsWin_Button(g, bx, y, Gui_Glyph("copy"), "Copy as text", (*) => StatsWin_Copy("text"))
	bx := StatsWin_Button(g, bx, y, Gui_Glyph("copy"), "Copy as table", (*) => StatsWin_Copy("table"))
	if (hidden)
		bx := StatsWin_Button(g, bx, y, Gui_Glyph("checked"), "Fix hidden whitespace", (*) => StatsWin_Fix())
	StatsWin_Button(g, bx, y, Gui_Glyph("close"), "Close", (*) => StatsWin_Close())
	return y + m["row"] + 2
}

StatsWin_Header(g, text, y, width) {
	st := Gui_State()
	th := st["theme"]
	m := Gui_Metrics()
	Gui_Text(g, "x" m["pad"] " y" y " w" (width - 2 * m["pad"]) " h" m["head"] " -Wrap +0x200 c" th["head"] " Background" th["bg"], StrUpper(text), "s8", "Segoe UI")
	return y + m["head"]
}

; A label on the left in dim (or the given color) and a right-aligned value
; in Consolas; an empty value makes the label span the row.
StatsWin_Row(g, label, value, y, width, valueColor, labelColor := "") {
	st := Gui_State()
	th := st["theme"]
	m := Gui_Metrics()
	lc := labelColor != "" ? labelColor : th["dim"]
	if (value = "") {
		g.AddText("x" m["pad"] " y" y " w" (width - 2 * m["pad"]) " h" m["row"] " -Wrap +0x200 c" lc " Background" th["bg"], label)
		return y + m["row"]
	}
	valW := 150
	g.AddText("x" m["pad"] " y" y " w" (width - 2 * m["pad"] - valW - 4) " h" m["row"] " -Wrap +0x200 c" lc " Background" th["bg"], label)
	Gui_Text(g, "x" (width - m["pad"] - valW) " y" y " w" valW " h" m["row"] " -Wrap +0x200 +Right c" valueColor " Background" th["bg"], value, "s9", "Consolas")
	return y + m["row"]
}

; A glyph-and-label button; returns the x where the next one starts.
StatsWin_Button(g, x, y, glyph, label, fn) {
	st := Gui_State()
	th := st["theme"]
	m := Gui_Metrics()
	gl := Gui_Text(g, "x" x " y" y " w" m["key"] " h" m["row"] " -Wrap +0x200 +0x100 c" th["accent"] " Background" th["bg"], glyph, "s9", Gui_GlyphFont())
	lb := g.AddText("x" (x + m["key"]) " y" y " h" m["row"] " -Wrap +0x200 +0x100 c" th["fg"] " Background" th["bg"], label)
	lb.GetPos(, , &lw)
	gl.OnEvent("Click", fn)
	lb.OnEvent("Click", fn)
	return x + m["key"] + lw + 14
}

StatsWin_Copy(kind) {
	ws := StatsWin_State()
	if (!IsObject(ws["full"]))
		return
	A_Clipboard := (kind = "table") ? Stats_ReportTable(ws["full"]) : Stats_ReportText(ws["full"])
	Gui_Tip("Stats copied")
}

; Fix hidden whitespace in the selection current at click time, by the
; paste path, then close. Nothing selected leaves the window open.
StatsWin_Fix() {
	if (Gui_Busy())
		return
	Gui_WaitModifiers()
	cap := Gui_Capture(true)
	if (cap["mode"] = "none") {
		Gui_Tip("Nothing selected")
		return
	}
	Gui_ApplyKeep(cap, "fixspaces", "paste")
	StatsWin_Close()
}

StatsWin_Close() {
	ws := StatsWin_State()
	SetTimer(StatsWin_ComputeLarge, 0)
	if (ws["escOn"]) {
		try Hotkey("Escape", "Off")
		ws["escOn"] := false
	}
	if (IsObject(ws["gui"])) {
		try ws["gui"].Destroy()
	}
	ws["gui"] := ""
	ws["visible"] := false
	ws["full"] := ""
}
