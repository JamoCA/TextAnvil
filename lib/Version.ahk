; TextAnvil version and product name. Single source of truth for --version,
; the JSON envelope, and the About box. The ;@Ahk2Exe-SetVersion directive in
; TextAnvil.ahk must match; tools\Build.ps1 refuses to build if it does not.
global TA_VERSION := "1.2.0"
global TA_NAME := "TextAnvil"
; Shown on the About page and in the help; the copyright line matches LICENSE.
global TA_URL := "https://github.com/JamoCA/TextAnvil/"
global TA_SITE := "https://www.mycfml.com/TextAnvil/"
global TA_COPYRIGHT := "Copyright (c) 2026 James Moberg"
