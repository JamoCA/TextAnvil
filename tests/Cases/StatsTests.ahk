; Text statistics (spec 2026-10-26 section 4): the basic set the Stats
; column shows, sentence counting, the hidden whitespace warning, the large
; selection cap, and formatting.
Register_StatsTests(t) {
	t.Add("stats: basic counts", Test_Stats_Basic)
	t.Add("stats: sentences", Test_Stats_Sentences)
	t.Add("stats: hidden whitespace and warning", Test_Stats_Warning)
	t.Add("stats: large selection takes the one-pass path", Test_Stats_Large)
	t.Add("stats: odd input never throws", Test_Stats_OddInput)
	t.Add("stats: number format and column rows", Test_Stats_Format)
	t.Add("stats: words, paragraphs, syllables, flesch", Test_Stats_WordsEtc)
	t.Add("stats: full set", Test_Stats_Full)
	t.Add("stats: report lines", Test_Stats_Report)
}

Test_Stats_Basic(t) {
	s := Stats_Basic("Hello big  world")
	t.Eq(3, s["words"])
	t.Eq(16, s["characters"])
	t.Eq(13, s["charactersNoSpaces"])
	t.Eq(1, s["lines"])
	t.Eq(1, s["sentences"])
	t.Eq(0, s["nonAscii"])
	t.True(!s["large"])
	s := Stats_Basic("")
	t.Eq(0, s["words"])
	t.Eq(0, s["lines"])
	t.Eq(0, s["sentences"])
	s := Stats_Basic("a`r`nb`nc`rd")
	t.Eq(4, s["lines"], "CRLF, LF, and CR each count once")
	s := Stats_Basic("caf" Chr(0xE9) " " Chr(0x1F451) " x@y.org https://a.b/c")
	t.Eq(2, s["nonAscii"], "accented letter and the emoji; the pair counts once")
	t.Eq(1, s["urls"])
	t.Eq(1, s["emails"])
	t.Eq(28, s["characters"])
}

Test_Stats_Sentences(t) {
	t.Eq(3, Stats_Sentences("Hello world. How are you? Fine!"))
	t.Eq(1, Stats_Sentences("no terminator here"))
	t.Eq(0, Stats_Sentences(""))
	t.Eq(0, Stats_Sentences("   "))
	t.Eq(2, Stats_Sentences("e.g. this is one. Second"))
	t.Eq(1, Stats_Sentences("Wait... what"), "ellipsis before lowercase is not a break")
	t.Eq(2, Stats_Sentences("Visit https://example.com. Done"), "the URL's own periods never count")
	t.Eq(1, Stats_Sentences("Mail me at a.b@c.org"))
}

Test_Stats_Warning(t) {
	s := Stats_Basic("CA" Chr(0xA0) "TX" Chr(0x200B))
	t.Eq(2, s["hiddenWhitespaceCount"])
	t.Eq(5, s["charactersNoSpaces"], "NBSP excluded, ZWSP counted")
	t.Eq("! 2 unsafe whitespace", Stats_WarningText(s))
	t.Eq("", Stats_WarningText(Stats_Basic("clean text")))
}

Test_Stats_Large(t) {
	big := ""
	loop 20001
		big .= "abcdefghi "
	start := A_TickCount
	s := Stats_Basic(big)
	t.True(A_TickCount - start < 1000, "took " (A_TickCount - start) " ms")
	t.True(s["large"])
	t.Eq(20001, s["words"])
	t.Eq(200010, s["characters"])
	t.Eq(1, s["lines"])
	t.True(!s.Has("sentences") && !s.Has("hiddenWhitespaceCount"), "only the one-pass counts")
	t.Eq("large selection", Stats_WarningText(s))
	t.Eq("-", Stats_ColumnRows(s)[5][2], "missing values show a dash")
	small := SubStr(big, 1, 200000)
	t.True(!Stats_Basic(small)["large"], "the cap is inclusive")
}

Test_Stats_OddInput(t) {
	s := Stats_Basic("a" Chr(0xD83D) "b")
	t.Eq(3, s["characters"], "a lone surrogate is one character")
	s := Stats_Basic("x" Chr(1) "y")
	t.Eq(1, s["hiddenWhitespaceCount"])
	t.Eq(2, s["charactersNoSpaces"])
}

Test_Stats_Format(t) {
	t.Eq("1,284", Stats_Num(1284))
	t.Eq("999", Stats_Num(999))
	t.Eq("1,000,000", Stats_Num(1000000))
	t.Eq("0", Stats_Num(0))
	rows := Stats_ColumnRows(Stats_Basic("Hello big  world"))
	t.Eq(9, rows.Length)
	t.Eq("Words", rows[1][1])
	t.Eq("3", rows[1][2])
	t.Eq("Without spaces", rows[3][1])
	t.Eq("Emails", rows[9][1])
	t.Eq("Words: 3`nCharacters: 16`nWithout spaces: 13`nLines: 1`nSentences: 1`nNon-ASCII: 0`nHidden whitespace: 0`nURLs: 0`nEmails: 0", Stats_CopyText(Stats_Basic("Hello big  world")))
	t.True(InStr(Stats_CopyText(Stats_Basic("a" Chr(0xA0) "b")), "! 1 unsafe whitespace`nWords:") = 1, "warning line first")
}

