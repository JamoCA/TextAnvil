; Captures the screenshots used by the project page, the blog post, and the
; social images. Needs an interactive session. Like tests\GuiSmoke.ahk it
; opens its OWN host window with an edit box and never touches another
; program: every keystroke is aimed at that box, and the run stops if the
; box cannot take focus. TextAnvil runs with /ini pointing at a throwaway
; settings file, so TextAnvil.ini is not touched. A running TextAnvil.exe is
; relaunched when the run ends.
; Run with:
;   "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" tools\Screenshots.ahk [path\to\TextAnvil.exe] [outDir]
; Defaults: dist\TextAnvil.exe and marketing\site\img. Writes PNG files at
; the screen's physical pixel size (125 percent scaling gives 1.25x images).
#Requires AutoHotkey v2.0
#SingleInstance Off
#Warn All, StdOut
SetTitleMatchMode(2)
SendLevel(1)
CoordMode("Mouse", "Screen")

root := RegExReplace(A_LineFile, "\\tools\\[^\\]+$", "")
exe := (A_Args.Length >= 1 && FileExist(A_Args[1])) ? A_Args[1] : root "\dist\TextAnvil.exe"
outDir := (A_Args.Length >= 2) ? A_Args[2] : root "\marketing\site\img"
if (!FileExist(exe)) {
	FileAppend("Not found: " exe "`n", "*")
	ExitApp(2)
}
DirCreate(outDir)

anvilPid := 0
replacedExe := ""
host := ""
box := ""
tempInis := []
written := []

Log(msg) {
	FileAppend(msg "`n", "*")
}

FocusBox() {
	global host, box
	WinActivate(host.Hwnd)
	if (!WinWaitActive(host.Hwnd, , 2))
		throw Error("The host window could not take focus (is someone using the machine?); stopping before any keystroke goes astray")
	box.Focus()
	Sleep(50)
}

FindTitled(title, pid) {
	for w in WinGetList("ahk_class AutoHotkeyGUI ahk_pid " pid) {
		try if (WinGetTitle(w) == title)
			return w
	}
	return 0
}

; --- GDI+ screen capture of one window's visible frame to a PNG ---
Gdip_Start() {
	static token := 0
	if (token)
		return token
	DllCall("LoadLibrary", "Str", "gdiplus")
	si := Buffer(A_PtrSize = 8 ? 24 : 16, 0)
	NumPut("UInt", 1, si)
	DllCall("gdiplus\GdiplusStartup", "Ptr*", &token, "Ptr", si, "Ptr", 0)
	return token
}

WindowFrame(hwnd, &x, &y, &w, &h) {
	rect := Buffer(16, 0)
	; DWMWA_EXTENDED_FRAME_BOUNDS (9) excludes the invisible resize border
	if (DllCall("dwmapi\DwmGetWindowAttribute", "Ptr", hwnd, "UInt", 9, "Ptr", rect, "UInt", 16) = 0) {
		x := NumGet(rect, 0, "Int")
		y := NumGet(rect, 4, "Int")
		w := NumGet(rect, 8, "Int") - x
		h := NumGet(rect, 12, "Int") - y
	} else
		WinGetPos(&x, &y, &w, &h, hwnd)
}

