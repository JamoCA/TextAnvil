; Protection tokenizer (spec 8.6). URLs, email addresses, GUIDs, UIDs,
; @handles, and #hashtags are swapped for private-use placeholders before a
; transform runs and swapped back afterward. Placeholder for token n:
;   Chr(0xE000) + each decimal digit d of n as Chr(0xE010 + d) + Chr(0xE001)
; Every transform treats U+E000..U+F8FF as opaque, so placeholders survive
; case changes, the code-group word splitter, keystring, AnyAscii, and the
; zero-width inserter.

; Patterns in spec order. "prevNot" lists characters that must not precede
; the match (the activateURL rule for admin@ftp.example.com and attributes).
Protect_Patterns() {
	static patterns := ""
	if (IsObject(patterns))
		return patterns
	patterns := []
	patterns.Push(Map("kind", "url", "prevNot", "@=" Chr(34)
		, "regex", "i)(?:(?:https?|ftp|gopher|file)://|mailto:|www\.|ftp\.)[-A-Za-z0-9?%,./&#!;@:=+~_]+[A-Za-z0-9/]"))
	patterns.Push(Map("kind", "email", "prevNot", ""
		, "regex", "i)['_a-z0-9+-]+(?:\.['_a-z0-9-]+)*@[a-z0-9-]+(?:\.[a-z0-9-]+)*\.[a-z]{2,24}"))
	patterns.Push(Map("kind", "guid", "prevNot", ""
		, "regex", "\b[A-Za-z0-9]{8}-[A-Za-z0-9]{4}-[A-Za-z0-9]{4}-[A-Za-z0-9]{4}-[A-Za-z0-9]{12}\b"))
	patterns.Push(Map("kind", "uid", "prevNot", ""
		, "regex", "\b[A-Za-z0-9]{8}-[A-Za-z0-9]{4}-[A-Za-z0-9]{4}-[A-Za-z0-9]{16}\b"))
	patterns.Push(Map("kind", "handle", "prevNot", ""
		, "regex", "(?:^|(?<=\s))@\w+"))
	patterns.Push(Map("kind", "hashtag", "prevNot", ""
		, "regex", "(?:^|(?<=\s))#\w+"))
	return patterns
}

Protect_Placeholder(n) {
	s := Chr(0xE000)
	for d in StrSplit(String(n))
		s .= Chr(0xE010 + Integer(d))
	return s Chr(0xE001)
}

; Returns Map("text", textWithPlaceholders, "tokens", Array of originals).
Protect_Tokenize(text) {
	tokens := []
	for p in Protect_Patterns() {
		out := ""
		pos := 1
		while (RegExMatch(text, p["regex"], &m, pos)) {
			skip := false
			if (p["prevNot"] != "" && m.Pos > 1 && InStr(p["prevNot"], SubStr(text, m.Pos - 1, 1), true))
				skip := true
			if (skip) {
				out .= SubStr(text, pos, m.Pos + m.Len - pos)
			} else {
				tokens.Push(m[0])
				out .= SubStr(text, pos, m.Pos - pos) Protect_Placeholder(tokens.Length)
			}
			pos := m.Pos + m.Len
		}
		text := out SubStr(text, pos)
	}
	return Map("text", text, "tokens", tokens)
}

Protect_Restore(text, tokens) {
	if (!tokens.Length)
		return text
	out := ""
	pos := 1
	while (RegExMatch(text, "\x{E000}([\x{E010}-\x{E019}]+)\x{E001}", &m, pos)) {
		n := 0
		Loop Parse m[1]
			n := n * 10 + (Ord(A_LoopField) - 0xE010)
		out .= SubStr(text, pos, m.Pos - pos) (n >= 1 && n <= tokens.Length ? tokens[n] : m[0])
		pos := m.Pos + m.Len
	}
	return out SubStr(text, pos)
}

; The pattern Map (kind, prevNot, regex) for one kind: "url", "email",
; "guid", "uid", "handle", or "hashtag".
Protect_Pattern(kind) {
	for p in Protect_Patterns() {
		if (p["kind"] = kind)
			return p
	}
	throw Error("Unknown protect pattern '" kind "'")
}
