; Cleanup group transforms (spec 8.4): strip HTML, straighten punctuation,
; collapse whitespace, remove line breaks, trim lines. "ascii" lives in
; AnyAscii.ahk.

; Mirrors stripHtml() from the author's ColdFusion UDF.cfc without jsoup:
; comments, script and style bodies go; <br> is one break and </p> two; all
; other tags are removed; entities are decoded; spaces and tabs collapse
; inside a line; three or more breaks collapse to two; the result is trimmed.
; Breaks use CRLF if the input contained CRLF, else LF.
Html_Strip(text) {
	eol := InStr(text, "`r`n") ? "`r`n" : "`n"
	s := RegExReplace(text, "is)<!--.*?-->", "")
	s := RegExReplace(s, "is)<script\b[^>]*>.*?</script\s*>", "")
	s := RegExReplace(s, "is)<style\b[^>]*>.*?</style\s*>", "")
	s := RegExReplace(s, "i)<br\s*/?>", "`n")
	s := RegExReplace(s, "i)</p\s*>", "`n`n")
	s := RegExReplace(s, "s)<[^>]*>", "")
	s := Html_DecodeEntities(s)
	s := StrReplace(s, "`r`n", "`n")
	s := StrReplace(s, "`r", "`n")
	lines := StrSplit(s, "`n")
	for i, line in lines
		lines[i] := Trim(RegExReplace(line, "[ \t]+", " "), " `t")
	s := StrJoin(lines, "`n")
	s := RegExReplace(s, "\n{3,}", "`n`n")
	s := Trim(s, " `t`n")
	return StrReplace(s, "`n", eol)
}

TF_striphtml(text, ctx) {
	return Html_Strip(text)
}

TF_asciipunct(text, ctx) {
	return Symbols_ToAscii(text)
}

; Every run of whitespace, including line breaks, becomes one space; trimmed.
TF_whitespace(text, ctx) {
	return Trim(RegExReplace(text, "\s+", " "), " ")
}

; Per line, every run of two or more spaces or tabs becomes one space. Line
; breaks and single spaces are untouched; leading and trailing runs collapse
; like any other.
TF_spaces(text, ctx) {
	return Str_EachLine(text, (line) => RegExReplace(line, "[ \t]{2,}", " "))
}

; Line breaks become a space, runs of spaces collapse, trimmed; other
; whitespace is left alone.
TF_lines(text, ctx) {
	s := RegExReplace(text, "\R", " ")
	s := RegExReplace(s, " {2,}", " ")
	return Trim(s, " ")
}

; Leading and trailing spaces and tabs removed from every line.
TF_trimlines(text, ctx) {
	return Str_EachLine(text, (line) => Trim(line, " `t"))
}
