; TextAnvil - transform text in place from a hotkey, a Ctrl+Right-click
; floating menu, or the command line. MIT License, see LICENSE.
;
; No arguments (or only /child): tray utility mode.
; Any other argument: command-line mode, see --help.
#Requires AutoHotkey v2.0
#SingleInstance Off
#Warn All, OutputDebug

;@Ahk2Exe-SetName TextAnvil
;@Ahk2Exe-SetDescription TextAnvil text transformer
;@Ahk2Exe-SetVersion 1.2.0
;@Ahk2Exe-SetCopyright (c) 2026 James Moberg
;@Ahk2Exe-SetMainIcon build\TextAnvil.ico
;@Ahk2Exe-AddResource data\anyascii.bin, ANYASCII_BIN
;@Ahk2Exe-AddResource TextAnvil.default.ini, DEFAULT_INI
;@Ahk2Exe-AddResource docs\help\quickstart.txt, QUICKSTART_TXT
;@Ahk2Exe-AddResource docs\help\help.txt, HELP_TXT
;@Ahk2Exe-AddResource docs\help\about.txt, ABOUT_TXT
;@Ahk2Exe-AddResource LICENSE, LICENSE_TXT

#Include %A_LineFile%\..\lib\Version.ahk
#Include %A_LineFile%\..\lib\Config.ahk
#Include %A_LineFile%\..\lib\Transforms.ahk
#Include %A_LineFile%\..\lib\Actions.ahk
#Include %A_LineFile%\..\lib\TitleCase.ahk
#Include %A_LineFile%\..\lib\Entities.ahk
#Include %A_LineFile%\..\lib\Symbols.ahk
#Include %A_LineFile%\..\lib\Cleanup.ahk
#Include %A_LineFile%\..\lib\Lists.ahk
#Include %A_LineFile%\..\lib\Align.ahk
#Include %A_LineFile%\..\lib\Spaces.ahk
#Include %A_LineFile%\..\lib\Stats.ahk
#Include %A_LineFile%\..\lib\SettingsModel.ahk
#Include %A_LineFile%\..\lib\HelpPages.ahk
#Include %A_LineFile%\..\lib\AnyAscii.ahk
#Include %A_LineFile%\..\lib\CodeCase.ahk
#Include %A_LineFile%\..\lib\Rng.ahk
#Include %A_LineFile%\..\lib\TypeOut.ahk
#Include %A_LineFile%\..\lib\Pseudo.ahk
#Include %A_LineFile%\..\lib\Protect.ahk
#Include %A_LineFile%\..\lib\Json.ahk
#Include %A_LineFile%\..\lib\Io.ahk
#Include %A_LineFile%\..\lib\Cli.ahk
#Include %A_LineFile%\..\lib\Theme.ahk
#Include %A_LineFile%\..\lib\MenuModel.ahk
#Include %A_LineFile%\..\lib\Gui.ahk
#Include %A_LineFile%\..\lib\Settings.ahk
#Include %A_LineFile%\..\lib\StatsWindow.ahk

Main()

Main() {
	m := Main_Mode(A_Args)
	if (m["mode"] = "gui") {
		; A tray utility should not throw modal error dialogs: log, say so
		; in a balloon, and carry on.
		OnError(Gui_OnError)
		Gui_Start(m["hideTray"], m["iniPath"])
		return
	}
	; In CLI mode a runtime error must never become a dialog: a cfexecute
	; caller would hang on it. Report on stderr and exit 5 instead.
	OnError(Cli_OnError)
	ExitApp(Cli_Main(A_Args, Cli_RealIo()))
}

Gui_OnError(e, mode) {
	line := FormatTime(, "yyyy-MM-dd HH:mm:ss") " " e.Message " (" e.File ":" e.Line ")`n"
	try FileAppend(line, A_Temp "\TextAnvil-errors.log", "UTF-8")
	try Gui_Close()
	TrayTip("TextAnvil hit an error: " e.Message "`nLogged to " A_Temp "\TextAnvil-errors.log", TA_NAME, "Icon!")
	return 1
}

Cli_OnError(e, mode) {
	Io_StderrWrite("textanvil: " e.Message "`n")
	ExitApp(5)
}
