; Code group (spec 8.3): camel, pascal, snake, kebab, constant, slug, keystring.
; Each transform works line by line. Private-use characters (the protection
; placeholders) are treated as one opaque word and are never stripped.

; Split a line into words: on whitespace, punctuation, underscores, hyphens,
; and at camel boundaries ("XMLParser v2" -> XML, Parser, v2).
Words_Split(line) {
	s := RegExReplace(line, "([\p{Ll}\p{N}])(\p{Lu})", "$1 $2")
	s := RegExReplace(s, "(\p{Lu})(\p{Lu}\p{Ll})", "$1 $2")
	words := []
	pos := 1
	while (RegExMatch(s, "[\p{L}\p{N}]+|[\x{E000}-\x{F8FF}]+", &m, pos)) {
		words.Push(m[0])
		pos := m.Pos + m.Len
	}
	return words
}

Words_Capitalize(word) {
	return StrUpper(SubStr(word, 1, 1)) StrLower(SubStr(word, 2))
}

Words_Join(line, sep, caseFn, firstFn := "") {
	words := Words_Split(line)
	for i, w in words
		words[i] := (i = 1 && firstFn != "") ? firstFn(w) : caseFn(w)
	return StrJoin(words, sep)
}

TF_camel(text, ctx) {
	return Str_EachLine(text, (line) => Words_Join(line, "", Words_Capitalize, StrLower))
}

TF_pascal(text, ctx) {
	return Str_EachLine(text, (line) => Words_Join(line, "", Words_Capitalize))
}

TF_snake(text, ctx) {
	return Str_EachLine(text, (line) => Words_Join(line, "_", StrLower))
}

TF_kebab(text, ctx) {
	return Str_EachLine(text, (line) => Words_Join(line, "-", StrLower))
}

TF_constant(text, ctx) {
	return Str_EachLine(text, (line) => Words_Join(line, "_", StrUpper))
}

; URL slug: apostrophes dropped, AnyAscii, lowercase, other non-alphanumeric
; runs become one hyphen, hyphens trimmed.
Slug(line) {
	s := StrReplace(line, Chr(0x2019), "")
	s := StrReplace(s, "'", "")
	s := StrLower(AnyAscii_Transliterate(Symbols_ToAscii(s)))
	s := RegExReplace(s, "[^a-z0-9\x{E000}-\x{F8FF}]+", "-")
	return Trim(s, "-")
}

TF_slug(text, ctx) {
	return Str_EachLine(text, Slug)
}

; Port of keyString() from the author's ColdFusion UDF.cfc,
; with symbolsToAscii + AnyAscii standing in for junidecode().
KeyString(line) {
	u := Trim(line)
	u := RegExReplace(u, "i)&nbsp;", " ")
	u := RegExReplace(u, "i)&amp;", " ")
	u := StrReplace(u, "'", "")
	u := Html_DecodeEntities(u)
	u := Trim(RegExReplace(u, "s)<[^>]*>", ""))
	u := AnyAscii_Transliterate(Symbols_ToAscii(u))
	u := Trim(RegExReplace(u, "[!-/:-@\[-``{-~]", " "))
	u := RegExReplace(u, "\s+", "!")
	u := RegExReplace(u, "[^a-zA-Z0-9!\x{E000}-\x{F8FF}]", "")
	u := Trim(RegExReplace(u, "!+", "_"))
	return u
}

TF_keystring(text, ctx) {
	return Str_EachLine(text, KeyString)
}
