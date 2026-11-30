; Special group: pseudolocalize, one-letter pseudolocalize, de-pseudolocalize,
; zero-width tools, and the seedable RNG.
Register_PseudoTests(t) {
	t.Add("pseudo: deterministic first variant", Test_Pseudo_First)
	t.Add("pseudo: skip list", Test_Pseudo_Skip)
	t.Add("pseudo: one letter is seeded and reversible", Test_Pseudo_OneLetter)
	t.Add("pseudo: zero width", Test_Pseudo_ZeroWidth)
	t.Add("pseudo: zero width between non-ASCII letters", Test_Pseudo_ZeroWidthNonAscii)
	t.Add("pseudo: rng is reproducible", Test_Pseudo_Rng)
}

Test_Pseudo_First(t) {
	ctx := Ctx_New()
	out := Transform_Apply("pseudo", "Abc", ctx)
	t.Eq(Chr(192) Chr(384) Chr(263), out)
	t.Eq("Abc", Transform_Apply("depseudo", out, ctx))
}

Test_Pseudo_Skip(t) {
	ctx := Ctx_New()
	t.Eq(Chr(192) " {name} <b>x</b> &amp; " Chr(384), Transform_Apply("pseudo", "A {name} <b>x</b> &amp; b", ctx))
	t.Eq("123 !?", Transform_Apply("pseudo", "123 !?", ctx))
}

Test_Pseudo_OneLetter(t) {
	ctx := Ctx_New()
	ctx["seed"] := 42
	out := Transform_Apply("pseudo1", "hello world x", ctx)
	t.True(out != "hello world x" && StrLen(out) = 13)
	t.Eq("hello world x", Transform_Apply("depseudo", out, ctx))
	t.Eq(out, Transform_Apply("pseudo1", "hello world x", ctx), "same seed, same output")
}

Test_Pseudo_ZeroWidth(t) {
	ctx := Ctx_New()
	t.Eq("a" Chr(0x200B) "b" Chr(0x200B) "1 c", Transform_Apply("zerowidth", "ab1 c", ctx))
	t.Eq("ab1 c", Transform_Apply("stripzerowidth", "a" Chr(0x200B) "b" Chr(0x200D) "1" Chr(0xFEFF) " c", ctx))
}

Test_Pseudo_ZeroWidthNonAscii(t) {
	ctx := Ctx_New()
	; pseudolocalized (accented) letters and digits count as letters; a space does not
	word := Chr(0x0167) Chr(0x0115) Chr(0x1E8D) Chr(0x0163)
	t.Eq(Chr(0x0167) Chr(0x200B) Chr(0x0115) Chr(0x200B) Chr(0x1E8D) Chr(0x200B) Chr(0x0163), Transform_Apply("zerowidth", word, ctx))
	t.Eq(Chr(0x00E9) Chr(0x200B) "1 " Chr(0x00FC), Transform_Apply("zerowidth", Chr(0x00E9) "1 " Chr(0x00FC), ctx))
	; never between a base letter and its combining mark
	t.Eq("e" Chr(0x0301) Chr(0x200B) "x", Transform_Apply("zerowidth", "e" Chr(0x0301) "x", ctx))
}

Test_Pseudo_Rng(t) {
	a := Rng(7)
	b := Rng(7)
	t.Eq(a.Next(1, 1000) "," a.Next(1, 1000), b.Next(1, 1000) "," b.Next(1, 1000))
}
