; Protection tokenizer and the chained Transform_Run pipeline.
Register_ProtectTests(t) {
	t.Add("protect: urls and emails survive upper", Test_Protect_Basic)
	t.Add("protect: guid, handle, hashtag, trailing punctuation", Test_Protect_Kinds)
	t.Add("protect: off when ctx says so", Test_Protect_Off)
	t.Add("protect: chaining", Test_Protect_Chain)
}

Test_Protect_Basic(t) {
	ctx := Ctx_New()
	t.Eq("SEE https://Example.com/Path?a=B AND MAIL Jane.Doe@example.org NOW", Transform_Run("upper", "see https://Example.com/Path?a=B and mail Jane.Doe@example.org now", ctx))
	t.Eq("Email Me at JANE@EXAMPLE.COM Today", Transform_Run("title", "email me at JANE@EXAMPLE.COM today", ctx))
	t.Eq("go to www.example.com/x", Transform_Run("lower", "GO TO www.example.com/x", ctx))
}

Test_Protect_Kinds(t) {
	ctx := Ctx_New()
	t.Eq("ID 3F2504E0-4F89-11D3-9A0C-0305E82C3301 FOR @jamoca AND #cfml (SEE https://a.b/c).", Transform_Run("upper", "id 3F2504E0-4F89-11D3-9A0C-0305E82C3301 for @jamoca and #cfml (see https://a.b/c).", ctx))
	t.Eq("visit_https://a.b/c_now", Transform_Run("snake", "Visit https://a.b/c now", ctx), "placeholder survives the code splitter and the url comes back verbatim")
	t.Eq("Visit_https://a.b/c_now", Transform_Run("keystring", "Visit https://a.b/c now", ctx))
	t.Eq("x" Chr(0x200B) "y https://a.b/c", Transform_Run("zerowidth", "xy https://a.b/c", ctx))
	t.Eq("https://a.b/c", Transform_Run("ascii", "https://a.b/c", ctx), "input that is only a url")
}

Test_Protect_Off(t) {
	ctx := Ctx_New(, false)
	t.Eq("JANE@EXAMPLE.ORG", Transform_Run("upper", "jane@example.org", ctx))
}

Test_Protect_Chain(t) {
	ctx := Ctx_New()
	t.Eq("Hello & Goodbye", Transform_Run("striphtml,title", "<p>HELLO &amp; GOODBYE</p>", ctx))
	t.Throws(() => Transform_Run("upper,bogus", "x", ctx))
}
