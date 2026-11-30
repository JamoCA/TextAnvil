; "Type it out" (spec 6): simulated typing for fields that refuse Ctrl+V,
; paced like James's Ctrl+1 macro. TypeOut_Prepare and TypeOut_Delay are
; pure; TypeOut_Send drives the keyboard.

; Make text typeable: curly quotes and dashes become ASCII (Symbols_ToAscii),
; tabs and non-breaking spaces become spaces, CRLF and CR become LF, and LF
; becomes a space unless lineBreaks is "enter" or "shiftenter".
TypeOut_Prepare(text, lineBreaks := "space") {
	s := Symbols_ToAscii(text)
	s := StrReplace(s, Chr(0xA0), " ")
	s := StrReplace(s, "`t", " ")
	s := StrReplace(s, "`r`n", "`n")
	s := StrReplace(s, "`r", "`n")
	mode := StrLower(lineBreaks)
	if (mode != "enter" && mode != "shiftenter")
		s := StrReplace(s, "`n", " ")
	return s
}

; Integer value of [TypeOut] <key>, or the default when missing or not a number.
TypeOut_Setting(cfg, key, default) {
	value := Config_Get(cfg, "TypeOut", key, "")
	return IsInteger(value) ? Integer(value) : default
}

; Milliseconds to wait after one character: MinMs..MaxMs, or one time in
; SlowEvery (0 or less = never) SlowMinMs..SlowMaxMs instead.
TypeOut_Delay(gen, cfg) {
	minMs := TypeOut_Setting(cfg, "MinMs", 50)
	maxMs := TypeOut_Setting(cfg, "MaxMs", 150)
	slowEvery := TypeOut_Setting(cfg, "SlowEvery", 3)
	slowMin := TypeOut_Setting(cfg, "SlowMinMs", 150)
	slowMax := TypeOut_Setting(cfg, "SlowMaxMs", 350)
	if (slowEvery >= 1 && gen.Next(1, slowEvery) = slowEvery)
		return gen.Next(Min(slowMin, slowMax), Max(slowMin, slowMax))
	return gen.Next(Min(minMs, maxMs), Max(minMs, maxMs))
}

; Type text (already prepared) into the active window one character at a
; time. LF sends Enter or Shift+Enter per [TypeOut] LineBreaks (a prepared
; text only contains LF in those modes). Escape aborts. Returns the number
; of characters typed. Empty text returns 0 without touching anything.
TypeOut_Send(text, cfg, gen := "") {
	if (text = "")
		return 0
	if (!IsObject(gen))
		gen := Rng(0)
	mode := StrLower(Config_Get(cfg, "TypeOut", "LineBreaks", "space"))
	; Event mode: SendInput removes the script's keyboard hook for each send,
	; and that hook is what carries the Escape abort and the menu's hook
	; hotkeys. Keeping it installed means a key pressed mid-typing is seen,
	; not dropped into the document. These settings are per thread.
	SendMode("Event")
	SetKeyDelay(0, 0)
	TypeOut_Abort(false)
	escapeOn := Gui_RegisterHotkey("Escape", (*) => TypeOut_Abort(true))
	typed := 0
	try {
		Loop Parse text {
			if (TypeOut_Abort())
				break
			; pause while a modifier is held: a character sent then would reach
			; the target as a shortcut, and the trigger hotkey must be seen whole
			while (!TypeOut_Abort() && TypeOut_ModifierHeld())
				Sleep(10)
			if (TypeOut_Abort())
				break
			c := A_LoopField
			if (c = "`n") {
				if (mode = "enter")
					Send("{Enter}")
				else if (mode = "shiftenter")
					Send("+{Enter}")
				else
					SendText(" ")
			} else {
				SendText(c)
			}
			typed += 1
			Sleep(TypeOut_Delay(gen, cfg))
		}
	} finally {
		if (escapeOn)
			try Hotkey("Escape", "Off")
	}
	return typed
}

TypeOut_ModifierHeld() {
	for key in ["Ctrl", "Shift", "Alt", "LWin", "RWin"] {
		if (GetKeyState(key))
			return true
	}
	return false
}

; Abort flag shared with the Escape hotkey: TypeOut_Abort() reads it,
; TypeOut_Abort(true|false) sets it. Returns the current value.
TypeOut_Abort(value := unset) {
	static aborted := false
	if (IsSet(value))
		aborted := value ? true : false
	return aborted
}
