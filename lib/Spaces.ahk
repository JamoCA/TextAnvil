; Hidden whitespace (spec 2026-10-26 section 5): the character table with
; its three tiers, the scan that lists which offenders a text contains, the
; context snippet around a hit, and the "fixspaces" transform.
;
; Tiers: 0 = plain (space, tab, LF, CR), trimmed everywhere and never
; flagged; 1 = whitespace to some runtimes but invisible to trim() in CFML
; and SQL; 2 = trimmed nowhere James tested. The table comes from his
; examples\cfml\whitespace.cfc with Unicode names in American spelling.

Spaces_Table() {
	static table := ""
	if (IsObject(table))
		return table
	table := []
	R := (cp, code, name, cat, tier) => table.Push(Map("cp", cp, "code", code, "name", name, "cat", cat, "tier", tier))
	R(0x0000, "NUL", "null", "Cc", 1)
	R(0x0001, "SOH", "start of heading", "Cc", 1)
	R(0x0002, "STX", "start of text", "Cc", 1)
	R(0x0003, "ETX", "end of text", "Cc", 1)
	R(0x0004, "EOT", "end of transmission", "Cc", 1)
	R(0x0005, "ENQ", "enquiry", "Cc", 1)
	R(0x0006, "ACK", "acknowledge", "Cc", 1)
	R(0x0007, "BEL", "bell", "Cc", 1)
	R(0x0008, "BS", "backspace", "Cc", 1)
	R(0x0009, "HT", "horizontal tab", "Cc", 0)
	R(0x000A, "LF", "line feed", "Cc", 0)
	R(0x000B, "VT", "vertical tab", "Cc", 1)
	R(0x000C, "FF", "form feed", "Cc", 1)
	R(0x000D, "CR", "carriage return", "Cc", 0)
	R(0x000E, "SO", "shift out", "Cc", 1)
	R(0x000F, "SI", "shift in", "Cc", 1)
	R(0x0010, "DLE", "data link escape", "Cc", 1)
	R(0x0011, "DC1", "device control one", "Cc", 1)
	R(0x0012, "DC2", "device control two", "Cc", 1)
	R(0x0013, "DC3", "device control three", "Cc", 1)
	R(0x0014, "DC4", "device control four", "Cc", 1)
	R(0x0015, "NAK", "negative acknowledge", "Cc", 1)
	R(0x0016, "SYN", "synchronous idle", "Cc", 1)
	R(0x0017, "ETB", "end of transmission block", "Cc", 1)
	R(0x0018, "CAN", "cancel", "Cc", 1)
	R(0x0019, "EM", "end of medium", "Cc", 1)
	R(0x001A, "SUB", "substitute", "Cc", 1)
	R(0x001B, "ESC", "escape", "Cc", 1)
	R(0x001C, "FS", "file separator", "Cc", 1)
	R(0x001D, "GS", "group separator", "Cc", 1)
	R(0x001E, "RS", "record separator", "Cc", 1)
	R(0x001F, "US", "unit separator", "Cc", 1)
	R(0x0020, "SP", "space", "Zs", 0)
	R(0x0085, "NEL", "next line", "Cc", 1)
	R(0x00A0, "NBSP", "no-break space", "Zs", 1)
	R(0x1680, "OGHAM", "Ogham space mark", "Zs", 1)
	R(0x180E, "MVS", "Mongolian vowel separator", "Cf", 2)
	R(0x2000, "NQSP", "en quad", "Zs", 1)
	R(0x2001, "MQSP", "em quad", "Zs", 1)
	R(0x2002, "ENSP", "en space", "Zs", 1)
	R(0x2003, "EMSP", "em space", "Zs", 1)
	R(0x2004, "3/MSP", "three-per-em space", "Zs", 1)
	R(0x2005, "4/MSP", "four-per-em space", "Zs", 1)
	R(0x2006, "6/MSP", "six-per-em space", "Zs", 1)
	R(0x2007, "FSP", "figure space", "Zs", 1)
	R(0x2008, "PSP", "punctuation space", "Zs", 1)
	R(0x2009, "THSP", "thin space", "Zs", 1)
	R(0x200A, "HSP", "hair space", "Zs", 1)
	R(0x200B, "ZWSP", "zero width space", "Cf", 2)
	R(0x200C, "ZWNJ", "zero width non-joiner", "Cf", 2)
	R(0x200D, "ZWJ", "zero width joiner", "Cf", 2)
	R(0x200E, "LRM", "left-to-right mark", "Cf", 2)
	R(0x200F, "RLM", "right-to-left mark", "Cf", 2)
	R(0x2028, "LSEP", "line separator", "Zl", 1)
	R(0x2029, "PSEP", "paragraph separator", "Zp", 1)
	R(0x202F, "NNBSP", "narrow no-break space", "Zs", 1)
	R(0x205F, "MMSP", "medium mathematical space", "Zs", 1)
	R(0x2060, "WJ", "word joiner", "Cf", 2)
	R(0x2420, "SMSP", "symbol for space", "So", 2)
	R(0x2422, "BLANK", "blank symbol", "So", 2)
	R(0x2423, "OPENBOX", "open box", "So", 2)
	R(0x2800, "BB", "Braille pattern blank", "So", 2)
	R(0x3000, "IDSP", "ideographic space", "Zs", 1)
	R(0xFEFF, "BOM", "zero width no-break space (byte order mark)", "Cf", 2)
	R(0xFF10, "FWDZ", "fullwidth digit zero", "Nd", 2)
	return table
}

