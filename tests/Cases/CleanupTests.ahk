; Cleanup group: entity decoding, symbols-to-ASCII, strip HTML, whitespace tools.
Register_CleanupTests(t) {
	t.Add("cleanup: entities", Test_Cleanup_Entities)
	t.Add("cleanup: symbols to ascii", Test_Cleanup_Symbols)
	t.Add("cleanup: strip html", Test_Cleanup_StripHtml)
	t.Add("cleanup: whitespace, lines, trimlines", Test_Cleanup_Whitespace)
	t.Add("cleanup: remove extra spaces", Test_Cleanup_Spaces)
}

Test_Cleanup_Spaces(t) {
	ctx := Ctx_New()
	t.Eq("a b c", Transform_Apply("spaces", "a   b`t`tc", ctx))
	t.Eq(" x", Transform_Apply("spaces", "  x", ctx), "a leading run collapses like any other")
	t.Eq("a b`r`n`r`nc d", Transform_Apply("spaces", "a  b`r`n`r`nc   d", ctx), "line breaks untouched")
	t.Eq("a b", Transform_Apply("spaces", "a b", ctx), "single spaces untouched")
}

Test_Cleanup_Entities(t) {
	t.Eq("a & b < c", Html_DecodeEntities("a &amp; b &lt; c"))
	t.Eq("caf" Chr(0xE9), Html_DecodeEntities("caf&eacute;"))
	t.Eq("'" Chr(0x2019) Chr(0xA0) Chr(0x2014), Html_DecodeEntities("&#39;&#x2019;&nbsp;&mdash;"))
	t.Eq("&bogus; stays", Html_DecodeEntities("&bogus; stays"))
}

Test_Cleanup_Symbols(t) {
	q := Chr(34)
	t.Eq("it's " q "quoted" q " - and... 1/3 * 1/4 (C) TM", Symbols_ToAscii("it" Chr(0x2019) "s " Chr(0x201C) "quoted" Chr(0x201D) " " Chr(0x2014) " and" Chr(0x2026) " " Chr(0x2153) " " Chr(0xD7) " " Chr(0xBC) " " Chr(0xA9) " " Chr(0x2122)))
	t.Eq("a b", Symbols_ToAscii("a" Chr(0x200B) "b"), "zero-width space becomes a space, per the table")
	t.Eq(q "x" q, Symbols_ToAscii(Chr(0xAB) "x" Chr(0xBB)), "guillemets follow the table, not RemoveChar")
	t.Eq("caf" Chr(0xE9), Symbols_ToAscii("caf" Chr(0xE9)), "accented letters untouched")
}

Test_Cleanup_StripHtml(t) {
	ctx := Ctx_New()
	t.Eq("Hello & bye`n`nNext", Transform_Apply("striphtml", "<p>Hello &amp;   <b>bye</b></p><script>x()</script><!-- c --><p>Next</p>", ctx))
	t.Eq("a`r`nb", Transform_Apply("striphtml", "a<br/>b`r`n", ctx))
}

Test_Cleanup_Whitespace(t) {
	ctx := Ctx_New()
	t.Eq("a b c", Transform_Apply("whitespace", "  a `t b`r`n`nc ", ctx))
	t.Eq("a b c", Transform_Apply("lines", "a`r`nb`n  c", ctx))
	t.Eq("a`r`nb`tc`nd", Transform_Apply("trimlines", "  a  `r`n b`tc `n d`t", ctx), "leading and trailing spaces and tabs go; inner tabs and terminators stay")
}
