; Help pages (spec 2026-10-26 section 8): loading and substitution, the
; four-item markup, RTF generation, and coverage of every catalog item.
Register_HelpTests(t) {
	t.Add("help: pages load and substitute", Test_Help_Pages)
	t.Add("help: markup parse", Test_Help_Parse)
	t.Add("help: rtf", Test_Help_Rtf)
	t.Add("help: every catalog item has a help entry", Test_Help_Coverage)
	t.Add("help: pages are ascii", Test_Help_Ascii)
	t.Add("help: heading offsets in the rendered text", Test_Help_Offsets)
}

Test_Help_Pages(t) {
	cfg := Config_Defaults()
	q := Help_Substitute(Help_PageText("quickstart"), cfg)
	t.True(InStr(q, "Ctrl + Shift + E") > 0 && !InStr(q, "[["), q)
	cfg["Hotkeys"]["Menu"] := ""
	t.True(InStr(Help_Substitute(Help_PageText("quickstart"), cfg), "none") > 0, "disabled hotkey reads none")
	a := Help_Substitute(Help_PageText("about"), cfg)
	t.True(InStr(a, "TextAnvil " TA_VERSION) > 0 && InStr(a, TA_COPYRIGHT) > 0 && InStr(a, TA_URL) > 0)
	t.True(InStr(Help_PageText("license"), "MIT License") = 1)
	t.Eq("https://github.com/JamoCA/TextAnvil/", TA_URL)
	t.Eq("https://www.mycfml.com/TextAnvil/", TA_SITE)
	t.True(InStr(a, TA_SITE) > 0 && InStr(a, "[[Site]]") = 0, "the about page names the web site")
	t.Eq("Copyright (c) 2026 James Moberg", TA_COPYRIGHT)
}

Test_Help_Parse(t) {
	b := Help_Parse("# Title`npara one`nstill one`n`n## Sub`n- a bullet`n- another`n---`nlast")
	t.Eq(7, b.Length)
	t.Eq("heading", b[1]["kind"])
	t.Eq("Title", b[1]["text"])
	t.Eq("para", b[2]["kind"])
	t.Eq("para one still one", b[2]["text"])
	t.Eq("sub", b[3]["kind"])
	t.Eq("bullet", b[4]["kind"])
	t.Eq("a bullet", b[4]["text"])
	t.Eq("rule", b[6]["kind"])
	t.Eq("last", b[7]["text"])
	t.Eq("Title|Sub", StrJoin(Help_Headings(b), "|"), "subheadings are listed too")
}

Test_Help_Rtf(t) {
	rtf := Help_Rtf(Help_Parse("# T`nbody {x}\y`n- b"))
	t.True(InStr(rtf, "{\rtf1\ansi") = 1)
	t.True(InStr(rtf, "\b\fs24 T\b0\fs18\par") > 0, rtf)
	t.True(InStr(rtf, "body \{x\}\\y\par") > 0, "braces and backslashes escaped")
	t.True(InStr(rtf, "\bullet\tab b\par") > 0)
	t.Eq("}", SubStr(rtf, -1))
	Loop Parse rtf
		if (Ord(A_LoopField) > 127)
			t.Fail("non-ascii in rtf")
}

Test_Help_Coverage(t) {
	ids := Help_CatalogIds(Help_PageText("help"))
	for entry in Menu_Catalog()
		t.True(ids.Has(entry["id"]), "help entry missing for " entry["id"])
	t.True(ids.Has("copystats") && ids.Has("morestats"))
	t.True(!ids.Has("count"), "count is gone")
}

Test_Help_Ascii(t) {
	for name in ["quickstart", "help", "about"] {
		Loop Parse Help_PageText(name)
			if (Ord(A_LoopField) > 127)
				t.Fail("non-ascii in " name)
	}
}

Test_Help_Offsets(t) {
	; the RichEdit text is each block followed by one paragraph break; a
	; bullet adds the bullet character and a tab; a rule is a break alone
	b := Help_Parse("# Title`npara`n- b`n---`n## Sub`nlast")
	o := Help_HeadingOffsets(b)
	t.Eq(2, o.Length)
	t.Eq("Title", o[1][1])
	t.Eq(0, o[1][2])
	t.Eq("Sub", o[2][1])
	t.Eq(16, o[2][2], "Title(5)+1, para(4)+1, bullet 2+1+1, rule 1")
	t.Eq(25, Help_TextLength(b), "Sub(3)+1 and last(4)+1 after the offset")
	o := Help_HeadingOffsets(Help_Parse(Help_PageText("help")))
	seen := Map()
	for pair in o
		seen[pair[1]] := pair[2]
	t.True(seen.Has("Type it out") && seen["Type it out"] > seen["Pinned mode"], "headings in page order")
}
