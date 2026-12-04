; List group: sorting, de-duplicating, filtering, counting, numbering, and
; joining or splitting on commas. Protection is off for every list transform.
Register_ListsTests(t) {
	t.Add("lists: sort, ignore case, descending, natural, reverse", Test_Lists_Sort)
	t.Add("lists: line breaks and trailing break preserved", Test_Lists_Eol)
	t.Add("lists: dedupe, dupes only, remove empty lines", Test_Lists_Filter)
	t.Add("lists: count lines, count each line, number lines", Test_Lists_Count)
	t.Add("lists: join and split on the default delimiter", Test_Lists_Commas)
	t.Add("lists: delimiter setting for join and split", Test_Lists_Delimiter)
	t.Add("lists: surround and surround-join", Test_Lists_Surround)
	t.Add("lists: wrap lines at column width", Test_Lists_HardWrap)
	t.Add("lists: shuffle is a seeded permutation", Test_Lists_Shuffle)
	t.Add("lists: no protection, so URLs compare as themselves", Test_Lists_NoProtect)
}

Test_Lists_Sort(t) {
	ctx := Ctx_New()
	t.Eq("A`nB`na`nb", Transform_Run("sort", "b`nA`na`nB", ctx), "capitals first, code point order")
	t.Eq("A`na`nb`nB", Transform_Run("sortnocase", "b`nA`na`nB", ctx), "case ignored, equal lines keep their order")
	t.Eq("C`nb`na", Transform_Run("sortdesc", "a`nC`nb", ctx))
	t.Eq("file1`nfile2`nfile10", Transform_Run("sortnat", "file10`nfile2`nfile1", ctx), "digit runs compare as numbers")
	t.Eq("c`nb`na", Transform_Run("reverse", "a`nb`nc", ctx))
	t.Eq("a", Transform_Run("sort", "a", ctx), "one line")
	t.Eq("a`n", Transform_Run("sort", "a`n", ctx), "trailing break kept, no blank line added")
	big := ""
	loop 500
		big .= SubStr("000" Mod(A_Index * 37, 500), -3) "`n"
	out := Transform_Run("sort", big, ctx)
	prev := ""
	for line in StrSplit(RTrim(out, "`n"), "`n") {
		t.True(StrCompare(prev, line, true) <= 0, "sorted order at " line)
		prev := line
	}
}

Test_Lists_Eol(t) {
	ctx := Ctx_New()
	t.Eq("a`r`nb", Transform_Run("sort", "b`r`na", ctx), "CRLF kept")
	t.Eq("a`nb", Transform_Run("sort", "b`na", ctx), "LF kept")
	t.Eq("a`rb", Transform_Run("sort", "b`ra", ctx), "CR kept")
	t.Eq("a`r`nb`r`n", Transform_Run("sort", "b`r`na`r`n", ctx), "trailing CRLF kept")
	t.Eq("b`na`n", Transform_Run("reverse", "a`nb`n", ctx))
	t.Eq("", Transform_Run("sort", "", ctx))
}

Test_Lists_Filter(t) {
	ctx := Ctx_New()
	t.Eq("a`nb`nA", Transform_Run("dedupe", "a`nb`na`nA", ctx), "exact match keeps the first of each")
	t.Eq("a`nb", Transform_Run("dedupenocase", "a`nb`na`nA", ctx), "case ignored, first spelling kept")
	t.Eq("a`nb", Transform_Run("dupesonly", "a`nb`na`nc`nb", ctx))
	t.Eq("", Transform_Run("dupesonly", "a`nb", ctx), "nothing duplicated")
	t.Eq("a`nb", Transform_Run("blanks", "a`n`n  `t`nb", ctx), "empty and whitespace-only lines go")
	t.Eq("a`r`nb`r`n", Transform_Run("blanks", "a`r`n`r`nb`r`n", ctx))
	t.Eq("x", Transform_Run("trimlines,dedupenocase", "x`n X `nx ", ctx), "chains with the cleanup group")
}

