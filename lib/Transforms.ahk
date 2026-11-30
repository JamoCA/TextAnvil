; Transform registry, run context, and the case group.
; Every transform is a pure function (text, ctx) -> String with no GUI or IO.
; Later lib files register their transforms by adding lines to
; Transforms_Catalog() so the catalog order matches spec section 8.

; Run context shared by every transform.
;   config  - parsed ini Map (Config_Load / Config_Defaults)
;   protect - Bool, whether URLs, emails, etc. are shielded (used by Transform_Run)
;   random  - Bool, pseudolocalize picks a random variant per character
;   seed    - Integer, RNG seed (0 = time based)
Ctx_New(cfg := "", protect := true) {
	ctx := Map()
	ctx["config"] := IsObject(cfg) ? cfg : Config_Defaults()
	ctx["protect"] := protect ? true : false
	ctx["random"] := false
	ctx["seed"] := 0
	return ctx
}

Transforms_Catalog() {
	static catalog := ""
	if (IsObject(catalog))
		return catalog
	catalog := []
	; --- case ---
	Transforms_Register(catalog, "upper", "UPPERCASE", "case", TF_upper)
	Transforms_Register(catalog, "lower", "lowercase", "case", TF_lower)
	Transforms_Register(catalog, "sentence", "Sentence case", "case", TF_sentence)
	Transforms_Register(catalog, "title", "Title Case", "case", TF_title)
	Transforms_Register(catalog, "capitalize", "Capitalize Each Word", "case", TF_capitalize)
	Transforms_Register(catalog, "toggle", "tOGGLE cASE", "case", TF_toggle)
	; --- code ---
	Transforms_Register(catalog, "camel", "camelCase", "code", TF_camel)
	Transforms_Register(catalog, "pascal", "PascalCase", "code", TF_pascal)
	Transforms_Register(catalog, "snake", "snake_case", "code", TF_snake)
	Transforms_Register(catalog, "kebab", "kebab-case", "code", TF_kebab)
	Transforms_Register(catalog, "constant", "CONSTANT_CASE", "code", TF_constant)
	Transforms_Register(catalog, "slug", "URL slug", "code", TF_slug)
	Transforms_Register(catalog, "keystring", "KeyString", "code", TF_keystring)
	; --- cleanup ---
	Transforms_Register(catalog, "ascii", "Transliterate to ASCII (AnyAscii)", "cleanup", TF_ascii)
	Transforms_Register(catalog, "asciipunct", "Straighten quotes and dashes", "cleanup", TF_asciipunct)
	Transforms_Register(catalog, "striphtml", "Strip HTML", "cleanup", TF_striphtml)
	Transforms_Register(catalog, "whitespace", "Collapse whitespace", "cleanup", TF_whitespace)
	Transforms_Register(catalog, "spaces", "Remove extra spaces", "cleanup", TF_spaces, "x")
	Transforms_Register(catalog, "fixspaces", "Fix hidden whitespace", "cleanup", TF_fixspaces, "f")
	Transforms_Register(catalog, "lines", "Remove line breaks", "cleanup", TF_lines)
	Transforms_Register(catalog, "trimlines", "Trim each line", "cleanup", TF_trimlines)
	; --- special ---
	Transforms_Register(catalog, "pseudo", "Pseudolocalize", "special", TF_pseudo)
	Transforms_Register(catalog, "pseudo1", "Pseudolocalize one letter per word", "special", TF_pseudo1)
	Transforms_Register(catalog, "depseudo", "Remove pseudolocalization", "special", TF_depseudo)
	Transforms_Register(catalog, "zerowidth", "Insert zero-width spaces", "special", TF_zerowidth)
	Transforms_Register(catalog, "stripzerowidth", "Remove zero-width characters", "special", TF_stripzerowidth)
	; --- output ---
	Transforms_Register(catalog, "plain", "Paste as plain text", "output", TF_plain, "g")
	return catalog
}

; Ordered catalog: Array of Map(id, label, group, kind, accel, fn).
;   kind  - always "transform" here; Actions.ahk registers kind "action"
;   accel - preferred menu accelerator letter, "" to take the label's first free letter
Transforms_Register(catalog, id, label, group, fn, accel := "") {
	catalog.Push(Map("id", id, "label", label, "group", group, "kind", "transform", "accel", accel, "fn", fn))
}

