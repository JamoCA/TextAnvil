; GUI face: hotkey registration that never throws. The pure menu model is
; tested in MenuModelTests.ahk; the window itself by tests\GuiSmoke.ahk.
Register_GuiTests(t) {
	t.Add("gui: register hotkey never throws", Test_Gui_RegisterHotkey)
}

Test_Gui_RegisterHotkey(t) {
	t.True(!Gui_RegisterHotkey("NotAKey!!", (*) => 0))
	t.True(!Gui_RegisterHotkey("", (*) => 0))
	t.True(Gui_RegisterHotkey("^!F12", (*) => 0))
	Hotkey("^!F12", "Off")
}