SavePng(hwnd, name, pad := 0) {
	global outDir, written
	Gdip_Start()
	WindowFrame(hwnd, &x, &y, &w, &h)
	x -= pad, y -= pad, w += 2 * pad, h += 2 * pad
	hdc := DllCall("GetDC", "Ptr", 0, "Ptr")
	mdc := DllCall("CreateCompatibleDC", "Ptr", hdc, "Ptr")
	hbm := DllCall("CreateCompatibleBitmap", "Ptr", hdc, "Int", w, "Int", h, "Ptr")
	old := DllCall("SelectObject", "Ptr", mdc, "Ptr", hbm, "Ptr")
	DllCall("BitBlt", "Ptr", mdc, "Int", 0, "Int", 0, "Int", w, "Int", h, "Ptr", hdc, "Int", x, "Int", y, "UInt", 0x40CC0020)
	DllCall("SelectObject", "Ptr", mdc, "Ptr", old)
	DllCall("DeleteDC", "Ptr", mdc)
	DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdc)
	pBitmap := 0
	DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "Ptr", hbm, "Ptr", 0, "Ptr*", &pBitmap)
	clsid := Buffer(16, 0)
	DllCall("ole32\CLSIDFromString", "Str", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "Ptr", clsid)
	path := outDir "\" name ".png"
	try FileDelete(path)
	rc := DllCall("gdiplus\GdipSaveImageToFile", "Ptr", pBitmap, "Str", path, "Ptr", clsid, "Ptr", 0)
	DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
	DllCall("DeleteObject", "Ptr", hbm)
	written.Push(name ".png " w "x" h)
	Log((rc = 0 ? "wrote " : "FAILED ") path " (" w "x" h ")")
}

; --- TextAnvil with a throwaway ini for one theme ---
StartAnvil(theme) {
	global root, exe, anvilPid, tempInis
	iniText := FileRead(root "\TextAnvil.default.ini", "UTF-8")
	iniText := RegExReplace(iniText, "m)^Theme=.*$", "Theme=" theme)
	iniText := RegExReplace(iniText, "m)^ShowQuickStart=.*$", "ShowQuickStart=0")
	iniPath := A_Temp "\textanvil_shots_" theme ".ini"
	FileOpen(iniPath, "w", "UTF-8-RAW").Write(iniText)
	tempInis.Push(iniPath)
	Run('"' exe '" /ini "' iniPath '"', , , &anvilPid)
	DetectHiddenWindows(true)
	ok := WinWait("TextAnvil GUI ahk_class AutoHotkey ahk_pid " anvilPid, , 8)
	DetectHiddenWindows(false)
	if (!ok)
		throw Error("TextAnvil did not start from " exe)
	Sleep(600)
}

OpenMenu(text) {
	global box, anvilPid
	box.Value := text
	FocusBox()
	Send("^a")
	Sleep(200)
	Send("^+e")
	w := WinWait("ahk_class AutoHotkeyGUI ahk_pid " anvilPid, , 5)
	if (!w)
		throw Error("The menu did not open")
	Sleep(500)
	return w
}

CloseMenu() {
	Send("{Escape}")
	Sleep(400)
}

ControlByText(win, text) {
	for h in WinGetControlsHwnd(win) {
		try if (ControlGetText(h) == text)
			return h
	}
	return 0
}

; Remember a running TextAnvil.exe; starting ours replaces it. Found by
; process name and then waited for, because a copy Build.ps1 started a moment
; ago has not renamed its window to "TextAnvil GUI" yet.
try {
	DetectHiddenWindows(true)
	if (runningPid := ProcessExist("TextAnvil.exe")) {
		try replacedExe := ProcessGetPath(runningPid)
		WinWait("TextAnvil GUI ahk_class AutoHotkey ahk_pid " runningPid, , 5)
	} else if (running := WinExist("TextAnvil GUI ahk_class AutoHotkey")) {
		try replacedExe := ProcessGetPath(WinGetPID(running))
	}
	if (InStr(replacedExe, "AutoHotkey"))
		replacedExe := ""
	DetectHiddenWindows(false)
}

sampleTitle := "the best of me (live)"
sampleStats := "Select text in any Windows program and TextAnvil changes it where it sits. Nothing is sent anywhere. Questions? Write to hello@example.com or read the notes at https://www.mycfml.com/TextAnvil/ first."
sampleDirty := "Name: Acme Co." Chr(0xA0) "`nState: CA" Chr(0xA0) "`nZip: 94103" Chr(0x200B)