Test_Stats_WordsEtc(t) {
	w := Stats_Words("The cat, the CAT! -- 'quoted' end.")
	t.Eq("The|cat|the|CAT|quoted|end", StrJoin(w, "|"))
	t.Eq(3, Stats_Paragraphs("a`n`nb`r`n`r`n  `r`nc"))
	t.Eq(1, Stats_Paragraphs("a`nb"))
	t.Eq(0, Stats_Paragraphs("  `n "))
	t.Eq(1, Stats_Syllables("the"))
	t.Eq(3, Stats_Syllables("beautiful"))
	t.Eq(1, Stats_Syllables("code"))
	t.Eq(1, Stats_Syllables("xyz"), "minimum one")
	f := Stats_Flesch(3, 2, 3)
	t.Eq(100.0, f["score"])
	t.Eq("very easy", f["label"])
	f := Stats_Flesch(100, 4, 180)
	t.Eq(29.2, f["score"])
	t.Eq("very difficult", f["label"])
	t.Eq("", Stats_Flesch(0, 0, 0)["label"])
	t.Eq("0:13", Stats_ReadingTime(13))
	t.Eq("2:00", Stats_ReadingTime(120))
	t.Eq("0:00", Stats_ReadingTime(0))
}

Test_Stats_Full(t) {
	s := Stats_Full("Hi there. Bye")
	t.Eq(3, s["words"])
	t.Eq(13, s["characters"])
	t.Eq(11, s["charactersNoSpaces"])
	t.Eq(13, s["bytesUtf8"])
	t.Eq(2, s["sentences"])
	t.Eq(1, s["paragraphs"])
	t.Eq(3, s["uniqueWords"])
	t.Eq(1, s["readingSeconds"])
	t.Eq(3.3, s["averageWordLength"])
	t.Eq(1.5, s["averageSentenceLength"])
	t.Eq("there", s["longestWord"])
	t.Eq(100.0, s["fleschScore"])
	t.Eq("very easy", s["fleschLabel"])
	t.Eq(0, s["hiddenWhitespace"].Length)
	t.Eq("words,characters,charactersNoSpaces,bytesUtf8,lines,sentences,paragraphs,uniqueWords,readingSeconds,averageWordLength,averageSentenceLength,longestWord,fleschScore,fleschLabel,urls,emails,numbers,nonAscii,htmlTags,hiddenWhitespaceCount,hiddenWhitespace", StrJoin(Stats_FullKeys(), ","), "the JSON key order")
	t.Eq(21, s.Count)
	for k in Stats_FullKeys()
		t.True(s.Has(k), "missing key " k)
	s := Stats_Full("Call 555-1234 or 1,200.50 <b>now</b> caf" Chr(0xE9) " CA" Chr(0xA0) "TX" Chr(0xA0))
	t.Eq(3, s["numbers"])
	t.Eq(2, s["htmlTags"])
	t.Eq(3, s["nonAscii"])
	t.Eq(2, s["hiddenWhitespaceCount"])
	t.Eq(1, s["hiddenWhitespace"].Length)
	h := s["hiddenWhitespace"][1]
	t.Eq("U+00A0", h["codePoint"])
	t.Eq("NBSP", h["code"])
	t.Eq(2, h["count"])
	t.Eq(1, h["tier"])
	t.True(InStr(h["context"], "CA<NBSP>TX") > 0, h["context"])
	t.Eq(0, Stats_Full("")["sentences"])
	t.Eq("", Stats_Full("")["longestWord"])
}

Test_Stats_Report(t) {
	s := Stats_Full("Hi there. Bye")
	rows := Stats_Report(s)
	t.Eq(19, rows.Length)
	t.Eq("Reading time at 230 wpm", rows[9][1])
	t.Eq("0:01", rows[9][2])
	t.Eq("1.5 words", rows[11][2])
	t.Eq("100.0 (very easy)", rows[13][2])
	t.Eq("Hidden whitespace", rows[19][1])
	t.True(InStr(Stats_ReportText(s), "Words: 3`nCharacters: 13`nCharacters without spaces: 11`nBytes as UTF-8: 13`nLines: 1`n") = 1)
	t.True(InStr(Stats_ReportTable(s), "Words`t3`nCharacters`t13`n") = 1)
	s := Stats_Full("CA" Chr(0xA0) "TX" Chr(0x200B))
	rows := Stats_Report(s)
	t.Eq(21, rows.Length)
	t.Eq("U+00A0 no-break space (NBSP)", rows[20][1])
	t.Eq("1 (trimmed by some)", rows[20][2])
	t.Eq("1 (trimmed nowhere)", rows[21][2])
}
