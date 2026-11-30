; Menu actions that are not transforms (spec 5): "typeout" types the
; clipboard text instead of pasting the selection. Transform_Run never sees
; it and the CLI rejects it as an unknown type. Menu_Catalog() is the
; transform catalog followed by the actions, which is what the floating menu
; lays out. The former "count" action was replaced by the Stats column in
; 1.2.0; the id is still accepted in [Menu] Items and Hide and ignored.
; Count_Text stays for the --count switch.

Actions_Catalog() {
	static catalog := ""
	if (IsObject(catalog))
		return catalog
	catalog := []
	catalog.Push(Map("id", "typeout", "label", "Type it out", "group", "output", "kind", "action", "accel", "j"))
	return catalog
}

Menu_Catalog() {
	static catalog := ""
	if (IsObject(catalog))
		return catalog
	catalog := []
	for entry in Transforms_Catalog()
		catalog.Push(entry)
	for entry in Actions_Catalog()
		catalog.Push(entry)
	return catalog
}

Menu_Index() {
	static index := ""
	if (IsObject(index))
		return index
	index := Map()
	index.CaseSense := "Off"
	for entry in Menu_Catalog()
		index[entry["id"]] := entry
	return index
}

Menu_Has(id) {
	return Menu_Index().Has(id)
}

Menu_Get(id) {
	index := Menu_Index()
	if (!index.Has(id))
		throw Error("Unknown menu item '" id "'")
	return index[id]
}

; Word and character counts: words are runs of non-whitespace, chars are code
; points (a surrogate pair counts once), charsNoSpaces leaves out every
; whitespace character including line breaks and non-breaking spaces.
Count_Text(text) {
	words := 0
	pos := 1
	while (pos := RegExMatch(text, "\S+", &m, pos)) {
		words += 1
		pos += m.Len[0]
	}
	chars := 0
	spaces := 0
	Loop Parse text {
		; Loop Parse yields UTF-16 units; the low half of a surrogate pair is not a new code point
		code := Ord(A_LoopField)
		if (code >= 0xDC00 && code <= 0xDFFF)
			continue
		chars += 1
		; Compared by code point, not regex: a lone high surrogate (the first
		; half of an emoji) is not valid UTF-16 on its own and AutoHotkey 2.0.33
		; and later raise "PCRE execution error" when it reaches RegExMatch.
		; The set is what [\s\x{00A0}] matched: space, tab, LF, VT, FF, CR, NBSP.
		if (code = 0x20 || (code >= 0x09 && code <= 0x0D) || code = 0xA0)
			spaces += 1
	}
	return Map("words", words, "chars", chars, "charsNoSpaces", chars - spaces)
}