; cp -> table row.
Spaces_Index() {
	static index := ""
	if (IsObject(index))
		return index
	index := Map()
	for row in Spaces_Table()
		index[row["cp"]] := row
	return index
}

; 0, 1, or 2 for a table character; -1 for anything else.
Spaces_Tier(cp) {
	index := Spaces_Index()
	return index.Has(cp) ? index[cp]["tier"] : -1
}

; "U+00A0" style, at least four hex digits.
Spaces_CodePoint(cp) {
	return "U+" Format("{:04X}", cp)
}

; Every tier 1 or 2 character present, in order of first appearance:
; Map(cp, code, name, tier, count, firstPos). firstPos is the 1-based code
; point index (a surrogate pair is one position).
Spaces_Scan(text) {
	index := Spaces_Index()
	hits := Map()
	order := []
	pos := 0
	prevHigh := false
	; by index, not Loop Parse: an embedded NUL ends a Loop Parse early
	Loop StrLen(text) {
		code := Ord(SubStr(text, A_Index, 1))
		if (code >= 0xDC00 && code <= 0xDFFF && prevHigh) {
			prevHigh := false
			continue
		}
		prevHigh := (code >= 0xD800 && code <= 0xDBFF)
		pos += 1
		if (!index.Has(code))
			continue
		row := index[code]
		if (row["tier"] < 1)
			continue
		if (!hits.Has(code)) {
			hits[code] := Map("cp", code, "code", row["code"], "name", row["name"], "tier", row["tier"], "count", 0, "firstPos", pos)
			order.Push(code)
		}
		hits[code]["count"] += 1
	}
	out := []
	for code in order
		out.Push(hits[code])
	return out
}

; The five code points either side of position pos plus the one at pos,
; with every table character of tier 1 or 2 shown as <CODE>, and LF, CR,
; and tab as <LF>, <CR>, <TAB>.
Spaces_Context(text, pos) {
	points := []
	prevHigh := false
	Loop StrLen(text) {
		c := SubStr(text, A_Index, 1)
		code := Ord(c)
		if (code >= 0xDC00 && code <= 0xDFFF && prevHigh) {
			points[points.Length] .= c
			prevHigh := false
			continue
		}
		prevHigh := (code >= 0xD800 && code <= 0xDBFF)
		points.Push(c)
	}
	index := Spaces_Index()
	out := ""
	first := Max(1, pos - 5)
	last := Min(points.Length, pos + 5)
	loop (last - first + 1) {
		c := points[first + A_Index - 1]
		code := Ord(c)
		if (code = 10)
			out .= "<LF>"
		else if (code = 13)
			out .= "<CR>"
		else if (code = 9)
			out .= "<TAB>"
		else if (index.Has(code) && index[code]["tier"] >= 1)
			out .= "<" index[code]["code"] ">"
		else
			out .= c
	}
	return out
}

; "Fix hidden whitespace" (spec 5.3): tier 1 characters below U+0020 are
; removed; every other tier 1 character (NBSP, the Unicode spaces, NEL, the
; line and paragraph separators) becomes one ASCII space; the four So glyphs
; that depict a space become one space; the fullwidth digit zero becomes
; "0"; every other tier 2 character (the Cf set and the Mongolian vowel
; separator) is removed. Tab, LF, CR, and the ASCII space are untouched and
; runs are not collapsed; chain "spaces" or "whitespace" for that.
TF_fixspaces(text, ctx) {
	index := Spaces_Index()
	out := ""
	; by index so the text after an embedded NUL is kept (the NUL itself is
	; a C0 control and goes)
	Loop StrLen(text) {
		c := SubStr(text, A_Index, 1)
		code := Ord(c)
		if (!index.Has(code)) {
			out .= c
			continue
		}
		row := index[code]
		if (row["tier"] = 0)
			out .= c
		else if (row["tier"] = 1)
			out .= (code < 0x20) ? "" : " "
		else if (row["cat"] = "So")
			out .= " "
		else if (code = 0xFF10)
			out .= "0"
	}
	return out
}