; id -> entry lookup, case-insensitive on id.
Transforms_Index() {
	static index := ""
	if (IsObject(index))
		return index
	index := Map()
	index.CaseSense := "Off"
	for entry in Transforms_Catalog()
		index[entry["id"]] := entry
	return index
}

Transforms_Has(id) {
	return Transforms_Index().Has(id)
}

Transforms_Get(id) {
	index := Transforms_Index()
	if (!index.Has(id))
		throw Error("Unknown transform type '" id "'")
	return index[id]
}

; Apply one transform by id. No protection here; see Transform_Run.
Transform_Apply(id, text, ctx) {
	entry := Transforms_Get(id)
	fn := entry["fn"]
	return fn(text, ctx)
}

; Run a comma-separated chain of transforms left to right, with protection
; applied once around the whole chain when ctx["protect"] is true. Every id
; is validated before anything runs.
Transform_Run(typeList, text, ctx) {
	ids := []
	for raw in StrSplit(typeList, ",") {
		id := Trim(raw, " `t")
		if (id != "")
			ids.Push(id)
	}
	if (!ids.Length)
		throw Error("No transform type given")
	for id in ids
		Transforms_Get(id)
	tokens := []
	if (ctx["protect"]) {
		tk := Protect_Tokenize(text)
		text := tk["text"]
		tokens := tk["tokens"]
	}
	for id in ids
		text := Transform_Apply(id, text, ctx)
	if (tokens.Length)
		text := Protect_Restore(text, tokens)
	return text
}

; Join an Array of strings with a separator.
StrJoin(arr, sep := "") {
	out := ""
	for i, item in arr
		out .= (i > 1 ? sep : "") item
	return out
}

; Call fn(lineContent) for every line and rejoin with each line's own
; terminator (CRLF, LF, or CR), so line endings survive unchanged.
Str_EachLine(text, fn) {
	out := ""
	pos := 1
	len := StrLen(text)
	while (pos <= len) {
		if (!RegExMatch(text, "([^\r\n]*)(\r\n|\n|\r)?", &m, pos))
			break
		out .= fn(m[1]) m[2]
		if (m.Len[0] = 0)
			break
		pos += m.Len[0]
	}
	return out
}

; -------------------------------------------------------------- output group

; Identity. Through the menu's paste path the selection is replaced with its
; own plain text, which drops formatting; on the CLI it is a no-op in a chain.
TF_plain(text, ctx) {
	return text
}

; ---------------------------------------------------------------- case group

TF_upper(text, ctx) {
	return StrUpper(text)
}

TF_lower(text, ctx) {
	return StrLower(text)
}

; Lowercase everything, then uppercase the first letter of the line and each
; letter that follows . ! or ? plus whitespace.
TF_sentence(text, ctx) {
	return Str_EachLine(text, Sentence_Line)
}

Sentence_Line(line) {
	s := StrLower(line)
	pos := 1
	while (pos := RegExMatch(s, "(?:^[^\p{L}]*|[.!?]\s+)\K\p{Ll}", &m, pos)) {
		s := SubStr(s, 1, pos - 1) StrUpper(m[0]) SubStr(s, pos + 1)
		pos += 1
	}
	return s
}

; Every word (a run of letters, digits, and apostrophes) gets its first
; character uppercased and the rest lowercased.
TF_capitalize(text, ctx) {
	out := ""
	pos := 1
	while (RegExMatch(text, "[\p{L}\p{N}']+", &m, pos)) {
		out .= SubStr(text, pos, m.Pos - pos) StrUpper(SubStr(m[0], 1, 1)) StrLower(SubStr(m[0], 2))
		pos := m.Pos + m.Len
	}
	return out SubStr(text, pos)
}

; Swap the case of every letter; everything else passes through.
TF_toggle(text, ctx) {
	out := ""
	Loop Parse text {
		c := A_LoopField
		u := StrUpper(c)
		out .= (c == u) ? StrLower(c) : u
	}
	return out
}
