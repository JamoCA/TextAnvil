; Typographic punctuation and symbols to ASCII (spec 8.4 "asciipunct").
; The table is a port of symbolsToAscii() in the author's ColdFusion
; UDF.cfc (itself based on the NLM Lexical Systems mapSymbolToAscii
; table), plus the extras from the AutoHotkey RemoveChar list that the table
; lacks. Accented letters are not touched; that is AnyAscii's job.

Symbols_ToAscii(text) {
	s := text
	s := RegExReplace(s, "[\x{00B4}\x{02B9}\x{02BC}\x{02C8}\x{0301}\x{2018}\x{2019}\x{201B}\x{2032}\x{2034}\x{2037}]", "'")
	s := RegExReplace(s, "[\x{00AB}\x{00BB}\x{02BA}\x{030B}\x{030E}\x{201C}\x{201D}\x{201E}\x{201F}\x{2033}\x{2036}\x{3003}\x{301D}\x{301E}]", Chr(34))
	s := RegExReplace(s, "[\x{00AD}\x{2010}\x{2011}\x{2012}\x{2013}\x{2014}\x{2212}\x{2015}]", "-")
	s := RegExReplace(s, "[\x{01C3}\x{2762}]", "!")
	s := RegExReplace(s, "[\x{266F}]", "#")
	s := RegExReplace(s, "[\x{066A}\x{2052}]", "%")
	s := RegExReplace(s, "[\x{066D}\x{204E}\x{2217}\x{2731}\x{00D7}]", "*")
	s := RegExReplace(s, "[\x{201A}\x{FE51}\x{FF64}\x{3001}]", ",")
	s := RegExReplace(s, "[\x{00F7}\x{0338}\x{2044}\x{2215}]", "/")
	s := RegExReplace(s, "[\x{0589}\x{05C3}\x{2236}]", ":")
	s := RegExReplace(s, "[\x{203D}]", "?")
	s := RegExReplace(s, "[\x{27E6}]", "[")
	s := RegExReplace(s, "[\x{20E5}\x{2216}]", "\")
	s := RegExReplace(s, "[\x{301B}]", "]")
	s := RegExReplace(s, "[\x{02C4}\x{02C6}\x{0302}\x{2038}\x{2303}]", "^")
	s := RegExReplace(s, "[\x{02CD}\x{0331}\x{0332}\x{2017}]", "_")
	s := RegExReplace(s, "[\x{02CB}\x{0300}\x{2035}]", "``")
	s := RegExReplace(s, "[\x{2983}]", "{")
	s := RegExReplace(s, "[\x{01C0}\x{05C0}\x{2223}\x{2758}]", "|")
	s := RegExReplace(s, "[\x{2016}]", "||")
	s := RegExReplace(s, "[\x{02DC}\x{0303}\x{2053}\x{223C}\x{301C}]", "~")
	s := RegExReplace(s, "[\x{2039}\x{2329}\x{27E8}\x{3008}]", "<")
	s := RegExReplace(s, "[\x{2264}\x{2266}]", "<=")
	s := RegExReplace(s, "[\x{203A}\x{232A}\x{27E9}\x{3009}]", ">")
	s := RegExReplace(s, "[\x{2265}\x{2267}]", ">=")
	s := RegExReplace(s, "[\x{200B}\x{2060}\x{FEFF}]", " ")
	s := StrReplace(s, Chr(0x2153), "1/3")
	s := StrReplace(s, Chr(0x2154), "2/3")
	s := StrReplace(s, Chr(0x2155), "1/5")
	s := StrReplace(s, Chr(0x2156), "2/5")
	s := StrReplace(s, Chr(0x2157), "3/5")
	s := StrReplace(s, Chr(0x2158), "4/5")
	s := StrReplace(s, Chr(0x2159), "1/6")
	s := StrReplace(s, Chr(0x215A), "5/6")
	s := StrReplace(s, Chr(0x215B), "1/8")
	s := StrReplace(s, Chr(0x215C), "3/8")
	s := StrReplace(s, Chr(0x215D), "5/8")
	s := StrReplace(s, Chr(0x215E), "7/8")
	s := StrReplace(s, Chr(0x2026), "...")
	; extras from RemoveChar (AutoHotkey.ahk) not covered by the table
	s := StrReplace(s, Chr(0x00A0), " ")
	s := StrReplace(s, Chr(0x2022), "-")
	s := StrReplace(s, Chr(0x00A9), "(C)")
	s := StrReplace(s, Chr(0x00AE), "(R)")
	s := StrReplace(s, Chr(0x2122), "TM")
	s := StrReplace(s, Chr(0x00BC), "1/4")
	s := StrReplace(s, Chr(0x00BD), "1/2")
	s := StrReplace(s, Chr(0x00BE), "3/4")
	return s
}
