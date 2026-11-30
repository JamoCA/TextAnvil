; Pure model for the Settings window (spec 2026-10-26 section 7): hotkey
; names in human form, the gesture and theme choices, the Menu page rows
; and their ini round trip, field validation, and word-list helpers. No
; window code; lib\Settings.ahk draws what this computes.

; "^+e" -> "Ctrl + Shift + E"; "^RButton" -> "Ctrl + right click"; "" -> "none".
; Modifiers in the order Win, Ctrl, Shift, Alt (as Windows writes Win + Shift + S);
; a single letter is uppercased;
; other key names are kept as written.
Hotkey_Human(ahk) {
	s := Trim(ahk, " `t")
	if (s = "")
		return "none"
	mods := Map("^", false, "+", false, "!", false, "#", false)
	while (StrLen(s) > 1 && mods.Has(SubStr(s, 1, 1))) {
		mods[SubStr(s, 1, 1)] := true
		s := SubStr(s, 2)
	}
	parts := []
	if (mods["#"])
		parts.Push("Win")
	if (mods["^"])
		parts.Push("Ctrl")
	if (mods["+"])
		parts.Push("Shift")
	if (mods["!"])
		parts.Push("Alt")
	buttons := Map()
	buttons.CaseSense := "Off"
	for name, label in Map("RButton", "right click", "MButton", "middle click", "LButton", "left click", "XButton1", "back button", "XButton2", "forward button")
		buttons[name] := label
	if (buttons.Has(s))
		s := buttons[s]
	else if (StrLen(s) = 1)
		s := StrUpper(s)
	parts.Push(s)
	return StrJoin(parts, " + ")
}

; The gesture dropdown: [label, ini value]. Modifier plus button only; a
; bare button would block tab-close and autoscroll everywhere.
Settings_Gestures() {
	return [["None", ""], ["Ctrl + right click", "^RButton"], ["Shift + right click", "+RButton"], ["Alt + right click", "!RButton"], ["Ctrl + middle click", "^MButton"], ["Shift + middle click", "+MButton"], ["Alt + middle click", "!MButton"]]
}

; 1-based index of an ini value in Settings_Gestures, 0 when not offered.
Settings_GestureIndex(value) {
	for i, pair in Settings_Gestures() {
		if (pair[2] = Trim(value, " `t"))
			return i
	}
	return 0
}

; 1 graphite, 2 ember, 3 phosphor; 1 for anything else.
Settings_ThemeIndex(name) {
	for i, n in Theme_Names() {
		if (n = StrLower(Trim(name, " `t")))
			return i
	}
	return 1
}

; The Menu page rows: Map(id, label, group, shown, col) over Menu_Catalog()
; in Gui_MenuItems order, hidden items placed after the last shown item of
; their group (in catalog order); col from [Menu] Columns, 0 when the group
; is in no column.
Settings_MenuRows(cfg) {
	colOf := Map()
	colOf.CaseSense := "Off"
	for ci, names in Config_MenuColumns(cfg) {
		for name in names {
			if (!colOf.Has(name))
				colOf[name] := ci
		}
	}
	rows := []
	shownIds := Map()
	shownIds.CaseSense := "Off"
	for item in Gui_MenuItems(cfg) {
		if (item["kind"] = "stats")
			continue
		shownIds[item["id"]] := true
		rows.Push(Map("id", item["id"], "label", item["label"], "group", item["group"], "shown", true, "col", colOf.Has(item["group"]) ? colOf[item["group"]] : 0))
	}
	for entry in Menu_Catalog() {
		if (shownIds.Has(entry["id"]))
			continue
		row := Map("id", entry["id"], "label", entry["label"], "group", entry["group"], "shown", false, "col", colOf.Has(entry["group"]) ? colOf[entry["group"]] : 0)
		at := 0
		for i, r in rows {
			if (r["group"] = entry["group"])
				at := i
		}
		if (at)
			rows.InsertAt(at + 1, row)
		else
			rows.Push(row)
	}
	return rows
}

; True when [Menu] Columns defines more columns than the page can edit.
Settings_MenuTooManyColumns(cfg) {
	return Config_MenuColumns(cfg).Length > 4
}

