; Text statistics (spec 2026-10-26 section 4). Pure functions on a string,
; returning Maps, shared by the Stats column, the More stats window, and
; the --stats switch. Nothing here touches a window or the clipboard.

; Above this many UTF-16 units the basic set is reduced to words,
; characters, and lines, computed in one pass with no regex, so the menu
; never waits on a huge selection.
Stats_LargeCap() {
	return 200000
}

; The basic set: words, characters, lines, large (always), plus
; charactersNoSpaces, sentences, nonAscii, hiddenWhitespaceCount, urls,
; emails when the text is within the cap (or when uncapped is true).
Stats_Basic(text, uncapped := false) {
	s := Map()
	large := !uncapped && StrLen(text) > Stats_LargeCap()
	chars := 0
	noSpaces := 0
	nonAscii := 0
	hidden := 0
	lines := 0
	prevCr := false
	prevHigh := false
	; by index, not Loop Parse, so an embedded NUL does not end the count;
	; a low surrogate is skipped only when it completes a pair
	Loop StrLen(text) {
		code := Ord(SubStr(text, A_Index, 1))
		if (code >= 0xDC00 && code <= 0xDFFF && prevHigh) {
			prevHigh := false
			continue
		}
		prevHigh := (code >= 0xD800 && code <= 0xDBFF)
		chars += 1
		if (code = 13) {
			lines += 1
			prevCr := true
			continue
		}
		if (code = 10) {
			if (!prevCr)
				lines += 1
			prevCr := false
			continue
		}
		prevCr := false
		if (large)
			continue
		if (code > 0x7F)
			nonAscii += 1
		tier := Spaces_Tier(code)
		if (tier >= 1)
			hidden += 1
		if (tier = 0 || tier = 1)
			continue
		noSpaces += 1
	}
	s["words"] := Stats_Words_Count(text)
	s["characters"] := chars
	s["lines"] := chars ? lines + 1 : 0
	s["large"] := large
	if (large)
		return s
	s["charactersNoSpaces"] := noSpaces
	s["sentences"] := Stats_Sentences(text)
	s["nonAscii"] := nonAscii
	s["hiddenWhitespaceCount"] := hidden
	s["urls"] := Stats_CountPattern(text, Protect_Pattern("url"))
	s["emails"] := Stats_CountPattern(text, Protect_Pattern("email"))
	return s
}

; Runs of non-whitespace, as Count_Text counts them.
Stats_Words_Count(text) {
	words := 0
	pos := 1
	while (pos := RegExMatch(text, "\S+", &m, pos)) {
		words += 1
		pos += m.Len[0]
	}
	return words
}

; Matches of a Protect pattern Map (regex plus prevNot), the same rule
; Protect_Tokenize applies.
Stats_CountPattern(text, pattern) {
	n := 0
	pos := 1
	while (RegExMatch(text, pattern["regex"], &m, pos)) {
		if (!(pattern["prevNot"] != "" && m.Pos > 1 && InStr(pattern["prevNot"], SubStr(text, m.Pos - 1, 1), true)))
			n += 1
		pos := m.Pos + Max(1, m.Len)
	}
	return n
}

Stats_CountRegex(text, regex) {
	n := 0
	pos := 1
	while (RegExMatch(text, regex, &m, pos)) {
		n += 1
		pos := m.Pos + Max(1, m.Len)
	}
	return n
}

; A terminator is . ! or ? followed by whitespace or the end; a period
; followed by whitespace and a lowercase letter is an abbreviation and does
; not count. URLs and emails are protected first so their periods never
; count. Words after the last terminator count as one more sentence.
Stats_Sentences(text) {
	if (!RegExMatch(text, "\S"))
		return 0
	tk := Protect_Tokenize(text)
	s := tk["text"]
	n := 0
	pos := 1
	while (pos := RegExMatch(s, "[!?]+(?=\s|$)", &m, pos)) {
		n += 1
		pos += m.Len[0]
	}
	pos := 1
	while (pos := RegExMatch(s, "\.+(?=\s|$)(?!\s*\p{Ll})", &m, pos)) {
		n += 1
		pos += m.Len[0]
	}
	if (!RegExMatch(s, "[.!?]\s*$"))
		n += 1
	return n
}

; Thousands separators: 1284 -> "1,284".
Stats_Num(n) {
	return RegExReplace(String(n), "(\d)(?=(\d{3})+$)", "$1,")
}