Test_Lists_Count(t) {
	ctx := Ctx_New()
	t.Eq("3", Transform_Run("countlines", "a`nb`nc`n", ctx), "a trailing break adds no line")
	t.Eq("3", Transform_Run("countlines", "a`r`nb`r`nc", ctx))
	t.Eq("1", Transform_Run("countlines", "a", ctx))
	t.Eq("0", Transform_Run("countlines", "", ctx))
	t.Eq("3`tb`n2`ta`n1`tc", Transform_Run("countdupes", "a`nb`nb`nc`nb`na", ctx), "most frequent first")
	t.Eq("1. x`n2. y", Transform_Run("numberlines", "x`ny", ctx))
	t.Eq("1. x`r`n2. `r`n3. y", Transform_Run("numberlines", "x`r`n`r`ny", ctx), "blank lines are numbered too")
}

Test_Lists_Commas(t) {
	ctx := Ctx_New()
	t.Eq("a, b, c", Transform_Run("join", "a`n`n b `nc`n", ctx), "default delimiter is a comma and a space; blank lines skipped, items trimmed")
	t.Eq("", Transform_Run("join", "", ctx))
	t.Eq("a`nb`nc`nd", Transform_Run("split", "a, b,,c`nd", ctx), "trimmed, empties dropped")
	t.Eq("a`r`nb`r`nc", Transform_Run("split", "a,b`r`nc", ctx), "CRLF kept")
	t.Eq("a, b", Transform_Run("join", Transform_Run("split", "a,b", ctx), ctx), "round trip")
}

; A context whose [Lists] section comes from ini text.
Lists_TestCtx(lists) {
	return Ctx_New(Config_Parse("[Lists]`n" lists), true)
}

Test_Lists_Delimiter(t) {
	pipe := Lists_TestCtx("Delimiter=\s|\s`n")
	t.Eq("a | b | c", Transform_Run("join", "a`nb`nc", pipe), "\s is a space")
	t.Eq("a`nb`nc", Transform_Run("split", "a | b|c", pipe), "split ignores the spaces around the delimiter")
	space := Lists_TestCtx("Delimiter=\s`n")
	t.Eq("a b c", Transform_Run("join", "a`nb`nc", space))
	t.Eq("a`nb`nc", Transform_Run("split", "a  b`tc", space), "a space delimiter splits at every run")
	semi := Lists_TestCtx("Delimiter=;`n")
	t.Eq("a;b", Transform_Run("join", "a`nb", semi))
	t.Eq("a`nb`nc", Transform_Run("split", "a;b;;c", semi))
	multi := Lists_TestCtx("Delimiter=||`n")
	t.Eq("a||b", Transform_Run("join", "a`nb", multi))
	t.Eq("a`nb|c", Transform_Run("split", "a||b|c", multi), "a two-character delimiter is matched whole")
	tab := Lists_TestCtx("Delimiter=\t`n")
	t.Eq("a`tb", Transform_Run("join", "a`nb", tab))
	t.Eq("a\b", Transform_Run("join", "a`nb", Lists_TestCtx("Delimiter=\\`n")), "\\ is a backslash")
	t.Eq("ab", Transform_Run("join", "a`nb", Lists_TestCtx("Delimiter=`n")), "an empty delimiter joins with nothing")
	t.Eq("a,b", Transform_Run("split", "a,b", Lists_TestCtx("Delimiter=`n")), "an empty delimiter splits nothing")
}

