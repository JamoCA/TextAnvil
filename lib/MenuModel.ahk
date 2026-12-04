; Pure menu model (no window code): which items show and in what order,
; their accelerators, the column layout, the temporary key map, how captured
; input resolves, and whether a window is a terminal. Everything here is
; unit tested; lib\Gui.ahk draws what this computes.

; Unknown [Menu] Items ids from the last Gui_MenuItems call.
global Gui_MenuItems_Skipped := []
; [Menu] Columns names that no catalog entry uses, from the last Gui_Layout call.
global Gui_Layout_Skipped := []

; Items to show: ids from [Menu] Items in order ("-" ignored, the retired
; "count" ignored silently, unknown ids listed in Gui_MenuItems_Skipped),
; then every catalog entry not already listed in catalog order, minus
; anything in [Menu] Hide, then the two Stats column rows (kind "stats",
; group "stats"), which Hide cannot remove. Each item is Map(id, label,
; group, kind, accel). Accelerators: "p" is reserved; an item takes its
; catalog accel if free, else the first free letter or digit of its label,
; else the first free digit (1-9, then 0), else "". The "list" and "align"
; groups are assigned after every other group; see the comment where keys are picked.
Gui_MenuItems(cfg) {
	global Gui_MenuItems_Skipped
	Gui_MenuItems_Skipped := []
	hide := Config_MenuHide(cfg)
	seen := Map()
	seen.CaseSense := "Off"
	ordered := []
	for id in Config_MenuItems(cfg) {
		if (id = "-" || id = "count")
			continue
		if (!Menu_Has(id)) {
			Gui_MenuItems_Skipped.Push(id)
			continue
		}
		entry := Menu_Get(id)
		if (seen.Has(entry["id"]))
			continue
		seen[entry["id"]] := true
		ordered.Push(entry)
	}
	for entry in Menu_Catalog() {
		if (!seen.Has(entry["id"])) {
			seen[entry["id"]] := true
			ordered.Push(entry)
		}
	}
	shown := []
	for entry in ordered {
		if (!hide.Has(entry["id"]))
			shown.Push(entry)
	}
	for entry in Gui_StatsCatalog()
		shown.Push(entry)
	used := Map()
	used.CaseSense := "Off"
	used["p"] := true    ; reserved for the "Protect URLs and emails" toggle
	; preferred keys are honored before any label scan, so an earlier item's
	; label cannot take a later item's preference
	preferred := Map()
	preferred.CaseSense := "Off"
	for entry in shown {
		pref := StrLower(entry["accel"])
		if (RegExMatch(pref, "^[a-z0-9]$") && !used.Has(pref)) {
			used[pref] := true
			preferred[entry["id"]] := pref
		}
	}
	; Keys are scarce (about 35 for 40+ items), so the list and align groups pick last:
	; every other item, the Stats rows included, keeps the key it has always
	; had, and the list items take what is left in menu order. Any list item
	; that finds nothing free has no key and is reached with the mouse, the
	; arrows, and Enter.
	accels := Map()
	for pass in [1, 2] {
		for entry in shown {
			if ((entry["group"] = "list" || entry["group"] = "align") != (pass = 2))
				continue
			accels[entry["id"]] := preferred.Has(entry["id"]) ? preferred[entry["id"]] : Gui_PickAccel(entry, used)
		}
	}
	items := []
	for entry in shown {
		accel := accels[entry["id"]]
		items.Push(Map("id", entry["id"], "label", entry["label"], "group", entry["group"], "kind", entry["kind"], "accel", accel))
	}
	return items
}

; The two action rows of the Stats column. Not catalog entries: they never
; appear in Items or Hide. "Copy stats" prefers b (freed by the retired
; count action); "More stats..." takes whatever letter or digit is left so
; Strip HTML keeps m.
Gui_StatsCatalog() {
	static rows := ""
	if (IsObject(rows))
		return rows
	rows := []
	rows.Push(Map("id", "copystats", "label", "Copy stats", "group", "stats", "kind", "stats", "accel", "b"))
	rows.Push(Map("id", "morestats", "label", "More stats...", "group", "stats", "kind", "stats", "accel", ""))
	return rows
}

; The kind "stats" items of a Gui_MenuItems result, in order.
Gui_StatsItems(items) {
	out := []
	for item in items {
		if (item["kind"] = "stats")
			out.Push(item)
	}
	return out
}

; First free letter or digit of the label, else the first free digit (1-9,
; then 0), else "".
Gui_PickAccel(entry, used) {
	Loop Parse entry["label"] {
		c := StrLower(A_LoopField)
		if (RegExMatch(c, "^[a-z0-9]$") && !used.Has(c)) {
			used[c] := true
			return c
		}
	}
	loop 10 {
		d := String(Mod(A_Index, 10))    ; 1-9, then 0
		if (!used.Has(d)) {
			used[d] := true
			return d
		}
	}
	return ""
}

