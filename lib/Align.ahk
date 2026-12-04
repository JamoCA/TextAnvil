; Align group transforms: line up the selected lines on an operator or on
; whitespace columns, like the VS Code "Alignment" extension. Registered with
; protection off, because a protected URL's placeholder is not as wide as the
; URL and the columns would come out wrong.
;
; Alignment on an operator works in passes. A pass finds, on every line that
; is still taking part, the first configured operator at or after that line's
; start column. The operator most lines have (ties: earliest in [Align] Chars)
; is the one aligned; lines that found a different operator, or none, drop out.
; Text left of the operator is trimmed and padded so every operator lands in
; one column (columns count from the start of the line, indentation included),
; and the text after it starts SpaceAfter spaces later. "Align on operator"
; keeps making passes until no line has another operator after the last
; aligned column; "Align on first operator" makes one. Lines without an
; operator, and blank lines, are left alone.

Align_DefaultChars() {
	return ":= :: === == => != <= >= += -= *= /= -> = :"
}

Align_Pad(n) {
	s := ""
	loop Max(0, n)
		s .= " "
	return s
}

; [Align] settings as Map(ops, rank, noSpace, before, after). ops is longest
; first, so the longest operator wins where several start at one position;
; rank is each operator's place in the configured list.
Align_Settings(ctx) {
	cfg := ctx["config"]
	ops := []
	rank := Map()
	for tok in StrSplit(Config_Get(cfg, "Align", "Chars", Align_DefaultChars()), [" ", "`t"]) {
		if (tok != "" && !rank.Has(tok)) {
			ops.Push(tok)
			rank[tok] := ops.Length
		}
	}
	noSpace := Map()
	for tok in StrSplit(Config_Get(cfg, "Align", "NoSpaceBefore", ": ::"), [" ", "`t"]) {
		if (tok != "")
			noSpace[tok] := true
	}
	return Map("ops", Lists_Sort(ops, (a, b) => StrLen(b) - StrLen(a)), "rank", rank, "noSpace", noSpace
		, "before", Align_Int(cfg, "SpaceBefore", 1), "after", Align_Int(cfg, "SpaceAfter", 1))
}

; A whole number from 0 to 8, else the default.
Align_Int(cfg, key, default) {
	v := Config_Get(cfg, "Align", key, "")
	return (IsInteger(v) && Integer(v) >= 0 && Integer(v) <= 8) ? Integer(v) : default
}

; Map(pos, op) for the earliest operator at or after start, or "".
Align_Find(line, start, ops) {
	best := ""
	bestPos := 0
	for op in ops {
		p := InStr(line, op, true, start)
		if (p && (!bestPos || p < bestPos)) {
			bestPos := p
			best := op
		}
	}
	return bestPos ? Map("pos", bestPos, "op", best) : ""
}

Align_Run(lines, s, once) {
	out := lines.Clone()
	start := []
	for line in lines
		start.Push(Lists_IsBlank(line) ? 0 : 1)
	loop {
		found := Map()
		counts := Map()
		for i, line in out {
			if (!start[i])
				continue
			m := Align_Find(line, start[i], s["ops"])
			if (m == "") {
				start[i] := 0
				continue
			}
			found[i] := m
			counts[m["op"]] := (counts.Has(m["op"]) ? counts[m["op"]] : 0) + 1
		}
		if (!found.Count)
			break
		best := ""
		for op, c in counts {
			if (best == "" || c > counts[best] || (c = counts[best] && s["rank"][op] < s["rank"][best]))
				best := op
		}
		parts := []
		maxLeft := 0
		for i, m in found {
			if (m["op"] != best) {
				start[i] := 0
				continue
			}
			left := RTrim(SubStr(out[i], 1, m["pos"] - 1), " `t")
			right := LTrim(SubStr(out[i], m["pos"] + StrLen(best)), " `t")
			parts.Push([i, left, right])
			maxLeft := Max(maxLeft, StrLen(left))
		}
		sb := s["noSpace"].Has(best) ? 0 : s["before"]
		for part in parts {
			i := part[1]
			newLine := part[2] Align_Pad(maxLeft - StrLen(part[2]) + sb) best
			if (part[3] == "") {
				start[i] := 0
			} else {
				newLine .= Align_Pad(s["after"]) part[3]
				start[i] := maxLeft + sb + StrLen(best) + s["after"] + 1
			}
			out[i] := newLine
		}
		if (once)
			break
	}
	return out
}

; A selection made from the first character of the first line leaves that
; line's indentation outside the selection, so it arrives with none while the
; later lines keep theirs. When the first line has no indentation and every
; other non-blank line is indented at least as much as the least indented of
; them, that indentation is returned (else ""): the caller measures the first
; line as if it had it, and takes it off again afterward.
Align_LostIndent(lines) {
	if (lines.Length < 2 || Lists_IsBlank(lines[1]) || RegExMatch(lines[1], "^[ \t]"))
		return ""
	indents := []
	for i, line in lines {
		if (i = 1 || Lists_IsBlank(line))
			continue
		RegExMatch(line, "^[ \t]*", &im)
		if (im[0] == "")
			return ""
		indents.Push(im[0])
	}
	if (!indents.Length)
		return ""
	least := indents[1]
	for ind in indents {
		if (StrLen(ind) < StrLen(least))
			least := ind
	}
	for ind in indents {
		if (SubStr(ind, 1, StrLen(least)) != least)
			return ""
	}
	return least
}

; fn(lines) -> lines, with the first line's lost indentation put back for the
; duration (see Align_LostIndent).
Align_Apply(lines, fn) {
	w := Align_LostIndent(lines)
	if (w == "")
		return fn(lines)
	work := lines.Clone()
	work[1] := w work[1]
	out := fn(work)
	if (SubStr(out[1], 1, StrLen(w)) == w)
		out[1] := SubStr(out[1], StrLen(w) + 1)
	return out
}

TF_alignall(text, ctx) {
	s := Align_Settings(ctx)
	return Lists_Each(text, (lines) => Align_Apply(lines, (l) => Align_Run(l, s, false)))
}

TF_alignfirst(text, ctx) {
	s := Align_Settings(ctx)
	return Lists_Each(text, (lines) => Align_Apply(lines, (l) => Align_Run(l, s, true)))
}

; Every run of spaces and tabs between words becomes the padding that makes
; each word start in the same column on every line; indentation is kept.
; Words are split at whitespace, so a quoted string with spaces is several.
TF_alignspaces(text, ctx) {
	return Lists_Each(text, (lines) => Align_Apply(lines, Align_Columns))
}

Align_Columns(lines) {
	rows := []
	pos := []
	out := []
	maxCols := 0
	for line in lines {
		RegExMatch(line, "^[ \t]*", &im)
		indent := im[0]
		toks := []
		for tok in StrSplit(SubStr(line, StrLen(indent) + 1), [" ", "`t"]) {
			if (tok != "")
				toks.Push(tok)
		}
		rows.Push(toks)
		pos.Push(StrLen(indent))
		out.Push(indent)
		maxCols := Max(maxCols, toks.Length)
	}
	loop maxCols {
		k := A_Index
		target := 0
		for i, toks in rows {
			if (toks.Length >= k)
				target := Max(target, pos[i] + StrLen(toks[k]))
		}
		for i, toks in rows {
			if (toks.Length < k)
				continue
			out[i] .= toks[k]
			if (toks.Length > k)
				out[i] .= Align_Pad(target - pos[i] - StrLen(toks[k]) + 1)
			pos[i] := target + 1
		}
	}
	return out
}
