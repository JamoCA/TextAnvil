; Smart title case (spec section 8.2).
; Rules, in precedence order for each word: AlwaysLower, AlwaysUpper,
; RomanNumerals, SmallWords (unless first or last of a segment), then the
; default capitalize rule. An ALL CAPS line is lowercased first; a mixed-case
; line keeps every letter after a word's first letter, and leaves any word
; with an uppercase letter past its first character exactly as typed.

; Word lists from [TitleCase] as case-insensitive sets.
TitleCase_Lists(cfg) {
	lists := Map()
	lists["small"] := Config_WordSet(cfg, "SmallWords")
	lists["alwaysLower"] := Config_WordSet(cfg, "AlwaysLower")
	lists["alwaysUpper"] := Config_WordSet(cfg, "AlwaysUpper")
	lists["roman"] := Config_WordSet(cfg, "RomanNumerals")
	return lists
}

TitleCase(text, lists) {
	return Str_EachLine(text, (line) => TitleCase_Line(line, lists))
}

TitleCase_Line(line, lists) {
	if (!RegExMatch(line, "\p{L}"))
		return line
	allCaps := !RegExMatch(line, "\p{Ll}")
	s := allCaps ? StrLower(line) : line
	; collect whitespace-separated tokens with their positions
	tokens := []
	pos := 1
	while (RegExMatch(s, "\S+", &m, pos)) {
		tokens.Push(Map("text", m[0], "pos", m.Pos, "len", m.Len))
		pos := m.Pos + m.Len
	}
	n := tokens.Length
	out := ""
	last := 1
	for i, tok in tokens {
		word := tok["text"]
		prev := i > 1 ? tokens[i - 1]["text"] : ""
		next := i < n ? tokens[i + 1]["text"] : ""
		isFirst := (i = 1) || TitleCase_EndsSegment(prev) || RegExMatch(word, "^[^\p{L}\p{N}]*[(\[{`"']")
		isLast := (i = n) || TitleCase_EndsSegment(word) || (next != "" && RegExMatch(next, "^[(\[{]"))
		out .= SubStr(s, last, tok["pos"] - last) TitleCase_Word(word, lists, isFirst, isLast, allCaps)
		last := tok["pos"] + tok["len"]
	}
	return out SubStr(s, last)
}

; A token that closes a title segment: ends with : or ; or ..., or is a lone dash.
TitleCase_EndsSegment(token) {
	if (token = "")
		return false
	return (token = "-") || RegExMatch(token, "(:|;|\.\.\.)$") ? true : false
}

TitleCase_InList(set, candidates) {
	for c in candidates {
		if (c != "" && set.Has(c))
			return true
	}
	return false
}

TitleCase_Word(word, lists, isFirst, isLast, allCaps) {
	; prefix = leading non-alphanumerics, rest = the remainder
	prefix := ""
	rest := word
	if (RegExMatch(word, "^[^\p{L}\p{N}]+", &pm)) {
		prefix := pm[0]
		rest := SubStr(word, pm.Len + 1)
	}
	if (rest = "")
		return word
	core := RegExReplace(rest, "[^\p{L}\p{N}]+$", "")
	coreDot := core (SubStr(rest, StrLen(core) + 1, 1) = "." ? "." : "")
	candidates := [word, rest, coreDot, core]
	if (TitleCase_InList(lists["alwaysLower"], candidates))
		return prefix StrLower(rest)
	if (TitleCase_InList(lists["alwaysUpper"], candidates))
		return prefix StrUpper(rest)
	if (TitleCase_InList(lists["roman"], candidates))
		return prefix StrUpper(rest)
	if (!allCaps && RegExMatch(rest, "^.[^\p{Lu}]*\p{Lu}"))
		return word    ; mixed case with an inner capital: leave as typed
	if (!isFirst && !isLast && TitleCase_InList(lists["small"], candidates))
		return prefix StrLower(rest)
	if (InStr(core, "-")) {
		parts := StrSplit(rest, "-")
		for i, part in parts
			parts[i] := TitleCase_CapFirst(part)
		return prefix StrJoin(parts, "-")
	}
	return prefix TitleCase_CapFirst(rest)
}

; Uppercase the first letter or digit; leave everything else alone.
TitleCase_CapFirst(s) {
	if (!RegExMatch(s, "[\p{L}\p{N}]", &m))
		return s
	return SubStr(s, 1, m.Pos - 1) StrUpper(m[0]) SubStr(s, m.Pos + 1)
}

TF_title(text, ctx) {
	return TitleCase(text, TitleCase_Lists(ctx["config"]))
}