; Columns from [Menu] Columns: an Array of columns, each an Array of
; Map("group", name, "items", Array of items). A group named in Columns that
; no item uses is dropped; a group that items use but Columns omits is
; appended to the last column; a repeated group counts once. Names that no
; catalog entry has go to Gui_Layout_Skipped.
Gui_Layout(cfg, items) {
	global Gui_Layout_Skipped
	Gui_Layout_Skipped := []
	known := Map()
	known.CaseSense := "Off"
	for entry in Menu_Catalog()
		known[entry["group"]] := true
	byGroup := Map()
	byGroup.CaseSense := "Off"
	groupOrder := []
	for item in items {
		if (item["kind"] = "stats")
			continue    ; the Stats column is drawn separately
		if (!byGroup.Has(item["group"])) {
			byGroup[item["group"]] := []
			groupOrder.Push(item["group"])
		}
		byGroup[item["group"]].Push(item)
	}
	placed := Map()
	placed.CaseSense := "Off"
	cols := []
	for names in Config_MenuColumns(cfg) {
		col := []
		for name in names {
			if (!known.Has(name)) {
				Gui_Layout_Skipped.Push(name)
				continue
			}
			if (placed.Has(name) || !byGroup.Has(name))
				continue
			placed[name] := true
			col.Push(Map("group", StrLower(name), "items", byGroup[name]))
		}
		cols.Push(col)
	}
	if (!cols.Length)
		cols.Push([])
	for name in groupOrder {
		if (!placed.Has(name)) {
			placed[name] := true
			cols[cols.Length].Push(Map("group", StrLower(name), "items", byGroup[name]))
		}
	}
	return cols
}

; Which key does what while the transient menu is visible. Every letter,
; digit, and editing key is claimed so a stray keystroke closes the menu
; instead of reaching the target window.
Gui_TempKeyMap(items) {
	keys := Map()
	keys.CaseSense := "Off"
	Loop 26
		keys[Chr(96 + A_Index)] := "close"
	Loop 10
		keys[String(A_Index - 1)] := "close"
	for k in ["Space", "BackSpace", "Delete", "Tab", "Escape", "Home", "End", "PgUp", "PgDn"]
		keys[k] := "close"
	keys["Up"] := "move-up"
	keys["Down"] := "move-down"
	keys["Left"] := "move-left"
	keys["Right"] := "move-right"
	keys["Enter"] := "activate"
	keys["p"] := "protect"
	keys["^p"] := "pin"
	for item in items {
		if (item["accel"] != "")
			keys[item["accel"]] := item["id"]
	}
	; Shift variants: a shifted accelerator types the result ("type:<id>"),
	; Shift+Enter types the highlighted item, and every other shifted key
	; closes the menu so a capital letter never lands on the live selection.
	shifted := Map()
	shifted.CaseSense := "Off"
	for key, action in keys {
		if (SubStr(key, 1, 1) = "^" || action = "move-up" || action = "move-down" || action = "move-left" || action = "move-right")
			continue
		if (action = "activate")
			shifted["+" key] := "activate-type"
		else if (action = "close" || action = "protect")
			shifted["+" key] := "close"
		else
			shifted["+" key] := "type:" action
	}
	for key, action in shifted
		keys[key] := action
	return keys
}

; Selection wins; otherwise the clipboard when the fallback is on and it
; holds text; otherwise nothing.
Gui_ResolveInput(selectionText, clipboardHasText, clipboardText, fallbackEnabled) {
	if (selectionText != "")
		return Map("mode", "selection", "text", selectionText)
	if (fallbackEnabled && clipboardHasText && clipboardText != "")
		return Map("mode", "clipboard", "text", clipboardText)
	return Map("mode", "none", "text", "")
}

; "clipboard" for terminal windows (class or exe listed under [Apps]), where
; no Ctrl+C is ever sent and the clipboard is both input and output;
; "copy" for every other window.
Gui_CaptureMode(cfg, winClass, exeName) {
	classes := Config_WordSetIn(cfg, "Apps", "ClipboardOnlyClasses")
	exes := Config_WordSetIn(cfg, "Apps", "ClipboardOnlyExes")
	if ((winClass != "" && classes.Has(winClass)) || (exeName != "" && exes.Has(exeName)))
		return "clipboard"
	return "copy"
}

; Move the top-left corner x,y so a w x h window (physical pixels) lies
; inside the rectangle left,top,right,bottom. Pure: the Gui code supplies the
; monitor's work area, chosen by Gui_MonitorWorkAreaFor.
Gui_ClampToRect(&x, &y, w, h, left, top, right, bottom) {
	if (x + w > right)
		x := right - w
	if (y + h > bottom)
		y := bottom - h
	if (x < left)
		x := left
	if (y < top)
		y := top
}