Test_Lists_Surround(t) {
	ctx := Ctx_New()
	q := Chr(34)
	t.Eq(q "a" q "`n`n" q "b" q, Transform_Run("surround", " a `n`nb", ctx), "quotes by default; blank lines stay blank; text trimmed")
	t.Eq(q "a" q ", " q "b" q, Transform_Run("surroundjoin", "a`n`nb`n", ctx))
	single := Lists_TestCtx("WrapWith='`n")
	t.Eq("'a','b'", Transform_Run("surroundjoin", "a`nb", Lists_TestCtx("WrapWith='`nDelimiter=,`n")))
	t.Eq("'a'`n'b'", Transform_Run("surround", "a`nb", single))
	paren := Lists_TestCtx("WrapWith=(`nWrapWithEnd=)`n")
	t.Eq("(a)`n(b)", Transform_Run("surround", "a`nb", paren), "different opening and closing text")
	t.Eq("(a) | (b)", Transform_Run("surroundjoin", "a`nb", Lists_TestCtx("WrapWith=(`nWrapWithEnd=)`nDelimiter=\s|\s`n")))
	t.Eq("a`nb", Transform_Run("surround", "a`nb", Lists_TestCtx("WrapWith=`n")), "an empty wrapper adds nothing")
	t.Eq("a`r`nb", Transform_Run("surround", "a`r`nb", Lists_TestCtx("WrapWith=`n")), "CRLF kept")
}

Test_Lists_HardWrap(t) {
	five := Lists_TestCtx("WrapWidth=10`n")
	t.Eq("short line", Transform_Run("hardwrap", "short line", five), "a line that fits is untouched")
	t.Eq("aaaa bbbb`ncccc dddd", Transform_Run("hardwrap", "aaaa bbbb cccc dddd", five))
	t.Eq("aaaa bbbb`r`ncccc`r`nx", Transform_Run("hardwrap", "aaaa bbbb cccc`r`nx", five), "greedy at exactly the width, CRLF kept")
	t.Eq("  aaaa`n  bbbb`n  cccc", Transform_Run("hardwrap", "  aaaa bbbb cccc", Lists_TestCtx("WrapWidth=8`n")), "indentation kept on every piece")
	t.Eq("a`nsupercalifragilistic`nb", Transform_Run("hardwrap", "a supercalifragilistic b", Lists_TestCtx("WrapWidth=5`n")), "a long word stays whole")
	t.Eq("aaaa bbbb`n`ncccc dddd eeee`nffff", Transform_Run("hardwrap", "aaaa bbbb`n`ncccc dddd eeee ffff", Lists_TestCtx("WrapWidth=14`n")), "lines are never joined, blank lines stay")
	bad := Transform_Run("hardwrap", Lists_Repeat("word ", 30), Lists_TestCtx("WrapWidth=oops`n"))
	for line in StrSplit(bad, "`n")
		t.True(StrLen(line) <= 72, "an invalid width falls back to 72")
}

Lists_Repeat(s, n) {
	out := ""
	loop n
		out .= s
	return Trim(out)
}

Test_Lists_Shuffle(t) {
	ctx := Ctx_New()
	ctx["seed"] := 42
	src := "a`nb`nc`nd`ne`nf`ng`nh"
	one := Transform_Run("shuffle", src, ctx)
	two := Transform_Run("shuffle", src, ctx)
	t.Eq(one, two, "the same seed gives the same order")
	t.Eq(src, Transform_Run("sort", one, ctx), "every line is still there once")
}

Test_Lists_NoProtect(t) {
	ctx := Ctx_New("", true)
	urls := "http://a.com/x`nhttp://a.com/x`nhttp://b.com"
	t.Eq("http://a.com/x`nhttp://b.com", Transform_Run("dedupe", urls, ctx), "identical URLs are duplicates")
	t.Eq("http://a.com/x`nhttp://b.com", Transform_Run("upper,dedupe", urls, ctx), "upper still protects the URLs, dedupe sees them as they are")
	t.Eq("FOO", Transform_Run("upper,dedupe", "foo`nFOO", ctx))
	for entry in Transforms_Catalog() {
		if (entry["group"] = "list" || entry["group"] = "align")
			t.True(!entry["protect"], entry["id"] " runs unprotected")
		else
			t.True(entry["protect"], entry["id"] " keeps protection")
	}
}
