; Help, quick start, about, and license pages (spec 2026-10-26 section 8).
; Pages are plain text with a four-item markup: a line starting "# " is a
; heading, "## " a subheading, "- " a bullet, a line of "---" a rule;
; everything else is a paragraph and blank lines separate paragraphs.
; [[Hotkeys.Menu]], [[Hotkeys.Gesture]], [[Version]], [[Copyright]], [[Url]],
; and [[Site]] are substituted. Pages ship as RCDATA resources when compiled and
; are read from docs\help beside the source otherwise. The rendering is an
; ASCII RTF string for a RichEdit control, so no browser component is needed.

; Raw text of "quickstart", "help", "about", or "license".
Help_PageText(name) {
	key := StrLower(name)
	if (A_IsCompiled) {
		buf := Res_ReadBytes(StrUpper(key) "_TXT")
		return StrGet(buf.Ptr, buf.Size, "UTF-8")
	}
	if (key = "license")
		return FileRead(Config_SourceDir() "\LICENSE", "UTF-8")
	return FileRead(Config_SourceDir() "\docs\help\" key ".txt", "UTF-8")
}

Help_Substitute(text, cfg) {
	text := StrReplace(text, "[[Hotkeys.Menu]]", Hotkey_Human(Config_Get(cfg, "Hotkeys", "Menu", "")))
	text := StrReplace(text, "[[Hotkeys.Gesture]]", Hotkey_Human(Config_Get(cfg, "Hotkeys", "Gesture", "")))
	text := StrReplace(text, "[[Version]]", TA_VERSION)
	text := StrReplace(text, "[[Copyright]]", TA_COPYRIGHT)
	text := StrReplace(text, "[[Url]]", TA_URL)
	text := StrReplace(text, "[[Site]]", TA_SITE)
	return text
}

; Blocks: Array of Map("kind", heading|sub|bullet|rule|para, "text").
; Consecutive plain lines join into one paragraph with single spaces.
Help_Parse(text) {
	blocks := []
	para := ""
	flush := 0
	for rawLine in StrSplit(text, "`n", "`r") {
		line := RTrim(rawLine, " `t")
		kind := ""
		body := ""
		if (line = "")
			kind := "blank"
		else if (SubStr(line, 1, 3) = "## ") {
			kind := "sub"
			body := Trim(SubStr(line, 4), " `t")
		} else if (SubStr(line, 1, 2) = "# ") {
			kind := "heading"
			body := Trim(SubStr(line, 3), " `t")
		} else if (SubStr(line, 1, 2) = "- ") {
			kind := "bullet"
			body := Trim(SubStr(line, 3), " `t")
		} else if (RegExMatch(line, "^---+$"))
			kind := "rule"
		if (kind = "") {
			para .= (para != "" ? " " : "") Trim(line, " `t")
			continue
		}
		if (para != "") {
			blocks.Push(Map("kind", "para", "text", para))
			para := ""
		}
		if (kind != "blank")
			blocks.Push(Map("kind", kind, "text", body))
	}
	if (para != "")
		blocks.Push(Map("kind", "para", "text", para))
	return blocks
}

; Heading and subheading texts in order (the Jump to list).
Help_Headings(blocks) {
	out := []
	for b in blocks {
		if (b["kind"] = "heading" || b["kind"] = "sub")
			out.Push(b["text"])
	}
	return out
}

; Escape a run of text for RTF: backslash, braces. The pages are ASCII, so
; no \uN escapes are needed; a substituted value above 0x7F is written as
; \uN with a "?" fallback anyway.
Help_RtfEscape(text) {
	out := ""
	Loop Parse text {
		c := A_LoopField
		code := Ord(c)
		if (c = "\" || c = "{" || c = "}")
			out .= "\" c
		else if (code > 127)
			out .= "\u" code "?"
		else
			out .= c
	}
	return out
}

; The whole page as RTF. Body 9 pt (\fs18), headings 12 pt bold,
; subheadings 10 pt bold, bullets with a hanging indent, rules as a bottom
; border on an empty paragraph.
Help_Rtf(blocks) {
	rtf := "{\rtf1\ansi\deff0{\fonttbl{\f0\fswiss Segoe UI;}}"
	for b in blocks {
		text := Help_RtfEscape(b["text"])
		if (b["kind"] = "heading")
			rtf .= "\pard\sb240\sa120\b\fs24 " text "\b0\fs18\par"
		else if (b["kind"] = "sub")
			rtf .= "\pard\sb160\sa80\b\fs20 " text "\b0\fs18\par"
		else if (b["kind"] = "bullet")
			rtf .= "\pard\li360\fi-360\sa60\fs18\bullet\tab " text "\par"
		else if (b["kind"] = "rule")
			rtf .= "\pard\brdrb\brdrs\brdrw10\brsp20\sa120\par"
		else
			rtf .= "\pard\sa120\fs18 " text "\par"
	}
	return rtf "}"
}

; The ids named in the "Every item" section of the help page, as a
; case-insensitive Map, from bullets of the form "- id - Label: ...".
Help_CatalogIds(helpText) {
	ids := Map()
	ids.CaseSense := "Off"
	inSection := false
	for rawLine in StrSplit(helpText, "`n", "`r") {
		line := Trim(rawLine, " `t")
		if (SubStr(line, 1, 2) = "# ")
			inSection := (Trim(SubStr(line, 3), " `t") = "Every item")
		if (inSection && RegExMatch(line, "^- (\w+) - ", &m))
			ids[m[1]] := true
	}
	return ids
}

; Character offset of every heading and subheading in the RichEdit text
; that Help_Rtf produces: each block ends in one paragraph break, a bullet
; adds the bullet character and a tab, a rule is a break alone.
Help_HeadingOffsets(blocks) {
	out := []
	pos := 0
	for b in blocks {
		if (b["kind"] = "heading" || b["kind"] = "sub")
			out.Push([b["text"], pos])
		pos += Help_BlockLength(b)
	}
	return out
}

Help_BlockLength(b) {
	if (b["kind"] = "rule")
		return 1
	if (b["kind"] = "bullet")
		return StrLen(b["text"]) + 3
	return StrLen(b["text"]) + 1
}

; The length of the rendered text, for checking the offset model.
Help_TextLength(blocks) {
	n := 0
	for b in blocks
		n += Help_BlockLength(b)
	return n
}
