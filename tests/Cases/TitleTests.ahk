; Smart title case: spec 8.2 examples, mixed-case preservation, boundaries.
Register_TitleTests(t) {
	t.Add("title: spec examples", Test_Title_Examples)
	t.Add("title: mixed case preserved", Test_Title_Mixed)
	t.Add("title: boundaries and lists", Test_Title_Boundaries)
}

Test_Title_Examples(t) {
	ctx := Ctx_New()
	t.Eq("The Best of Me (Live)", Transform_Apply("title", "THE BEST OF ME (LIVE)", ctx))
	t.Eq("Something to Live For", Transform_Apply("title", "SOMETHING TO LIVE FOR", ctx))
	t.Eq("Rock 'n' Roll All Nite", Transform_Apply("title", "ROCK 'N' ROLL ALL NITE", ctx))
	t.Eq("Hold On (feat. Jane Doe)", Transform_Apply("title", "HOLD ON (FEAT. JANE DOE)", ctx))
	t.Eq("Star Wars: Episode IV - A New Hope", Transform_Apply("title", "STAR WARS: EPISODE IV - A NEW HOPE", ctx))
	t.Eq("DJ Shadow - Live at the BBC", Transform_Apply("title", "DJ SHADOW - LIVE AT THE BBC", ctx))
	t.Eq("A Tale of Two Cities", Transform_Apply("title", "a tale of two cities", ctx))
}

Test_Title_Mixed(t) {
	ctx := Ctx_New()
	t.Eq("iPhone Tips from McCartney", Transform_Apply("title", "iPhone tips from McCartney", ctx))
	t.Eq("Sing-Along", Transform_Apply("title", "SING-ALONG", ctx))
	t.Eq("Don't Stop O'clock", Transform_Apply("title", "DON'T STOP O'CLOCK", ctx))
	t.Eq("'80s Hits", Transform_Apply("title", "'80S HITS", ctx))
}

Test_Title_Boundaries(t) {
	ctx := Ctx_New()
	t.Eq("Title: The Sequel", Transform_Apply("title", "TITLE: THE SEQUEL", ctx))
	t.Eq("Mix of Things", Transform_Apply("title", "MIX OF THINGS", ctx), "mix is not treated as a roman numeral")
	t.Eq("Line One`r`nThe Second", Transform_Apply("title", "LINE ONE`r`nTHE SECOND", ctx))
	t.Eq("", Transform_Apply("title", "", ctx))
}
