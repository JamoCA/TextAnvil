; Theme palettes: the three named palettes and the Graphite fallback.
Register_ThemeTests(t) {
	t.Add("theme: palettes match the spec", Test_Theme_Palettes)
	t.Add("theme: unknown name falls back to graphite", Test_Theme_Fallback)
}

Test_Theme_Palettes(t) {
	g := Theme_Get("graphite")
	t.Eq("1F1F1F", g["bg"])
	t.Eq("7CC4FF", g["accent"])
	t.Eq("0B5CAD", g["sel"])
	t.Eq("FFFFFF", g["selfg"])
	t.Eq("2F2F2F", g["hover"])
	e := Theme_Get("Ember")
	t.Eq("221B17", e["bg"])
	t.Eq("FFA43D", e["accent"])
	t.Eq("A24B12", e["sel"])
	t.Eq("A08F7F", e["head"])
	p := Theme_Get("phosphor")
	t.Eq("0E0F1A", p["bg"])
	t.Eq("080D17", p["bar"])
	t.Eq("00FF78", p["accent"])
	t.Eq("00FF78", p["sel"])
	t.Eq("080D17", p["selfg"])
	t.Eq("00DBFF", p["head"])
	t.True(!g["fallback"] && !e["fallback"] && !p["fallback"])
	t.Eq("graphite,ember,phosphor", StrJoin(Theme_Names(), ","))
}

Test_Theme_Fallback(t) {
	x := Theme_Get("bogus")
	t.True(x["fallback"])
	t.Eq("graphite", x["name"])
	t.Eq("1F1F1F", x["bg"])
	t.True(Theme_Get("")["fallback"])
}