try {
	; the screensaver owns its own desktop; end it the way real input would
	ssRunning := false
	DllCall("SystemParametersInfo", "UInt", 0x72, "UInt", 0, "Int*", &ssRunning, "UInt", 0)
	if (ssRunning) {
		if (ssPid := ProcessExist("scrnsave.scr"))
			ProcessClose(ssPid)
		Sleep(1500)
	}

	host := Gui("+AlwaysOnTop", "Notes")
	host.SetFont("s11", "Segoe UI")
	host.MarginX := 12
	host.MarginY := 12
	box := host.AddEdit("w560 h150 vText Multi")
	host.Show("x180 y140")
	FocusBox()
	Sleep(300)

	; 1. graphite: the palette on a short title, before and after
	StartAnvil("graphite")
	box.Value := sampleTitle
	FocusBox()
	Send("^a")
	Sleep(300)
	SavePng(host.Hwnd, "host-before")
	Send("^+e")
	pal := WinWait("ahk_class AutoHotkeyGUI ahk_pid " anvilPid, , 5)
	Sleep(500)
	SavePng(pal, "menu-graphite")
	Send("t")
	Sleep(1200)
	Send("{End}")
	Sleep(200)
	SavePng(host.Hwnd, "host-after")

	; 2. the stats column on a paragraph
	pal := OpenMenu(sampleStats)
	SavePng(pal, "menu-stats")
	CloseMenu()

	; 3. the hidden whitespace warning and the More stats window
	pal := OpenMenu(sampleDirty)
	SavePng(pal, "menu-warning")
	moreCtrl := ControlByText(pal, "More stats...")
	try ControlClick(moreCtrl, pal, , , , "NA")
	statsWin := 0
	loop 30 {
		Sleep(100)
		if (statsWin := FindTitled("TextAnvil stats", anvilPid))
			break
	}
	if (statsWin) {
		Sleep(500)
		SavePng(statsWin, "more-stats")
		Send("{Escape}")
		Sleep(400)
	}

	; 4. the Settings window pages, opened from the title bar glyph (which
	; lands on Help); the host drops out of the topmost band so it cannot
	; cover the window
	pal := OpenMenu(sampleTitle)
	host.Opt("-AlwaysOnTop")
	helpCtrl := ControlByText(pal, Chr(0xE897))
	try ControlClick(helpCtrl, pal, , , , "NA")
	settingsWin := 0
	loop 30 {
		Sleep(100)
		if (settingsWin := FindTitled("TextAnvil", anvilPid))
			break
	}
	if (settingsWin) {
		WinActivate(settingsWin)
		Sleep(300)
		ControlChooseString("Hotkeys", "ListBox1", settingsWin)
		Sleep(600)
		SavePng(settingsWin, "settings-hotkeys")
		for pair in [["Menu and columns", "settings-menu"], ["Appearance", "settings-appearance"], ["Quick start", "settings-quickstart"], ["Help", "settings-help"], ["About", "settings-about"]] {
			ControlChooseString(pair[1], "ListBox1", settingsWin)
			Sleep(600)
			SavePng(settingsWin, pair[2])
		}
		ControlChooseString("Hotkeys", "ListBox1", settingsWin)
		Sleep(300)
		ControlClick("Cancel", settingsWin, , , , "NA")
		Sleep(500)
	}
	host.Opt("+AlwaysOnTop")

	; 5. the other two themes
	for theme in ["ember", "phosphor"] {
		StartAnvil(theme)
		pal := OpenMenu(sampleStats)
		SavePng(pal, "menu-" theme)
		CloseMenu()
	}

	Run('"' exe '" --exit')
	Sleep(1200)
} catch Error as e {
	Log("ERROR " e.Message " (" e.File ":" e.Line ")")
	try Run('"' exe '" --exit')
	Sleep(800)
}

try host.Destroy()
for tmpIni in tempInis
	try FileDelete(tmpIni)
if (replacedExe != "" && FileExist(replacedExe)) {
	Run('"' replacedExe '" /child')
	Log("relaunched " replacedExe)
}
Log(written.Length " screenshots in " outDir)
ExitApp(0)
