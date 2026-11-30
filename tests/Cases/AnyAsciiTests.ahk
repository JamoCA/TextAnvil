; AnyAscii transliteration: README examples (as code points), edge cases,
; and the ascii transform (symbols map first, then AnyAscii).
Register_AnyAsciiTests(t) {
	t.Add("anyascii: readme examples", Test_AnyAscii_Examples)
	t.Add("anyascii: edge cases", Test_AnyAscii_Edges)
	t.Add("anyascii: ascii transform runs symbols first", Test_AnyAscii_Transform)
}

Test_AnyAscii_Examples(t) {
	AnyAscii_Init()
	t.Eq("Rene Francois Lacote", AnyAscii_Transliterate("Ren" Chr(0xE9) " Fran" Chr(0xE7) "ois Lac" Chr(0xF4) "te"))
	t.Eq("Blosse", AnyAscii_Transliterate("Bl" Chr(0xF6) Chr(0xDF) "e"))
	t.Eq("Feidippidis", AnyAscii_Transliterate(Chr(0x3A6) Chr(0x3B5) Chr(0x3B9) Chr(0x3B4) Chr(0x3B9) Chr(0x3C0) Chr(0x3C0) Chr(0x3AF) Chr(0x3B4) Chr(0x3B7) Chr(0x3C2)))
	t.Eq("ShenZhen", AnyAscii_Transliterate(Chr(0x6DF1) Chr(0x5733)))
	t.Eq("saitama", AnyAscii_Transliterate(Chr(0x3055) Chr(0x3044) Chr(0x305F) Chr(0x307E)))
	t.Eq(":crown:", AnyAscii_Transliterate(Chr(0x1F451)), "supplementary plane via surrogate pair")
}

Test_AnyAscii_Edges(t) {
	AnyAscii_Init()
	t.Eq("plain ASCII 123", AnyAscii_Transliterate("plain ASCII 123"))
	t.Eq("", AnyAscii_Transliterate(""))
	t.Eq("", AnyAscii_Lookup(0xF0000), "block at or above 0xF00 is empty")
	t.Eq(Chr(0xE000), AnyAscii_Transliterate(Chr(0xE000)), "private-use passes through")
}

Test_AnyAscii_Transform(t) {
	t.Eq("it's Rene", Transform_Apply("ascii", "it" Chr(0x2019) "s Ren" Chr(0xE9), Ctx_New()))
}
