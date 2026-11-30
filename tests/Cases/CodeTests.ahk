; Code group: word splitting, naming styles, slug, keystring parity.
Register_CodeTests(t) {
	t.Add("code: words split", Test_Code_Split)
	t.Add("code: naming styles", Test_Code_Styles)
	t.Add("code: slug", Test_Code_Slug)
	t.Add("code: keystring parity", Test_Code_KeyString)
}

Test_Code_Split(t) {
	w := Words_Split("XMLParser v2 hello_big-World")
	t.Eq("XML,Parser,v2,hello,big,World", StrJoin(w, ","))
}

Test_Code_Styles(t) {
	ctx := Ctx_New()
	t.Eq("helloBigWorld", Transform_Apply("camel", "Hello big World", ctx))
	t.Eq("HelloBigWorld", Transform_Apply("pascal", "hello big world", ctx))
	t.Eq("xml_parser_v2", Transform_Apply("snake", "XMLParser v2", ctx))
	t.Eq("hello-big-world", Transform_Apply("kebab", "Hello big World", ctx))
	t.Eq("HELLO_BIG_WORLD", Transform_Apply("constant", "hello big world", ctx))
	t.Eq("a_b`r`nc_d", Transform_Apply("snake", "A B`r`nC D", ctx), "per line")
}

Test_Code_Slug(t) {
	ctx := Ctx_New()
	t.Eq("cafe-del-mar", Transform_Apply("slug", "Caf" Chr(0xE9) " del Mar!", ctx))
	t.Eq("dont-stop", Transform_Apply("slug", "Don" Chr(0x2019) "t Stop", ctx))
	t.Eq("at-t", Transform_Apply("slug", "AT&T", ctx))
}

Test_Code_KeyString(t) {
	ctx := Ctx_New()
	t.Eq("Hello_Worlds_Cafe", Transform_Apply("keystring", "Hello, World's Caf" Chr(0xE9), ctx))
	t.Eq("World_s", Transform_Apply("keystring", "World" Chr(0x2019) "s", ctx), "curly apostrophe survives removal, becomes punctuation, then underscore")
	t.Eq("a_b_c", Transform_Apply("keystring", " <b>a</b>&nbsp;b &amp; c ", ctx))
	t.Eq("cafe_bar", Transform_Apply("keystring", "caf" Chr(0xE9) "-bar", ctx))
	t.Eq("e_x", Transform_Apply("keystring", "&eacute; x", ctx), "named entity decoded, then transliterated")
}
