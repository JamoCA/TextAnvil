; Theme palettes for the floating menu. Colors are six-digit uppercase hex RGB
; with no leading "#". A fourth theme is one more row in Theme_Table.
; Roles: bg (window), bar (title bar), line (borders), fg (text), dim (mode text,
; footer, pin off), head (group headers), accent (keys, pin on), sel/selfg
; (keyboard-selected row), hover (mouse row), pinbg (square behind a pinned pin).

Theme_Names() {
	return ["graphite", "ember", "phosphor"]
}

Theme_Table() {
	static table := ""
	if (table = "") {
		table := Map()
		table.CaseSense := "Off"
		table["graphite"] := Theme_Row("1F1F1F", "2A2A2A", "3A3A3A", "E6E6E6", "8F8F8F", "8F8F8F", "7CC4FF", "0B5CAD", "FFFFFF", "2F2F2F", "3B3B3B")
		table["ember"] := Theme_Row("221B17", "2E241D", "443529", "F2E8DD", "A08F7F", "A08F7F", "FFA43D", "A24B12", "FFF4E8", "33281F", "3E2E22")
		table["phosphor"] := Theme_Row("0E0F1A", "080D17", "1F2535", "E4E7EE", "7A7F90", "00DBFF", "00FF78", "00FF78", "080D17", "131C2A", "131C2A")
	}
	return table
}

Theme_Row(bg, bar, line, fg, dim, head, accent, sel, selfg, hover, pinbg) {
	return Map("bg", bg, "bar", bar, "line", line, "fg", fg, "dim", dim, "head", head, "accent", accent, "sel", sel, "selfg", selfg, "hover", hover, "pinbg", pinbg)
}

; Returns a copy of the named palette plus "name" (the palette actually used,
; lowercase) and "fallback" (true when the name was not one of Theme_Names).
Theme_Get(name) {
	table := Theme_Table()
	key := StrLower(Trim(name))
	fallback := !table.Has(key)
	if (fallback)
		key := "graphite"
	out := Map()
	for role, color in table[key]
		out[role] := color
	out["name"] := key
	out["fallback"] := fallback
	return out
}
