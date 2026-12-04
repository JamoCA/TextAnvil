; Catalog sweep: every transform against empty, whitespace-only, CRLF, large,
; and private-use input (plan Review Focus items 1 and 3).
Register_SweepTests(t) {
	t.Add("sweep: empty and whitespace input through every transform", Test_Sweep_Empty)
	t.Add("sweep: crlf preserved by every transform", Test_Sweep_Crlf)
	t.Add("sweep: 200 KB input under 3 seconds", Test_Sweep_Perf)
	t.Add("sweep: private-use input is a documented limitation", Test_Sweep_Pua)
}

Test_Sweep_Empty(t) {
	ctx := Ctx_New()
	for entry in Transforms_Catalog() {
		t.Eq(entry["id"] = "countlines" ? "0" : "", Transform_Run(entry["id"], "", ctx), entry["id"] " on empty")
		Transform_Run(entry["id"], "   `r`n ", ctx)
	}
}

Test_Sweep_Crlf(t) {
	ctx := Ctx_New()
	for entry in Transforms_Catalog() {
		; these collapse the text to one line or to a number, or can return nothing
		if (entry["id"] = "whitespace" || entry["id"] = "lines" || entry["id"] = "join" || entry["id"] = "surroundjoin" || entry["id"] = "countlines" || entry["id"] = "dupesonly")
			continue
		out := Transform_Run(entry["id"], "line one`r`nline two", ctx)
		t.True(InStr(out, "`r`n") > 0, entry["id"] " keeps CRLF")
	}
}

Test_Sweep_Perf(t) {
	ctx := Ctx_New()
	big := ""
	loop 4000
		big .= "The quick brown fox jumps over the lazy dog " Chr(0xE9) Chr(0x2019) "`r`n"
	for id in ["ascii", "pseudo", "title", "keystring"] {
		start := A_TickCount
		Transform_Run(id, big, ctx)
		t.True(A_TickCount - start < 3000, id " took " (A_TickCount - start) " ms")
	}
}

Test_Sweep_Pua(t) {
	ctx := Ctx_New()
	out := Transform_Run("upper", "a" Chr(0xE000) "b", ctx)
	t.True(StrLen(out) >= 2, "private-use input does not crash; exact output is unspecified")
}