; The nine column rows as [label, valueText]; a value the large path did
; not compute shows as "-".
Stats_ColumnRows(s) {
	rows := []
	for pair in [["Words", "words"], ["Characters", "characters"], ["Without spaces", "charactersNoSpaces"], ["Lines", "lines"], ["Sentences", "sentences"], ["Non-ASCII", "nonAscii"], ["Hidden whitespace", "hiddenWhitespaceCount"], ["URLs", "urls"], ["Emails", "emails"]]
		rows.Push([pair[1], s.Has(pair[2]) ? Stats_Num(s[pair[2]]) : "-"])
	return rows
}

; The warning slot: the unsafe-whitespace warning, else "large selection",
; else empty.
Stats_WarningText(s) {
	if (s.Has("hiddenWhitespaceCount") && s["hiddenWhitespaceCount"] > 0)
		return "! " Stats_Num(s["hiddenWhitespaceCount"]) " unsafe whitespace"
	if (s["large"])
		return "large selection"
	return ""
}

; What "Copy stats" puts on the clipboard: the warning line when present,
; then "Label: value" lines, LF separated, no trailing newline.
Stats_CopyText(s) {
	lines := []
	warn := Stats_WarningText(s)
	if (warn != "" && SubStr(warn, 1, 1) = "!")
		lines.Push(warn)
	for row in Stats_ColumnRows(s)
		lines.Push(row[1] ": " row[2])
	return StrJoin(lines, "`n")
}

; ---------------------------------------------------------------- full set

; The 21 keys of the full set in output order. Every consumer iterates this
; Array; an AutoHotkey Map enumerates in sorted key order, not insertion.
Stats_FullKeys() {
	return ["words", "characters", "charactersNoSpaces", "bytesUtf8", "lines", "sentences", "paragraphs", "uniqueWords", "readingSeconds", "averageWordLength", "averageSentenceLength", "longestWord", "fleschScore", "fleschLabel", "urls", "emails", "numbers", "nonAscii", "htmlTags", "hiddenWhitespaceCount", "hiddenWhitespace"]
}

; Everything the More stats window and --stats show. Always the full
; computation, whatever the size.
Stats_Full(text) {
	b := Stats_Basic(text, true)
	words := Stats_Words(text)
	s := Map()
	s["words"] := b["words"]
	s["characters"] := b["characters"]
	s["charactersNoSpaces"] := b["charactersNoSpaces"]
	s["bytesUtf8"] := StrPut(text, "UTF-8") - 1
	s["lines"] := b["lines"]
	s["sentences"] := b["sentences"]
	s["paragraphs"] := Stats_Paragraphs(text)
	unique := Map()
	unique.CaseSense := "Off"
	totalLen := 0
	longest := ""
	syllables := 0
	for w in words {
		unique[w] := true
		totalLen += StrLen(w)
		if (StrLen(w) > StrLen(longest))
			longest := w
		syllables += Stats_Syllables(w)
	}
	s["uniqueWords"] := unique.Count
	s["readingSeconds"] := Round(s["words"] / 230 * 60)
	; Round with decimals yields a numeric string; Float() keeps the JSON a number
	s["averageWordLength"] := words.Length ? Float(Round(totalLen / words.Length, 1)) : 0.0
	s["averageSentenceLength"] := s["sentences"] ? Float(Round(s["words"] / s["sentences"], 1)) : 0.0
	s["longestWord"] := longest
	f := Stats_Flesch(s["words"], s["sentences"], syllables)
	s["fleschScore"] := f["score"]
	s["fleschLabel"] := f["label"]
	s["urls"] := b["urls"]
	s["emails"] := b["emails"]
	s["numbers"] := Stats_CountRegex(text, "-?\d[\d,]*(\.\d+)?")
	s["nonAscii"] := b["nonAscii"]
	s["htmlTags"] := Stats_CountRegex(text, "<[A-Za-z/!][^>]*>")
	s["hiddenWhitespaceCount"] := b["hiddenWhitespaceCount"]
	hidden := []
	for hit in Spaces_Scan(text)
		hidden.Push(Map("codePoint", Spaces_CodePoint(hit["cp"]), "code", hit["code"], "name", hit["name"], "tier", hit["tier"], "count", hit["count"], "firstPos", hit["firstPos"], "context", Spaces_Context(text, hit["firstPos"])))
	s["hiddenWhitespace"] := hidden
	return s
}

