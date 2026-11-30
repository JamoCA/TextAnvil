; Hidden whitespace: the character table, the scan that lists offenders, and
; the context snippet (spec 2026-10-26 section 5).
Register_SpacesTests(t) {
	t.Add("spaces: table tiers and lookup", Test_Spaces_Table)
	t.Add("spaces: scan lists offenders in order of first appearance", Test_Spaces_Scan)
	t.Add("spaces: context snippet", Test_Spaces_Context)
	t.Add("spaces: fixspaces transform", Test_Spaces_Fix)
	t.Add("spaces: fixspaces keeps protected tokens intact", Test_Spaces_FixProtect)
	t.Add("spaces: embedded NUL and lone surrogates", Test_Spaces_Nul)
}

Test_Spaces_Table(t) {
	t.Eq(65, Spaces_Table().Length)
	t.Eq(0, Spaces_Tier(0x20))
	t.Eq(0, Spaces_Tier(0x0A))
	t.Eq(1, Spaces_Tier(0xA0))
	t.Eq(1, Spaces_Tier(0x85))
	t.Eq(1, Spaces_Tier(0x1F))
	t.Eq(2, Spaces_Tier(0x200B))
	t.Eq(2, Spaces_Tier(0xFF10))
	t.Eq(2, Spaces_Tier(0x180E))
	t.Eq(-1, Spaces_Tier(0x41))
	t.Eq("U+00A0", Spaces_CodePoint(0xA0))
	t.Eq("U+FEFF", Spaces_CodePoint(0xFEFF))
	t.Eq("U+1680", Spaces_CodePoint(0x1680))
}

Test_Spaces_Scan(t) {
	text := "CA" Chr(0xA0) "TX" Chr(0xA0) "x" Chr(0x200B) "y"
	hits := Spaces_Scan(text)
	t.Eq(2, hits.Length)
	t.Eq("NBSP", hits[1]["code"])
	t.Eq(2, hits[1]["count"])
	t.Eq(3, hits[1]["firstPos"])
	t.Eq(1, hits[1]["tier"])
	t.Eq("no-break space", hits[1]["name"])
	t.Eq("ZWSP", hits[2]["code"])
	t.Eq(1, hits[2]["count"])
	t.Eq(8, hits[2]["firstPos"])
	t.Eq(0, Spaces_Scan("plain text`r`n`twith tabs").Length, "tier 0 is never listed")
	t.Eq(0, Spaces_Scan("").Length)
	hits := Spaces_Scan(Chr(0x1F451) Chr(0x3000))
	t.Eq(2, hits[1]["firstPos"], "a surrogate pair is one position")
}

Test_Spaces_Context(t) {
	text := "Austin, CA" Chr(0xA0) "78701"
	t.Eq('n, CA<NBSP>78701', Spaces_Context(text, 11))
	t.Eq('ab<NBSP>', Spaces_Context("ab" Chr(0xA0), 3))
	t.Eq('x<LF>y<ZWSP>z<CR>', Spaces_Context("x`ny" Chr(0x200B) "z`r", 4))
	t.Eq('CA<NBSP>TX<NBSP>', Spaces_Context("CA" Chr(0xA0) "TX" Chr(0xA0), 3), "other offenders in the window show as codes too")
}

Test_Spaces_Fix(t) {
	ctx := Ctx_New()
	t.Eq("CA TX", TF_fixspaces("CA" Chr(0xA0) "TX", ctx))
	t.Eq("a b c", TF_fixspaces("a" Chr(0x2003) "b" Chr(0x85) "c", ctx), "em space and NEL become spaces")
	t.Eq("ab", TF_fixspaces("a" Chr(0x200B) Chr(0x200D) Chr(0xFEFF) Chr(0x180E) "b", ctx), "Cf set and MVS removed")
	t.Eq("a b", TF_fixspaces("a" Chr(0x2423) "b", ctx), "open box becomes a space")
	t.Eq("1 0", TF_fixspaces("1 " Chr(0xFF10), ctx), "fullwidth zero becomes ASCII zero")
	t.Eq("ab", TF_fixspaces("a" Chr(7) Chr(0x1B) "b", ctx), "C0 controls removed")
	t.Eq("a`t`r`n  b", TF_fixspaces("a`t`r`n  b", ctx), "tab, CR, LF, and runs of spaces untouched")
	t.Eq("", TF_fixspaces("", ctx))
	entry := Transforms_Get("fixspaces")
	t.Eq("Fix hidden whitespace", entry["label"])
	t.Eq("cleanup", entry["group"])
	t.Eq("f", entry["accel"])
	ids := ""
	for e in Transforms_Catalog()
		ids .= e["id"] ","
	t.True(InStr(ids, "spaces,fixspaces,lines,"), "placed after spaces: " ids)
	items := Config_MenuItems(Config_Defaults())
	found := false
	for i, id in items {
		if (id = "fixspaces" && items[i - 1] = "spaces")
			found := true
	}
	t.True(found, "default Items lists fixspaces after spaces")
}

Test_Spaces_FixProtect(t) {
	ctx := Ctx_New(, true)
	t.Eq("mail a@b.com now", Transform_Run("fixspaces", "mail" Chr(0xA0) "a@b.com" Chr(0xA0) "now", ctx))
	t.Eq("see https://example.com/x", Transform_Run("fixspaces", "see" Chr(0x2009) "https://example.com/x", ctx))
}

Test_Spaces_Nul(t) {
	ctx := Ctx_New()
	t.Eq("ab", TF_fixspaces("a" Chr(0) "b", ctx), "a NUL is removed and the text after it survives")
	hits := Spaces_Scan("a" Chr(0) "b" Chr(0xA0))
	t.Eq(2, hits.Length)
	t.Eq("NUL", hits[1]["code"])
	t.Eq(4, hits[2]["firstPos"])
	s := Stats_Basic("a" Chr(0) "b")
	t.Eq(3, s["characters"])
	t.Eq(1, s["hiddenWhitespaceCount"])
	s := Stats_Basic("a" Chr(0xDC00) "b")
	t.Eq(3, s["characters"], "a lone low surrogate is one character")
	t.Eq(2, Stats_Basic("a" Chr(0x1F451))["characters"], "a real pair still counts once")
}
