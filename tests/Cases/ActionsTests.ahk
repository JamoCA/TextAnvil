; Action catalog (typeout, count), the combined menu catalog, and word counting.
Register_ActionsTests(t) {
	t.Add("actions: catalog and menu catalog", Test_Actions_Catalog)
	t.Add("actions: count words", Test_Actions_Count)
}

Test_Actions_Catalog(t) {
	a := Actions_Catalog()
	t.Eq("typeout", a[1]["id"])
	t.Eq("action", a[1]["kind"])
	t.Eq("j", a[1]["accel"])
	t.Eq("output", a[1]["group"])
	t.Eq(1, a.Length, "typeout is the only action")
	t.True(!Menu_Has("count"), "count is gone from the catalog")
	t.True(Menu_Has("typeout") && Menu_Has("upper") && !Menu_Has("bogus"))
	t.True(!Transforms_Has("typeout"), "actions are not transforms")
	t.Throws(() => Transform_Run("typeout", "x", Ctx_New()))
	t.Throws(() => Menu_Get("bogus"))
	m := Menu_Catalog()
	t.Eq("typeout", m[m.Length]["id"])
	t.Eq(m.Length, Transforms_Catalog().Length + 1)
}

Test_Actions_Count(t) {
	c := Count_Text("Hello big  world")
	t.Eq(3, c["words"])
	t.Eq(16, c["chars"])
	t.Eq(13, c["charsNoSpaces"])
	c := Count_Text("")
	t.Eq(0, c["words"])
	t.Eq(0, c["chars"])
	t.Eq(0, c["charsNoSpaces"])
	c := Count_Text("a`r`nb" Chr(0x1F451))
	t.Eq(2, c["words"])
	t.Eq(5, c["chars"], "surrogate pair is one character, CR and LF are two")
	t.Eq(3, c["charsNoSpaces"])
	c := Count_Text("   `t ")
	t.Eq(0, c["words"])
	t.Eq(5, c["chars"])
	t.Eq(0, c["charsNoSpaces"])
}
