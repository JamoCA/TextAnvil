; Configuration: embedded defaults, ini parsing, overlay from TextAnvil.ini,
; and typed accessors. The ini is parsed by this file rather than IniRead so
; it is read as UTF-8 and so the same parser serves the embedded defaults.

; Directory that holds TextAnvil.default.ini and data\ when running from
; source. When compiled, the exe's own directory (resources are read instead,
; see Res_ReadBytes).
Config_SourceDir() {
	if (A_IsCompiled)
		return A_ScriptDir
	return RegExReplace(A_LineFile, "\\lib\\[^\\]+$", "")
}

; The shipped default ini text.
Config_DefaultText() {
	if (A_IsCompiled) {
		buf := Res_ReadBytes("DEFAULT_INI")
		return StrGet(buf.Ptr, buf.Size, "UTF-8")
	}
	return FileRead(Config_SourceDir() "\TextAnvil.default.ini", "UTF-8")
}

; Parse ini text into Map(section -> Map(key -> value)), case-insensitive.
Config_Parse(iniText) {
	cfg := Map()
	cfg.CaseSense := "Off"
	section := ""
	for rawLine in StrSplit(iniText, "`n", "`r") {
		line := Trim(rawLine, " `t")
		if (line = "" || SubStr(line, 1, 1) = ";" || SubStr(line, 1, 1) = "#")
			continue
		if (SubStr(line, 1, 1) = "[" && SubStr(line, -1) = "]") {
			section := Trim(SubStr(line, 2, -1), " `t")
			if (!cfg.Has(section)) {
				m := Map()
				m.CaseSense := "Off"
				cfg[section] := m
			}
			continue
		}
		eq := InStr(line, "=")
		if (!eq || section = "")
			continue
		key := Trim(SubStr(line, 1, eq - 1), " `t")
		value := SubStr(line, eq + 1)
		; a trailing comment (whitespace then ; or #) is not part of the value
		value := Trim(RegExReplace(value, "\s+[;#].*$", ""), " `t")
		if (key = "")
			continue
		cfg[section][key] := value
	}
	return cfg
}

Config_Defaults() {
	return Config_Parse(Config_DefaultText())
}

; Defaults overlaid with the ini at path (if it exists and can be read).
Config_Load(path := "") {
	cfg := Config_Defaults()
	if (path = "" || !FileExist(path))
		return cfg
	try {
		fileCfg := Config_Parse(FileRead(path, "UTF-8"))
	} catch {
		return cfg
	}
	for section, keys in fileCfg {
		if (!cfg.Has(section)) {
			m := Map()
			m.CaseSense := "Off"
			cfg[section] := m
		}
		for key, value in keys
			cfg[section][key] := value
	}
	return cfg
}

Config_Get(cfg, section, key, default := "") {
	if (cfg.Has(section) && cfg[section].Has(key))
		return cfg[section][key]
	return default
}

Config_Bool(cfg, section, key, default := false) {
	value := Config_Get(cfg, section, key, "")
	if (value = "")
		return default
	return InStr("|1|true|yes|on|", "|" StrLower(value) "|") ? true : false
}

; Space-separated word list from [TitleCase] <key> as a case-insensitive set.
Config_WordSet(cfg, key) {
	return Config_WordSetIn(cfg, "TitleCase", key)
}

; Space-separated word list from any section as a case-insensitive set.
Config_WordSetIn(cfg, section, key) {
	set := Map()
	set.CaseSense := "Off"
	for word in StrSplit(Config_Get(cfg, section, key, ""), " ", "`t") {
		if (word != "")
			set[word] := true
	}
	return set
}

; Column groups from [Menu] Columns: "case,code | cleanup,special,output | list"
; becomes [["case","code"],["cleanup","special","output"]], lowercase,
; trimmed, empties dropped.
Config_MenuColumns(cfg) {
	cols := []
	for rawCol in StrSplit(Config_Get(cfg, "Menu", "Columns", ""), "|") {
		names := []
		for raw in StrSplit(rawCol, ",") {
			name := StrLower(Trim(raw, " `t"))
			if (name != "")
				names.Push(name)
		}
		if (names.Length)
			cols.Push(names)
	}
	return cols
}

; Ids to leave out of the menu, from [Menu] Hide (commas or spaces), as a
; case-insensitive set.
Config_MenuHide(cfg) {
	set := Map()
	set.CaseSense := "Off"
	for raw in StrSplit(Config_Get(cfg, "Menu", "Hide", ""), [",", " ", "`t"]) {
		id := Trim(raw, " `t")
		if (id != "")
			set[id] := true
	}
	return set
}

; Every key of a parsed Map as "Section.Key" strings.
Config_AllKeys(cfg) {
	keys := []
	for section, pairs in cfg {
		for key, value in pairs
			keys.Push(section "." key)
	}
	return keys
}

; Rewrite the owned keys of an ini text in place (spec 2026-10-26 section
; 7.5). ownedKeys is an Array of "Section.Key"; each takes the value from
; cfg[Section][Key]. The first matching line in its section gets the new
; value (its key spelling and trailing comment kept); a missing key is
; appended at the end of its section; a missing section is appended at the
; end of the file. Every other line is untouched. The line ending is the
; text's first one, LF when it has none; the result ends with one.
Config_WriteText(iniText, cfg, ownedKeys) {
	eol := InStr(iniText, "`r`n") ? "`r`n" : (InStr(iniText, "`n") ? "`n" : (InStr(iniText, "`r") ? "`r" : "`n"))
	lines := StrSplit(StrReplace(StrReplace(iniText, "`r`n", "`n"), "`r", "`n"), "`n")
	if (lines.Length && lines[lines.Length] = "")
		lines.Pop()
	; wanted: section -> ordered list of [key, value] still to write
	wanted := Map()
	wanted.CaseSense := "Off"
	sectionOrder := []
	for owned in ownedKeys {
		dot := InStr(owned, ".")
		if (!dot)
			continue
		section := SubStr(owned, 1, dot - 1)
		key := SubStr(owned, dot + 1)
		if (!cfg.Has(section) || !cfg[section].Has(key))
			continue
		if (!wanted.Has(section)) {
			wanted[section] := []
			sectionOrder.Push(section)
		}
		wanted[section].Push([key, cfg[section][key]])
	}
	out := []
	section := ""
	for line in lines {
		trimmed := Trim(line, " `t")
		if (SubStr(trimmed, 1, 1) = "[" && SubStr(trimmed, -1) = "]") {
			; a new header: first append what the previous section still needs
			Config_AppendPending(out, wanted, section)
			section := Trim(SubStr(trimmed, 2, -1), " `t")
			out.Push(line)
			continue
		}
		; the same split the parser applies: a comment starts at whitespace
		; followed by ; or #, so a # or ; glued to the value belongs to it
		if (section != "" && wanted.Has(section) && RegExMatch(line, "^(\s*)([^=;#\[][^=]*?)(\s*=\s*)(.*)$", &m)) {
			key := Trim(m[2], " `t")
			comment := ""
			if (RegExMatch(m[4], "^(.*?)(\s+[;#].*)$", &cm))
				comment := cm[2]
			replaced := false
			for i, pair in wanted[section] {
				if (pair[1] = key) {
					out.Push(m[1] m[2] m[3] pair[2] comment)
					wanted[section].RemoveAt(i)
					replaced := true
					break
				}
			}
			if (replaced)
				continue
		}
		out.Push(line)
	}
	Config_AppendPending(out, wanted, section)
	for sec in sectionOrder {
		if (wanted[sec].Length) {
			if (out.Length && out[out.Length] != "")
				out.Push("")
			out.Push("[" sec "]")
			Config_AppendPending(out, wanted, sec)
		}
	}
	return StrJoin(out, eol) eol
}

; Append the pending key=value lines of a section before the blank line
; (if any) that separates it from the next header.
Config_AppendPending(out, wanted, section) {
	if (section = "" || !wanted.Has(section) || !wanted[section].Length)
		return
	blanks := 0
	while (out.Length && out[out.Length] = "") {
		out.Pop()
		blanks += 1
	}
	for pair in wanted[section]
		out.Push(pair[1] "=" pair[2])
	wanted[section] := []
	loop blanks
		out.Push("")
}

; Write the owned keys into the ini at path, creating it from the shipped
; defaults when missing. UTF-8 without BOM. Throws when the file cannot be
; written.
Config_Write(path, cfg, ownedKeys) {
	text := FileExist(path) ? FileRead(path, "UTF-8") : Config_DefaultText()
	out := Config_WriteText(text, cfg, ownedKeys)
	f := FileOpen(path, "w", "UTF-8-RAW")
	f.Write(out)
	f.Close()
}

; Ordered menu ids (and "-" separators) from [Menu] Items.
Config_MenuItems(cfg) {
	items := []
	for raw in StrSplit(Config_Get(cfg, "Menu", "Items", ""), ",") {
		id := Trim(raw, " `t")
		if (id != "")
			items.Push(id)
	}
	return items
}