; Words with leading and trailing non-letter, non-digit characters
; stripped; empties dropped.
Stats_Words(text) {
	out := []
	pos := 1
	while (pos := RegExMatch(text, "\S+", &m, pos)) {
		w := RegExReplace(m[0], "^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$", "")
		if (w != "")
			out.Push(w)
		pos += m.Len[0]
	}
	return out
}

; Blocks containing a non-space character, separated by one or more blank
; lines.
Stats_Paragraphs(text) {
	n := 0
	for block in StrSplit(RegExReplace(text, "\R[ \t]*(\R[ \t]*)+", "`n`n"), "`n`n") {
		if (RegExMatch(block, "\S"))
			n += 1
	}
	return n
}

; Vowel groups after dropping one trailing e; at least one.
Stats_Syllables(word) {
	w := RegExReplace(StrLower(word), "e$", "")
	n := 0
	pos := 1
	while (pos := RegExMatch(w, "[aeiouy]+", &m, pos)) {
		n += 1
		pos += m.Len[0]
	}
	return Max(1, n)
}

; Flesch reading ease, clamped to 0..100, one decimal, with the label bands
; from the TextStatsAnalyzer example.
Stats_Flesch(words, sentences, syllables) {
	if (!words || !sentences)
		return Map("score", 0.0, "label", "")
	score := 206.835 - 1.015 * (words / sentences) - 84.6 * (syllables / words)
	score := Float(Round(Min(100, Max(0, score)), 1))
	label := score >= 90 ? "very easy"
		: score >= 80 ? "easy"
		: score >= 70 ? "fairly easy"
		: score >= 60 ? "standard"
		: score >= 50 ? "fairly difficult"
		: score >= 30 ? "difficult"
		: "very difficult"
	return Map("score", score, "label", label)
}

; Seconds as m:ss.
Stats_ReadingTime(seconds) {
	return (seconds // 60) ":" Format("{:02}", Mod(seconds, 60))
}

; The More stats rows as [label, valueText]: nineteen fixed rows, then one
; per hidden whitespace offender.
Stats_Report(s) {
	rows := []
	rows.Push(["Words", Stats_Num(s["words"])])
	rows.Push(["Characters", Stats_Num(s["characters"])])
	rows.Push(["Characters without spaces", Stats_Num(s["charactersNoSpaces"])])
	rows.Push(["Bytes as UTF-8", Stats_Num(s["bytesUtf8"])])
	rows.Push(["Lines", Stats_Num(s["lines"])])
	rows.Push(["Sentences", Stats_Num(s["sentences"])])
	rows.Push(["Paragraphs", Stats_Num(s["paragraphs"])])
	rows.Push(["Unique words", Stats_Num(s["uniqueWords"])])
	rows.Push(["Reading time at 230 wpm", Stats_ReadingTime(s["readingSeconds"])])
	rows.Push(["Average word length", Format("{:.1f}", s["averageWordLength"])])
	rows.Push(["Average sentence length", Format("{:.1f}", s["averageSentenceLength"]) " words"])
	rows.Push(["Longest word", s["longestWord"]])
	rows.Push(["Flesch reading ease", Format("{:.1f}", s["fleschScore"]) (s["fleschLabel"] != "" ? " (" s["fleschLabel"] ")" : "")])
	rows.Push(["URLs", Stats_Num(s["urls"])])
	rows.Push(["Email addresses", Stats_Num(s["emails"])])
	rows.Push(["Numbers", Stats_Num(s["numbers"])])
	rows.Push(["Non-ASCII characters", Stats_Num(s["nonAscii"])])
	rows.Push(["HTML tags", Stats_Num(s["htmlTags"])])
	rows.Push(["Hidden whitespace", Stats_Num(s["hiddenWhitespaceCount"])])
	for h in s["hiddenWhitespace"]
		rows.Push([h["codePoint"] " " h["name"] " (" h["code"] ")", Stats_Num(h["count"]) (h["tier"] = 2 ? " (trimmed nowhere)" : " (trimmed by some)")])
	return rows
}

; "Label: value" lines with a trailing newline (Copy as text, --stats).
Stats_ReportText(s) {
	out := ""
	for row in Stats_Report(s)
		out .= row[1] ": " row[2] "`n"
	return out
}

; Tab-separated lines that paste into a spreadsheet as two columns.
Stats_ReportTable(s) {
	out := ""
	for row in Stats_Report(s)
		out .= row[1] "`t" row[2] "`n"
	return out
}
