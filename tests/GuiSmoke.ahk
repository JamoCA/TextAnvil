; Desktop smoke test for the GUI face. Needs an interactive session. It starts
; TextAnvil.ahk, opens its OWN window with an edit box (never another app's),
; types a title, presses the menu hotkey, picks Title Case, and checks the
; pasted result, the clipboard restore, and clipboard mode.
; Not part of tests\Run.ahk. Run with:
;   "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" tests\GuiSmoke.ahk
; Writes tests\gui-smoke.txt and exits with the number of failed checks.
#Requires AutoHotkey v2.0
#SingleInstance Off
#Warn All, StdOut
SetTitleMatchMode(2)
; Hook hotkeys ignore artificial input sent at level 0; level 1 reaches them
; the way a real key press does.
SendLevel(1)
; WinGetPos reports screen coordinates; the mouse must use the same frame
; or a drag aimed at the menu lands on whatever is behind it.
CoordMode("Mouse", "Screen")

root := RegExReplace(A_LineFile, "\\tests\\[^\\]+$", "")
lines := []
fails := 0
anvilPid := 0
host := ""
replacedExe := ""
testIni := ""

Check(name, cond, detail := "") {
	global lines, fails
	if (cond) {
		lines.Push("PASS " name)
	} else {
		fails += 1
		lines.Push("FAIL " name (detail != "" ? ": " detail : ""))
	}
}

; The TextAnvil window with this exact title (the palette and the smoke
; host have other titles).
FindTitled(title, pid) {
	for hwnd in WinGetList("ahk_class AutoHotkeyGUI ahk_pid " pid) {
		try if (WinGetTitle(hwnd) == title)
			return hwnd
	}
	return 0
}

; Every keystroke this test sends is meant for its own edit box. Activate
; the host window first and stop the run if it does not take focus, so a
; stray Send can never land in whatever the person has in front.
FocusBox() {
	global host, box
	WinActivate(host.Hwnd)
	if (!WinWaitActive(host.Hwnd, , 2))
		throw Error("The smoke host window could not take focus (is someone using the machine?); stopping before any keystroke goes astray")
	box.Focus()
	Sleep(50)
}

; Starting TextAnvil replaces any running instance (single instance rule), so
; remember a running TextAnvil.exe and relaunch it at the end.
; Found by process name, not by window: a copy that Build.ps1 started a moment
; ago has not renamed its window to "TextAnvil GUI" yet. Wait for that rename so
; the test instance's single-instance check sees it, or the two fight over the
; hotkey and the first check fails.
try {
	DetectHiddenWindows(true)
	if (runningPid := ProcessExist("TextAnvil.exe")) {
		try replacedExe := ProcessGetPath(runningPid)
		WinWait("TextAnvil GUI ahk_class AutoHotkey ahk_pid " runningPid, , 5)
	} else if (running := WinExist("TextAnvil GUI ahk_class AutoHotkey")) {
		try replacedExe := ProcessGetPath(WinGetPID(running))
	}
	if (InStr(replacedExe, "AutoHotkey"))
		replacedExe := ""    ; the uncompiled script; its launcher is not ours to reproduce
	DetectHiddenWindows(false)
}

; Settings for the run: the shipped defaults with type-out delays of 1 ms and
; the Ember theme, passed with /ini so the user's own TextAnvil.ini is untouched.
testIni := A_Temp "\textanvil-smoke.ini"
iniText := FileRead(root "\TextAnvil.default.ini", "UTF-8")
iniText := RegExReplace(iniText, "m)^(MinMs|MaxMs|SlowMinMs|SlowMaxMs)=.*$", "$1=1")
iniText := RegExReplace(iniText, "m)^SlowEvery=.*$", "SlowEvery=0")
iniText := RegExReplace(iniText, "m)^Theme=.*$", "Theme=ember")
; every case but the quick-start one runs without the quick start page
iniText := RegExReplace(iniText, "m)^ShowQuickStart=.*$", "ShowQuickStart=0")
FileOpen(testIni, "w", "UTF-8-RAW").Write(iniText)

; Optional first argument: path to a compiled TextAnvil.exe to test instead of
; the script under the interpreter.
try {
	if (A_Args.Length && FileExist(A_Args[1]))
		Run('"' A_Args[1] '" /ini "' testIni '"', , , &anvilPid)
	else
		Run('"' A_AhkPath '" "' root '\TextAnvil.ahk" /ini "' testIni '"', , , &anvilPid)
	DetectHiddenWindows(true)
	Check("TextAnvil started", WinWait("TextAnvil GUI ahk_class AutoHotkey", , 5) != 0)
	DetectHiddenWindows(false)

	; A running screensaver (this machine blanks after three idle minutes)
	; switches input to its own desktop, so no window here could take focus
	; and injected input never reaches it. Ending the screensaver process by
	; PID is what real input would do; the test's own sends keep it away.
	ssRunning := false
	DllCall("SystemParametersInfo", "UInt", 0x72, "UInt", 0, "Int*", &ssRunning, "UInt", 0)
	if (ssRunning) {
		if (ssPid := ProcessExist("scrnsave.scr"))
			ProcessClose(ssPid)
		loop 30 {
			Sleep(100)
			DllCall("SystemParametersInfo", "UInt", 0x72, "UInt", 0, "Int*", &ssRunning, "UInt", 0)
			if (!ssRunning)
				break
		}
		Sleep(500)
		lines.Push("INFO dismissed the screensaver (still running: " ssRunning ")")
	}
	host := Gui("+AlwaysOnTop", "TextAnvil smoke host")
	box := host.AddEdit("w420 h120 vText")
	host.Show("x200 y200")
	FocusBox()
	Sleep(300)

	A_Clipboard := "CLIPBOARD MARKER"
	Sleep(100)
	box.Value := "the best of me (live)"
	Send("^a")
	Sleep(200)
	Send("^+e")
	menuShown := WinWait("ahk_class AutoHotkeyGUI ahk_pid " anvilPid, , 5)
	Check("floating menu appeared", menuShown != 0)
	Sleep(300)
	Send("t")
	Sleep(1000)
	Check("floating menu closed", !WinExist("ahk_class AutoHotkeyGUI ahk_pid " anvilPid))
	Check("clipboard restored", A_Clipboard == "CLIPBOARD MARKER", "clipboard is [" A_Clipboard "]")
	Check("title case pasted back", box.Value == "The Best of Me (Live)", "edit holds [" box.Value "]")

	; two columns: Down selects the first row of the left column, Right jumps
	; to the first row of the right column (ascii), Enter applies it
	box.Value := "caf" Chr(0xE9) " (live)"
	FocusBox()
	Send("^a")
	Sleep(150)
	Send("^+e")
	menuShown := WinWait("ahk_class AutoHotkeyGUI ahk_pid " anvilPid, , 5)
	Check("menu for column test appeared", menuShown != 0)
	Sleep(300)
	WinGetPos(, , &mw, &mh, menuShown)
	lw := Round(mw * 96 / A_ScreenDPI)
	lh := Round(mh * 96 / A_ScreenDPI)
	lines.Push("INFO menu size " mw "x" mh " at dpi " A_ScreenDPI " (" lw "x" lh " logical)")
	Check("menu size fits three columns", lw >= 540 && lw <= 760 && lh >= 380 && lh <= 520, lw "x" lh " logical")
	titleOk := false
	for h in WinGetControlsHwnd(menuShown) {
		try if (InStr(ControlGetText(h), "TextAnvil") = 1)
			titleOk := true
	}
	Check("title bar names TextAnvil", titleOk)
	helpCtrl := 0
	closeCtrl := 0
	for h in WinGetControlsHwnd(menuShown) {
		try {
			txt := ControlGetText(h)
			if (txt == Chr(0xE897))
				helpCtrl := h
			if (txt == Chr(0xE8BB))
				closeCtrl := h
		}
	}
	Check("title bar has the help and close glyphs", helpCtrl && closeCtrl)
	protectGlyph := 0
	for h in WinGetControlsHwnd(menuShown) {
		try if (ControlGetText(h) == Chr(0xE73A))
			protectGlyph := h
	}
	Check("protect row shows the checked glyph", protectGlyph != 0)
	Send("{Down}")
	Sleep(120)
	Send("{Right}")
	Sleep(120)
	Send("{Enter}")
	Sleep(1000)
	Check("column navigation closed the menu", !WinExist("ahk_class AutoHotkeyGUI ahk_pid " anvilPid))
	Check("right column first row (ascii) applied", box.Value == "cafe (live)", "edit holds [" box.Value "]")

	; clipboard mode: nothing selected, clipboard holds text
	box.Value := ""
	FocusBox()
	A_Clipboard := "hello"
	Sleep(150)
	Send("^+e")
	menuShown := WinWait("ahk_class AutoHotkeyGUI ahk_pid " anvilPid, , 5)
	Check("clipboard-mode menu appeared", menuShown != 0)
	Sleep(300)
	Check("capture typed nothing into the box", box.Value == "", "edit holds [" box.Value "] before choosing")
	Send("u")
	Sleep(800)
	Check("clipboard transformed in place", A_Clipboard == "HELLO", "clipboard is [" A_Clipboard "]")
	Check("nothing pasted in clipboard mode", box.Value == "", "edit holds [" box.Value "]")

	; the Stats column shows the counts of the selection as the menu opens
	box.Value := "one two three. Four five"
	FocusBox()
	Send("^a")
	Sleep(150)
	Send("^+e")
	menuShown := WinWait("ahk_class AutoHotkeyGUI ahk_pid " anvilPid, , 5)
	Check("menu for stats column appeared", menuShown != 0)
	Sleep(300)
	texts := Map()
	for h in WinGetControlsHwnd(menuShown) {
		try texts[ControlGetText(h)] := h
	}
	Check("stats column header present", texts.Has("STATS"))
	Check("stats column shows five words", texts.Has("Words") && texts.Has("5"))
	Check("stats column shows two sentences", texts.Has("Sentences") && texts.Has("2"))
	Check("copy stats and more stats rows present", texts.Has("Copy stats") && texts.Has("More stats..."))
	Check("no warning for clean text", !texts.Has("! 1 unsafe whitespace"))
	Send("{Escape}")
	Sleep(300)

	; a selection with an NBSP shows the warning line in the Stats column
	box.Value := "CA" Chr(0xA0) "TX"
	FocusBox()
	Send("^a")
	Sleep(150)
	Send("^+e")
	menuShown := WinWait("ahk_class AutoHotkeyGUI ahk_pid " anvilPid, , 5)
	Check("menu for warning test appeared", menuShown != 0)
	Sleep(300)
	warnOk := false
	for h in WinGetControlsHwnd(menuShown) {
		try if (ControlGetText(h) == "! 1 unsafe whitespace")
			warnOk := true
	}
	Check("unsafe whitespace warning shown", warnOk)
	; More stats opens its own non-activating window, lists the offender, and
	; closes on Escape without touching the text
	moreCtrl := 0
	for h in WinGetControlsHwnd(menuShown) {
		try if (ControlGetText(h) == "More stats...")
			moreCtrl := h
	}
	; the click closes the transient menu from inside its handler, so
	; ControlClick may complain afterward that the window is gone
	try ControlClick(moreCtrl, menuShown, , , , "NA")
	statsWin := 0
	loop 20 {
		Sleep(100)
		for w in WinGetList("ahk_class AutoHotkeyGUI ahk_pid " anvilPid) {
			try if (WinGetTitle(w) == "TextAnvil stats")
				statsWin := w
		}
		if (statsWin)
			break
	}
	Check("more stats window opened", statsWin != 0)
	Check("more stats did not take focus", WinExist("A") = host.Hwnd)
	moreTexts := Map()
	if (statsWin) {
		for h in WinGetControlsHwnd(statsWin) {
			try moreTexts[ControlGetText(h)] := h
		}
	}
	Check("more stats lists the NBSP offender", moreTexts.Has("U+00A0 no-break space (NBSP)") && moreTexts.Has("Fix hidden whitespace") && moreTexts.Has("Copy as table"))
	Send("{Escape}")
	Sleep(400)
	Check("escape closes more stats", !WinExist("ahk_hwnd " statsWin))
	Check("escape left the text alone", box.Value == "CA" Chr(0xA0) "TX")
	; reopen the menu for the fix check that follows
	FocusBox()
	Send("^a")
	Sleep(150)
	Send("^+e")
	menuShown := WinWait("ahk_class AutoHotkeyGUI ahk_pid " anvilPid, , 5)
	Sleep(300)
	Send("f")
	Sleep(800)
	Check("fix hidden whitespace replaced the NBSP", box.Value == "CA TX", "edit holds [" box.Value "]")

	; a stray key closes the menu and never reaches the target
	box.Value := "stray"
	FocusBox()
	Send("^a")
	Sleep(150)
	Send("^+e")
	menuShown := WinWait("ahk_class AutoHotkeyGUI ahk_pid " anvilPid, , 5)
	Check("menu for stray-key test appeared", menuShown != 0)
	Sleep(300)
	Send("q")    ; no item uses q
	Sleep(500)
	Check("stray key closes the menu", !WinExist("ahk_class AutoHotkeyGUI ahk_pid " anvilPid))
	Check("stray key did not reach the target", box.Value == "stray", "edit holds [" box.Value "]")

	; focus moving to another window closes the menu
	box.Value := "focus"
	FocusBox()
	Send("^a")
	Sleep(150)
	Send("^+e")
	menuShown := WinWait("ahk_class AutoHotkeyGUI ahk_pid " anvilPid, , 5)
	Check("menu for focus test appeared", menuShown != 0)
	Sleep(300)
	other := Gui("+AlwaysOnTop", "TextAnvil smoke other")
	other.AddText("w200", "other window")
	other.Show("x700 y200")
	WinActivate(other.Hwnd)
	Sleep(600)
	Check("focus change closes the menu", !WinExist("ahk_class AutoHotkeyGUI ahk_pid " anvilPid))
	other.Destroy()
	Check("focus change left the text alone", box.Value == "focus", "edit holds [" box.Value "]")

	; escape cancels
	box.Value := "unchanged"
	FocusBox()
	Send("^a")
	Sleep(150)
	Send("^+e")
	menuShown := WinWait("ahk_class AutoHotkeyGUI ahk_pid " anvilPid, , 5)
	Check("menu for escape test appeared", menuShown != 0)
	Sleep(300)
	Send("{Escape}")
	Sleep(500)
	Check("escape closes without change", !WinExist("ahk_class AutoHotkeyGUI ahk_pid " anvilPid) && box.Value == "unchanged", "edit holds [" box.Value "]")

	; the help glyph opens the Settings window; changing the theme and
	; applying writes the ini and the next menu still opens
	box.Value := "settings"
	FocusBox()
	Send("^a")
	Sleep(150)
	Send("^+e")
	menuShown := WinWait("ahk_class AutoHotkeyGUI ahk_pid " anvilPid, , 5)
	Check("menu for settings test appeared", menuShown != 0)
	Sleep(300)
	helpCtrl := 0
	for h in WinGetControlsHwnd(menuShown) {
		try if (ControlGetText(h) == Chr(0xE897))
			helpCtrl := h
	}
	try ControlClick(helpCtrl, menuShown, , , , "NA")
	settingsWin := 0
	loop 30 {
		Sleep(100)
		if (settingsWin := FindTitled("TextAnvil", anvilPid))
			break
	}
	Check("settings window opened from the help glyph", settingsWin != 0)
	if (settingsWin) {
		WinActivate(settingsWin)
		Sleep(300)
		ControlChooseString("Help", "ListBox1", settingsWin)
		Sleep(400)
		richOk := false
		try richOk := ControlGetHwnd("RICHEDIT50W1", settingsWin) != 0
		Check("help page shows a rich edit", richOk)
		ControlChooseString("Type it out", "ComboBox3", settingsWin)
		Sleep(400)
		reHelp := 0
		try reHelp := ControlGetHwnd("RICHEDIT50W2", settingsWin)
		firstLine := reHelp ? SendMessage(0xCE, 0, 0, reHelp) : -1
		caretLine := reHelp ? SendMessage(0xC9, -1, 0, reHelp) : -2
		Check("jump to scrolls the heading to the top", firstLine > 0 && caretLine = firstLine, "first " firstLine " caret " caretLine)
		ControlChooseString("Appearance", "ListBox1", settingsWin)
		Sleep(300)
		ControlClick("Phosphor", settingsWin, , , , "NA")
		Sleep(200)
		ControlClick("Apply", settingsWin, , , , "NA")
		Sleep(800)
	}
	Check("apply wrote the theme to the ini", InStr(FileRead(testIni, "UTF-8"), "`nTheme=phosphor") > 0)
	Check("apply kept the ini comments", InStr(FileRead(testIni, "UTF-8"), "; graphite (neutral dark)") > 0)
	Check("apply kept the hotkey as written", RegExMatch(FileRead(testIni, "UTF-8"), "m)^Menu=\^\+e$"))
	; a write that fails (read-only ini) must report and leave the hotkey alive
	if (settingsWin) {
		FileSetAttrib("+R", testIni)
		ControlClick("Ember", settingsWin, , , , "NA")
		Sleep(200)
		ControlClick("Apply", settingsWin, , , , "NA")
		Sleep(800)
		writeMsg := false
		for h in WinGetControlsHwnd(settingsWin) {
			try if (InStr(ControlGetText(h), "Could not write") = 1)
				writeMsg := true
		}
		Check("failed write is reported", writeMsg)
		FileSetAttrib("-R", testIni)
		ControlClick("Phosphor", settingsWin, , , , "NA")
		Sleep(200)
		ControlClick("Apply", settingsWin, , , , "NA")
		Sleep(800)
	}
	; the Menu page: unchecking the first row hides it, Apply writes Hide and
	; Items, and rechecking restores them
	if (settingsWin) {
		ControlChooseString("Menu and columns", "ListBox1", settingsWin)
		Sleep(300)
		try ControlFocus("SysListView321", settingsWin)
		Sleep(100)
		if (!WinActive("ahk_id " settingsWin))
			throw Error("The settings window lost focus; stopping before a keystroke goes astray")
		Send("{Home}{Space}")
		Sleep(200)
		ControlClick("Apply", settingsWin, , , , "NA")
		Sleep(800)
	}
	Check("apply wrote Hide=upper", RegExMatch(FileRead(testIni, "UTF-8"), "m)^Hide=upper$"))
	Check("apply wrote Items without upper", RegExMatch(FileRead(testIni, "UTF-8"), "m)^Items=lower,sentence,"))
	if (settingsWin) {
		try ControlFocus("SysListView321", settingsWin)
		Sleep(100)
		if (!WinActive("ahk_id " settingsWin))
			throw Error("The settings window lost focus; stopping before a keystroke goes astray")
		Send("{Home}{Space}")
		Sleep(200)
		ControlClick("Apply", settingsWin, , , , "NA")
		Sleep(800)
	}
	Check("rechecking restores Hide", RegExMatch(FileRead(testIni, "UTF-8"), "m)^Hide=$"))
	; closing with unsaved edits asks; No keeps the window and the edits
	if (settingsWin) {
		ControlChooseString("Behavior", "ListBox1", settingsWin)
		Sleep(300)
		ControlClick("Show tooltips after a transform", settingsWin, , , , "NA")
		Sleep(200)
		WinClose(settingsWin)
		mb := WinWait("ahk_class #32770 ahk_pid " anvilPid, , 3)
		Check("closing with edits asks to discard", mb != 0)
		if (mb) {
			ControlClick("&No", mb, , , , "NA")
			Sleep(500)
		}
		Check("saying No keeps the settings window", WinExist("ahk_id " settingsWin) && DllCall("IsWindowVisible", "Ptr", settingsWin))
		ControlClick("Show tooltips after a transform", settingsWin, , , , "NA")
		Sleep(200)
		ControlClick("Cancel", settingsWin, , , , "NA")
		Sleep(400)
	}
	Check("cancel closed the settings window", settingsWin && !WinExist("ahk_hwnd " settingsWin))
	FocusBox()
	Send("^a")
	Sleep(150)
	Send("^+e")
	menuShown := WinWait("ahk_class AutoHotkeyGUI ahk_pid " anvilPid, , 5)
	Check("menu opens after apply (hotkey re-registered)", menuShown != 0)
	Sleep(300)
	Send("u")
	Sleep(800)
	Check("transform works after apply", box.Value == "SETTINGS", "edit holds [" box.Value "]")
	; pinned mode: Ctrl+P keeps the menu open, each click re-captures the
	; current selection, a click with nothing selected changes nothing, and
	; clicking the pin again closes
	box.Value := "first title"
	FocusBox()
	Send("^a")
	Sleep(150)
	Send("^+e")
	menuShown := WinWait("ahk_class AutoHotkeyGUI ahk_pid " anvilPid, , 5)
	Check("menu for pin test appeared", menuShown != 0)
	Sleep(300)
	Send("^p")
	Sleep(300)
	Check("menu still visible after Ctrl+P", WinExist("ahk_class AutoHotkeyGUI ahk_pid " anvilPid) != 0)
	upperCtrl := 0
	pinCtrl := 0
	for h in WinGetControlsHwnd(menuShown) {
		try {
			txt := ControlGetText(h)
			if (txt == "UPPERCASE")
				upperCtrl := h
			if (txt == Chr(0xE840))    ; the pinned glyph: these blocks run after Ctrl+P
				pinCtrl := h
		}
	}
	Check("pinned menu lists UPPERCASE and the pin", upperCtrl && pinCtrl)
	box.Value := "second title"
	FocusBox()
	Send("^a")
	Sleep(150)
	ControlClick(upperCtrl, menuShown, , , , "NA")
	Sleep(1000)
	Check("pinned click transformed the new selection", box.Value == "SECOND TITLE", "edit holds [" box.Value "]")
	Check("menu still visible after a pinned click", WinExist("ahk_class AutoHotkeyGUI ahk_pid " anvilPid) != 0)
	box.Value := ""
	FocusBox()
	A_Clipboard := "hello"
	Sleep(150)
	ControlClick(upperCtrl, menuShown, , , , "NA")
	Sleep(1000)
	Check("pinned click with nothing selected typed nothing", box.Value == "", "edit holds [" box.Value "]")
	Check("pinned click with nothing selected left the clipboard alone", A_Clipboard == "hello", "clipboard is [" A_Clipboard "]")
	Check("menu still visible after the empty pinned click", WinExist("ahk_class AutoHotkeyGUI ahk_pid " anvilPid) != 0)
	; pinned Copy stats re-captures and writes the stats to the clipboard
	copyCtrl := 0
	for h in WinGetControlsHwnd(menuShown) {
		try if (ControlGetText(h) == "Copy stats")
			copyCtrl := h
	}
	box.Value := "one two"
	FocusBox()
	Send("^a")
	Sleep(150)
	ControlClick(copyCtrl, menuShown, , , , "NA")
	Sleep(800)
	Check("pinned copy stats put the stats on the clipboard", InStr(A_Clipboard, "Words: 2`n") = 1, "clipboard is [" A_Clipboard "]")
	Check("menu still visible after copy stats", WinExist("ahk_class AutoHotkeyGUI ahk_pid " anvilPid) != 0)
	; dragging the blank part of the title bar moves the window without activating it
	WinGetPos(&bx, &by, &bw, &bh, menuShown)
	MouseClickDrag("Left", bx + bw - 120, by + 12, bx + bw - 20, by + 112, 10)
	Sleep(400)
	WinGetPos(&bx2, &by2, , , menuShown)
	Check("title bar drag moved the window", Abs((bx2 - bx) - 100) <= 4 && Abs((by2 - by) - 100) <= 4, "moved by " (bx2 - bx) "," (by2 - by))
	activeTitle := ""
	try activeTitle := WinGetTitle("A") " / " WinGetClass("A")
	Check("drag left the host window active", WinExist("A") = host.Hwnd, "active is [" activeTitle "]")
	FocusBox()
	MouseMove(100, 100)
	; the click destroys the window from inside its own handler, so ControlClick
	; may complain afterward that the control is gone
	try ControlClick(pinCtrl, menuShown, , , , "NA")
	Sleep(500)
	Check("unpinning closes the menu", !WinExist("ahk_class AutoHotkeyGUI ahk_pid " anvilPid))

	; Shift+accelerator types the result instead of pasting: the clipboard
	; is never touched beyond the capture
	A_Clipboard := "KEEP1"
	Sleep(100)
	box.Value := "abc"
	FocusBox()
	Send("^a")
	Sleep(150)
	Send("^+e")
	menuShown := WinWait("ahk_class AutoHotkeyGUI ahk_pid " anvilPid, , 5)
	Check("menu for shift-type test appeared", menuShown != 0)
	Sleep(300)
	Send("+u")
	Sleep(1500)
	Check("shift+accelerator typed the result", box.Value == "ABC", "edit holds [" box.Value "]")
	Check("typing left the clipboard alone", A_Clipboard == "KEEP1", "clipboard is [" A_Clipboard "]")

	; Type it out types the clipboard text over the selection, not the selection
	A_Clipboard := "from clip"
	box.Value := "x"
	FocusBox()
	Send("^a")
	Sleep(150)
	Send("^+e")
	menuShown := WinWait("ahk_class AutoHotkeyGUI ahk_pid " anvilPid, , 5)
	Check("menu for typeout test appeared", menuShown != 0)
	Sleep(300)
	Send("j")
	Sleep(1500)
	Check("type it out typed the clipboard", box.Value == "from clip", "edit holds [" box.Value "]")
	Check("type it out left the clipboard alone", A_Clipboard == "from clip", "clipboard is [" A_Clipboard "]")

	; a two-line clipboard is typed as one line (LineBreaks=space), no Enter
	A_Clipboard := "line one`r`nline two"
	box.Value := "zzz"
	FocusBox()
	Send("^a")
	Sleep(150)
	Send("^+e")
	menuShown := WinWait("ahk_class AutoHotkeyGUI ahk_pid " anvilPid, , 5)
	Check("menu for two-line typeout appeared", menuShown != 0)
	Sleep(300)
	Send("j")
	Sleep(1500)
	Check("line breaks typed as spaces", box.Value == "line one line two", "edit holds [" box.Value "]")

	; Shift with a key no item uses closes the menu instead of typing a capital
	; letter over the selection
	box.Value := "shifted"
	FocusBox()
	Send("^a")
	Sleep(150)
	Send("^+e")
	menuShown := WinWait("ahk_class AutoHotkeyGUI ahk_pid " anvilPid, , 5)
	Check("menu for shift-stray test appeared", menuShown != 0)
	Sleep(300)
	Send("+q")
	Sleep(500)
	Check("shift+stray key closes the menu", !WinExist("ahk_class AutoHotkeyGUI ahk_pid " anvilPid))
	Check("shift+stray key did not reach the target", box.Value == "shifted", "edit holds [" box.Value "]")

	; a second activation during a type-out is refused: pinned, click Type it
	; out, then click UPPERCASE while it is still typing; the text is typed
	; exactly once and nothing is uppercased. (A keyboard trigger cannot be
	; tested here: AutoHotkey's Send releases artificially held modifiers,
	; so a sent Ctrl+Shift+E never arrives whole mid-typing.)
	long := ""
	loop 40
		long .= "abcdefgh "
	long := RTrim(long)
	A_Clipboard := long
	box.Value := long
	FocusBox()
	Send("^a")
	Sleep(150)
	Send("^+e")
	menuShown := WinWait("ahk_class AutoHotkeyGUI ahk_pid " anvilPid, , 5)
	Check("menu for busy test appeared", menuShown != 0)
	Sleep(300)
	Send("^p")
	Sleep(300)
	typeoutCtrl := 0
	upperCtrl := 0
	pinCtrl := 0
	for h in WinGetControlsHwnd(menuShown) {
		try {
			txt := ControlGetText(h)
			if (txt == "Type it out")
				typeoutCtrl := h
			if (txt == "UPPERCASE")
				upperCtrl := h
			if (txt == Chr(0xE840))    ; the pinned glyph: these blocks run after Ctrl+P
				pinCtrl := h
		}
	}
	Check("pinned menu for busy test lists Type it out", typeoutCtrl && upperCtrl && pinCtrl)
	ControlClick(typeoutCtrl, menuShown, , , , "NA")
	Sleep(400)
	ControlClick(upperCtrl, menuShown, , , , "NA")
	Sleep(400)
	Check("menu still visible during typing", WinExist("ahk_class AutoHotkeyGUI ahk_pid " anvilPid) != 0)
	; wait for the typing to finish: the box stops growing
	lastLen := -1
	loop 60 {
		Sleep(500)
		if (StrLen(box.Value) = lastLen)
			break
		lastLen := StrLen(box.Value)
	}
	try ControlClick(pinCtrl, menuShown, , , , "NA")
	Sleep(400)
	typedText := box.Value
	diffAt := 0
	loop Min(StrLen(typedText), StrLen(long)) {
		if (SubStr(typedText, A_Index, 1) != SubStr(long, A_Index, 1)) {
			diffAt := A_Index
			break
		}
	}
	Check("text typed exactly once", typedText == long, "edit holds " StrLen(typedText) " chars, want " StrLen(long) "; first difference at " diffAt " [" SubStr(typedText, Max(1, diffAt - 5), 12) "] code " (diffAt ? Ord(SubStr(typedText, diffAt, 1)) : "none") "; tail [" SubStr(typedText, -12) "]")

	; quick start: a fresh ini shows the page about two seconds after start,
	; and unchecking the box writes ShowQuickStart=0
	DetectHiddenWindows(true)
	if (w := WinExist("TextAnvil GUI ahk_class AutoHotkey")) {
		WinClose(w)
		WinWaitClose(w, , 3)
	}
	DetectHiddenWindows(false)
	qsIni := A_Temp "\textanvil-smoke-qs.ini"
	FileOpen(qsIni, "w", "UTF-8-RAW").Write(RegExReplace(iniText, "m)^ShowQuickStart=.*$", "ShowQuickStart=1"))
	if (A_Args.Length && FileExist(A_Args[1]))
		Run('"' A_Args[1] '" /ini "' qsIni '"', , , &anvilPid)
	else
		Run('"' A_AhkPath '" "' root '\TextAnvil.ahk" /ini "' qsIni '"', , , &anvilPid)
	settingsWin := 0
	loop 60 {
		Sleep(100)
		if (settingsWin := FindTitled("TextAnvil", anvilPid))
			break
	}
	Check("quick start opened on a fresh ini", settingsWin != 0)
	qsTexts := Map()
	if (settingsWin) {
		for h in WinGetControlsHwnd(settingsWin) {
			try qsTexts[ControlGetText(h)] := h
		}
	}
	Check("quick start page has the startup checkbox and Close", qsTexts.Has("Show this at startup") && qsTexts.Has("Close"))
	if (settingsWin) {
		ControlClick("Show this at startup", settingsWin, , , , "NA")
		Sleep(500)
	}
	Check("unchecking wrote ShowQuickStart=0", RegExMatch(FileRead(qsIni, "UTF-8"), "m)^ShowQuickStart=0$"))
	if (settingsWin) {
		ControlClick("Close", settingsWin, , , , "NA")
		Sleep(400)
	}
	Check("close dismissed the quick start", settingsWin && !WinExist("ahk_hwnd " settingsWin))
	try FileDelete(qsIni)
} catch Error as e {
	fails += 1
	lines.Push("ERROR " e.Message " (" e.File ":" e.Line ")")
}

try {
	if (IsObject(host))
		host.Destroy()
}
try {
	DetectHiddenWindows(true)
	if (w := WinExist("TextAnvil GUI ahk_class AutoHotkey")) {
		WinClose(w)
		WinWaitClose(w, , 3)
	}
}
try FileDelete(testIni)
if (replacedExe != "" && FileExist(replacedExe)) {
	try {
		Run('"' replacedExe '" /child')
		lines.Push("relaunched " replacedExe)
	}
}
lines.Push(fails = 0 ? "all checks passed" : fails " check(s) failed")
f := FileOpen(A_ScriptDir "\gui-smoke.txt", "w", "UTF-8-RAW")
for line in lines
	f.Write(line "`n")
f.Close()
ExitApp(fails)
