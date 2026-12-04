; TextAnvil test runner entry point.
; Run with: "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" tests\Run.ahk [filter]
; or:       pwsh -File tools\Run-Tests.ps1 [-Filter substring]
#Requires AutoHotkey v2.0
#SingleInstance Off
#Warn All, StdOut

; --- library under test ---
#Include %A_LineFile%\..\..\lib\Version.ahk
#Include %A_LineFile%\..\..\lib\Config.ahk
#Include %A_LineFile%\..\..\lib\Theme.ahk
#Include %A_LineFile%\..\..\lib\Transforms.ahk
#Include %A_LineFile%\..\..\lib\Actions.ahk
#Include %A_LineFile%\..\..\lib\TitleCase.ahk
#Include %A_LineFile%\..\..\lib\Entities.ahk
#Include %A_LineFile%\..\..\lib\Symbols.ahk
#Include %A_LineFile%\..\..\lib\AnyAscii.ahk
#Include %A_LineFile%\..\..\lib\CodeCase.ahk
#Include %A_LineFile%\..\..\lib\Rng.ahk
#Include %A_LineFile%\..\..\lib\TypeOut.ahk
#Include %A_LineFile%\..\..\lib\Pseudo.ahk
#Include %A_LineFile%\..\..\lib\Protect.ahk
#Include %A_LineFile%\..\..\lib\Json.ahk
#Include %A_LineFile%\..\..\lib\Io.ahk
#Include %A_LineFile%\..\..\lib\Cli.ahk
#Include %A_LineFile%\..\..\lib\MenuModel.ahk
#Include %A_LineFile%\..\..\lib\Gui.ahk
#Include %A_LineFile%\..\..\lib\Settings.ahk
#Include %A_LineFile%\..\..\lib\StatsWindow.ahk
#Include %A_LineFile%\..\..\lib\Cleanup.ahk
#Include %A_LineFile%\..\..\lib\Lists.ahk
#Include %A_LineFile%\..\..\lib\Align.ahk
#Include %A_LineFile%\..\..\lib\Spaces.ahk
#Include %A_LineFile%\..\..\lib\Stats.ahk
#Include %A_LineFile%\..\..\lib\SettingsModel.ahk
#Include %A_LineFile%\..\..\lib\HelpPages.ahk

; --- harness ---
#Include %A_LineFile%\..\TestRunner.ahk

; --- cases ---
#Include %A_LineFile%\..\Cases\HarnessTests.ahk
#Include %A_LineFile%\..\Cases\ConfigTests.ahk
#Include %A_LineFile%\..\Cases\CaseTests.ahk
#Include %A_LineFile%\..\Cases\TitleTests.ahk
#Include %A_LineFile%\..\Cases\CleanupTests.ahk
#Include %A_LineFile%\..\Cases\ListsTests.ahk
#Include %A_LineFile%\..\Cases\AlignTests.ahk
#Include %A_LineFile%\..\Cases\AnyAsciiTests.ahk
#Include %A_LineFile%\..\Cases\CodeTests.ahk
#Include %A_LineFile%\..\Cases\PseudoTests.ahk
#Include %A_LineFile%\..\Cases\ProtectTests.ahk
#Include %A_LineFile%\..\Cases\SweepTests.ahk
#Include %A_LineFile%\..\Cases\CliTests.ahk
#Include %A_LineFile%\..\Cases\MenuModelTests.ahk
#Include %A_LineFile%\..\Cases\GuiTests.ahk
#Include %A_LineFile%\..\Cases\ThemeTests.ahk
#Include %A_LineFile%\..\Cases\ActionsTests.ahk
#Include %A_LineFile%\..\Cases\TypeOutTests.ahk
#Include %A_LineFile%\..\Cases\SpacesTests.ahk
#Include %A_LineFile%\..\Cases\StatsTests.ahk
#Include %A_LineFile%\..\Cases\SettingsModelTests.ahk
#Include %A_LineFile%\..\Cases\HelpTests.ahk

t := TestRunner()
Register_HarnessTests(t)
Register_ConfigTests(t)
Register_CaseTests(t)
Register_TitleTests(t)
Register_CleanupTests(t)
Register_ListsTests(t)
Register_AlignTests(t)
Register_AnyAsciiTests(t)
Register_CodeTests(t)
Register_PseudoTests(t)
Register_ProtectTests(t)
Register_SweepTests(t)
Register_CliTests(t)
Register_MenuModelTests(t)
Register_GuiTests(t)
Register_ThemeTests(t)
Register_ActionsTests(t)
Register_TypeOutTests(t)
Register_SpacesTests(t)
Register_StatsTests(t)
Register_SettingsModelTests(t)
Register_HelpTests(t)
ExitApp(t.Run(A_Args.Length ? A_Args[1] : ""))
