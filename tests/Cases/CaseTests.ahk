; Transform registry and the case group: upper, lower, sentence, capitalize, toggle.
Register_CaseTests(t) {
	t.Add("case: upper and lower", Test_Case_UpperLower)
	t.Add("case: sentence", Test_Case_Sentence)
	t.Add("case: capitalize and toggle", Test_Case_CapToggle)
	t.Add("case: registry", Test_Case_Registry)
	t.Add("case: each line keeps terminators", Test_Case_EachLine)
}

Test_Case_UpperLower(t) {
	ctx := Ctx_New()
	t.Eq("HELLO, WORLD", Transform_Apply("upper", "Hello, world", ctx))
	t.Eq("hello, world", Transform_Apply("lower", "Hello, WORLD", ctx))
}

Test_Case_Sentence(t) {
	ctx := Ctx_New()
	t.Eq("This is it. Really? Yes! Ok", Transform_Apply("sentence", "THIS IS it. really? yes! ok", ctx))
	t.Eq("First line`r`nSecond line", Transform_Apply("sentence", "FIRST LINE`r`nSECOND LINE", ctx))
	t.Eq("I am here", Transform_Apply("sentence", "I AM HERE", ctx))
	t.Eq("Yes i do", Transform_Apply("sentence", "YES I DO", ctx), "standalone i is not special")
}

Test_Case_CapToggle(t) {
	ctx := Ctx_New()
	t.Eq("Don't Stop-Me Now", Transform_Apply("capitalize", "don't stop-me now", ctx))
	t.Eq("hELLO wORLD", Transform_Apply("toggle", "Hello World", ctx))
}

Test_Case_Registry(t) {
	t.True(Transforms_Has("upper") && !Transforms_Has("bogus"))
	t.Throws(() => Transform_Apply("bogus", "x", Ctx_New()))
	t.Eq("UPPERCASE", Transforms_Get("upper")["label"])
	t.Eq("case", Transforms_Get("toggle")["group"])
	t.Eq("transform", Transforms_Get("upper")["kind"])
	t.Eq("x", Transforms_Get("spaces")["accel"])
	t.Eq("output", Transforms_Get("plain")["group"])
	t.Eq("hello", Transform_Apply("plain", "hello", Ctx_New()))
	t.Eq("plain", Transforms_Catalog()[Transforms_Catalog().Length]["id"], "plain is the last transform")
}

Test_Case_EachLine(t) {
	t.Eq("A`r`nB`nC`rD", Str_EachLine("a`r`nb`nc`rd", (line) => StrUpper(line)))
}