; Rows back to ini values: Items (shown ids in row order), Hide (hidden ids),
; Columns (groups in order of first appearance per column number; a group's
; column is that of its first row; a group with column 0 joins the last
; column; empty columns are dropped).
Settings_MenuIni(rows) {
	items := []
	hide := []
	groupCol := Map()
	groupCol.CaseSense := "Off"
	groupOrder := []
	for row in rows {
		(row["shown"] ? items : hide).Push(row["id"])
		if (!groupCol.Has(row["group"])) {
			groupCol[row["group"]] := row["col"]
			groupOrder.Push(row["group"])
		}
	}
	maxCol := 0
	for name in groupOrder
		maxCol := Max(maxCol, groupCol[name])
	cols := []
	loop maxCol
		cols.Push([])
	if (!cols.Length)
		cols.Push([])
	orphans := []
	for name in groupOrder {
		c := groupCol[name]
		if (c < 1 || c > cols.Length)
			orphans.Push(name)
		else
			cols[c].Push(name)
	}
	; groups in no column join the last one, after its own groups
	for name in orphans
		cols[cols.Length].Push(name)
	parts := []
	for col in cols {
		if (col.Length)
			parts.Push(StrJoin(col, ","))
	}
	return Map("Items", StrJoin(items, ","), "Hide", StrJoin(hide, ","), "Columns", StrJoin(parts, " | "))
}

; Field errors for a Map of "Section.Key" -> value; empty when valid.
Settings_Validate(fields) {
	errs := []
	v := (k) => fields.Has(k) ? Trim(fields[k], " `t") : ""
	num := (k) => IsNumber(v(k)) ? Number(v(k)) : ""
	if (fields.Has("Behavior.CopyWaitSeconds") && (num("Behavior.CopyWaitSeconds") = "" || num("Behavior.CopyWaitSeconds") < 0.1 || num("Behavior.CopyWaitSeconds") > 5))
		errs.Push("Wait for copy must be between 0.1 and 5 seconds")
	if (fields.Has("Behavior.PasteDelayMs") && (!IsInteger(v("Behavior.PasteDelayMs")) || Integer(v("Behavior.PasteDelayMs")) < 0 || Integer(v("Behavior.PasteDelayMs")) > 2000))
		errs.Push("Pause before paste must be a whole number from 0 to 2000 milliseconds")
	for key in ["TypeOut.MinMs", "TypeOut.MaxMs", "TypeOut.SlowMinMs", "TypeOut.SlowMaxMs"] {
		if (fields.Has(key) && (!IsInteger(v(key)) || Integer(v(key)) < 0 || Integer(v(key)) > 5000))
			errs.Push(Settings_FieldName(key) " must be a whole number from 0 to 5000 milliseconds")
	}
	if (fields.Has("TypeOut.MinMs") && fields.Has("TypeOut.MaxMs") && IsInteger(v("TypeOut.MinMs")) && IsInteger(v("TypeOut.MaxMs")) && Integer(v("TypeOut.MinMs")) > Integer(v("TypeOut.MaxMs")))
		errs.Push("Delay per character: from must not be above to")
	if (fields.Has("TypeOut.SlowMinMs") && fields.Has("TypeOut.SlowMaxMs") && IsInteger(v("TypeOut.SlowMinMs")) && IsInteger(v("TypeOut.SlowMaxMs")) && Integer(v("TypeOut.SlowMinMs")) > Integer(v("TypeOut.SlowMaxMs")))
		errs.Push("Longer pause: from must not be above to")
	if (fields.Has("TypeOut.SlowEvery") && (!IsInteger(v("TypeOut.SlowEvery")) || Integer(v("TypeOut.SlowEvery")) < 0 || Integer(v("TypeOut.SlowEvery")) > 1000))
		errs.Push("Longer pause every N characters must be a whole number from 0 to 1000")
	if (fields.Has("Menu.Items") && v("Menu.Items") = "")
		errs.Push("At least one menu item must be shown")
	return errs
}

Settings_FieldName(key) {
	names := Map("TypeOut.MinMs", "Delay per character (from)", "TypeOut.MaxMs", "Delay per character (to)", "TypeOut.SlowMinMs", "Longer pause (from)", "TypeOut.SlowMaxMs", "Longer pause (to)")
	return names.Has(key) ? names[key] : key
}

; Words from a multi-line edit: split on line breaks, spaces, and tabs.
Settings_SplitLines(text) {
	out := []
	for word in StrSplit(text, ["`n", "`r", " ", "`t"]) {
		if (word != "")
			out.Push(word)
	}
	return out
}

Settings_JoinWords(words) {
	return StrJoin(words, " ")
}

; A space-separated ini list as one word per line for an edit box.
Settings_LinesFromWords(spaceList) {
	return StrJoin(Settings_SplitLines(spaceList), "`n")
}

; What the Hotkeys page writes back. The Windows hotkey control cannot show
; a Win-key chord (it reads "") and reorders modifiers ("^+e" shows as
; "+^e"), so while the box still shows what it showed at fill time the raw
; ini value is kept; a change by the person wins.
Settings_HotkeyValue(shown, shownAtFill, raw) {
	return (shown == shownAtFill) ? raw : shown
}
