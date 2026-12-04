; List group transforms: operate on a block of text as a list of lines.
; Sorting, de-duplicating, filtering, counting, numbering, and joining or
; splitting on commas. Registered with protection off (see Transforms_Catalog):
; the protection placeholders are one-per-occurrence, so with it on two
; identical URLs would never compare equal and URLs would sort by token.
;
; Line endings: the output uses the input's line break (CRLF if the input has
; any CRLF, else LF, else CR) and keeps a trailing line break if there was one.

; Map(lines, Array of strings, eol, trail). Empty text has no lines.
Lists_Parse(text) {
	p := Map("lines", [], "eol", "`n", "trail", false)
	if (text == "")
		return p
	if (InStr(text, "`r`n"))
		p["eol"] := "`r`n"
	else if (InStr(text, "`n"))
		p["eol"] := "`n"
	else if (InStr(text, "`r"))
		p["eol"] := "`r"
	s := StrReplace(StrReplace(text, "`r`n", "`n"), "`r", "`n")
	arr := StrSplit(s, "`n")
	if (arr.Length > 1 && arr[arr.Length] == "") {
		arr.Pop()
		p["trail"] := true
	}
	p["lines"] := arr
	return p
}

Lists_Build(p, lines) {
	if (!lines.Length)
		return ""
	return StrJoin(lines, p["eol"]) (p["trail"] ? p["eol"] : "")
}

; Parse, run fn(linesArray) -> Array, rebuild.
Lists_Each(text, fn) {
	p := Lists_Parse(text)
	return Lists_Build(p, fn(p["lines"]))
}

; Stable bottom-up merge sort; cmp(a, b) returns negative, zero, or positive.
Lists_Sort(arr, cmp) {
	n := arr.Length
	if (n < 2)
		return arr.Clone()
	src := arr.Clone()
	dst := []
	dst.Length := n
	width := 1
	while (width < n) {
		i := 1
		while (i <= n) {
			mid := Min(i + width, n + 1)
			hi := Min(i + 2 * width, n + 1)
			a := i
			b := mid
			k := i
			while (a < mid && b < hi) {
				if (cmp(src[b], src[a]) < 0) {
					dst[k] := src[b]
					b += 1
				} else {
					dst[k] := src[a]
					a += 1
				}
				k += 1
			}
			while (a < mid) {
				dst[k] := src[a]
				a += 1
				k += 1
			}
			while (b < hi) {
				dst[k] := src[b]
				b += 1
				k += 1
			}
			i += 2 * width
		}
		swap := src
		src := dst
		dst := swap
		width *= 2
	}
	return src
}

; Code point order: capitals sort before lowercase.
Lists_CmpCase(a, b) {
	return StrCompare(a, b, true)
}

; Case-insensitive using the user's locale, so accented letters sort next to
; their base letter.
Lists_CmpNoCase(a, b) {
	return StrCompare(a, b, "Locale")
}

; Windows Explorer order: digit runs compare as numbers, so file2 < file10.
Lists_CmpNatural(a, b) {
	return DllCall("shlwapi\StrCmpLogicalW", "WStr", a, "WStr", b, "Int")
}

; Lines that are empty or only spaces and tabs.
Lists_IsBlank(line) {
	return Trim(line, " `t") == ""
}

; Occurrence count per line (case-sensitive) and the lines in first-seen order.
Lists_Tally(lines, &counts, &order) {
	counts := Map()
	order := []
	for line in lines {
		if (counts.Has(line)) {
			counts[line] += 1
		} else {
			counts[line] := 1
			order.Push(line)
		}
	}
}

Lists_Dedupe(lines, noCase) {
	seen := Map()
	seen.CaseSense := noCase ? "Off" : "On"
	out := []
	for line in lines {
		if (!seen.Has(line)) {
			seen[line] := true
			out.Push(line)
		}
	}
	return out
}

TF_sort(text, ctx) {
	return Lists_Each(text, (lines) => Lists_Sort(lines, Lists_CmpCase))
}

TF_sortnocase(text, ctx) {
	return Lists_Each(text, (lines) => Lists_Sort(lines, Lists_CmpNoCase))
}

TF_sortdesc(text, ctx) {
	return Lists_Each(text, (lines) => Lists_Sort(lines, (a, b) => Lists_CmpNoCase(b, a)))
}

TF_sortnat(text, ctx) {
	return Lists_Each(text, (lines) => Lists_Sort(lines, Lists_CmpNatural))
}

TF_reverse(text, ctx) {
	return Lists_Each(text, Lists_Reverse)
}

Lists_Reverse(lines) {
	out := []
	i := lines.Length
	while (i >= 1) {
		out.Push(lines[i])
		i -= 1
	}
	return out
}

; Fisher-Yates with the seedable Rng, so --seed reproduces a shuffle.
TF_shuffle(text, ctx) {
	rng := Rng(ctx["seed"])
	return Lists_Each(text, (lines) => Lists_Shuffle(lines, rng))
}

Lists_Shuffle(lines, rng) {
	out := lines.Clone()
	i := out.Length
	while (i >= 2) {
		j := rng.Next(1, i)
		held := out[i]
		out[i] := out[j]
		out[j] := held
		i -= 1
	}
	return out
}

; Each distinct line once, at its first position. Exact match: a line with a
; trailing space is a different line (run Trim each line first to ignore that).
TF_dedupe(text, ctx) {
	return Lists_Each(text, (lines) => Lists_Dedupe(lines, false))
}

TF_dedupenocase(text, ctx) {
	return Lists_Each(text, (lines) => Lists_Dedupe(lines, true))
}

; Lines that occur more than once, each shown once at its first position.
TF_dupesonly(text, ctx) {
	return Lists_Each(text, Lists_DupesOnly)
}

Lists_DupesOnly(lines) {
	Lists_Tally(lines, &counts, &order)
	out := []
	for line in order {
		if (counts[line] > 1)
			out.Push(line)
	}
	return out
}

; Drops lines that are empty or only spaces and tabs.
TF_blanks(text, ctx) {
	return Lists_Each(text, Lists_DropBlanks)
}

Lists_DropBlanks(lines) {
	out := []
	for line in lines {
		if (!Lists_IsBlank(line))
			out.Push(line)
	}
	return out
}

; "count<TAB>line" for each distinct line, most frequent first, ties in
; first-seen order. The tab pastes into a spreadsheet as two columns.
TF_countdupes(text, ctx) {
	return Lists_Each(text, Lists_CountDupes)
}

Lists_CountDupes(lines) {
	Lists_Tally(lines, &counts, &order)
	ranked := Lists_Sort(order, (a, b) => counts[b] - counts[a])
	out := []
	for line in ranked
		out.Push(counts[line] "`t" line)
	return out
}

; The number of lines, as the whole result. A trailing line break does not
; add a line.
TF_countlines(text, ctx) {
	return String(Lists_Parse(text)["lines"].Length)
}

; "1. first", "2. second", and so on; blank lines are numbered too.
TF_numberlines(text, ctx) {
	return Lists_Each(text, Lists_Number)
}

Lists_Number(lines) {
	out := []
	for i, line in lines
		out.Push(i ". " line)
	return out
}

; ---------------------------------------------- settings-driven transforms
; These read the [Lists] section of the ini (ctx["config"]); the menu has no
; place to type a value, so the delimiter, the wrapper, and the width are
; settings. Values are trimmed by the ini parser, so a leading or trailing
; space is written \s; \t is a tab, \n a line break, \\ a backslash.

; Turn \s \t \n \\ in an ini value into the characters they stand for.
Lists_Unescape(value) {
	out := ""
	i := 1
	n := StrLen(value)
	while (i <= n) {
		c := SubStr(value, i, 1)
		if (c = "\" && i < n) {
			e := SubStr(value, i + 1, 1)
			if (e = "s") {
				out .= " "
				i += 2
				continue
			}
			if (e = "t") {
				out .= "`t"
				i += 2
				continue
			}
			if (e = "n") {
				out .= "`n"
				i += 2
				continue
			}
			if (e = "\") {
				out .= "\"
				i += 2
				continue
			}
		}
		out .= c
		i += 1
	}
	return out
}

; [Lists] Delimiter, default a comma and a space.
Lists_Delimiter(ctx) {
	return Lists_Unescape(Config_Get(ctx["config"], "Lists", "Delimiter", ",\s"))
}

; [Lists] WrapWith and WrapWithEnd as [open, close]; an empty or missing
; WrapWithEnd means the same text on both sides (quotes).
Lists_Wrapper(ctx) {
	cfg := ctx["config"]
	open := Lists_Unescape(Config_Get(cfg, "Lists", "WrapWith", Chr(34)))
	close := Config_Get(cfg, "Lists", "WrapWithEnd", "")
	return [open, close = "" ? open : Lists_Unescape(close)]
}

; [Lists] WrapWidth: a whole number of 2 or more, else 72.
Lists_Width(ctx) {
	w := Config_Get(ctx["config"], "Lists", "WrapWidth", "72")
	return (IsInteger(w) && Integer(w) >= 2) ? Integer(w) : 72
}

; Non-blank lines, trimmed of spaces and tabs.
Lists_Items(lines) {
	out := []
	for line in lines {
		if (!Lists_IsBlank(line))
			out.Push(Trim(line, " `t"))
	}
	return out
}

; Non-blank lines on one line, separated by [Lists] Delimiter.
TF_join(text, ctx) {
	return StrJoin(Lists_Items(Lists_Parse(text)["lines"]), Lists_Delimiter(ctx))
}

; Cut each line at [Lists] Delimiter into one item per line; items are
; trimmed and empty items dropped. The delimiter is matched without its
; surrounding spaces, so ", " splits "a,b" and "a, b" alike; a delimiter that
; is only whitespace splits at every run of spaces and tabs.
TF_split(text, ctx) {
	sep := Lists_Delimiter(ctx)
	return Lists_Each(text, (lines) => Lists_Split(lines, sep))
}

Lists_Split(lines, sep) {
	core := Trim(sep, " `t")
	out := []
	for line in lines {
		if (sep == "") {
			out.Push(line)
			continue
		}
		for piece in (core != "" ? StrSplit(line, core) : StrSplit(line, [" ", "`t"])) {
			item := Trim(piece, " `t")
			if (item != "")
				out.Push(item)
		}
	}
	return out
}

; Each non-blank line, trimmed, between [Lists] WrapWith and WrapWithEnd.
TF_surround(text, ctx) {
	w := Lists_Wrapper(ctx)
	return Lists_Each(text, (lines) => Lists_Surround(lines, w))
}

Lists_Surround(lines, w) {
	out := []
	for line in lines {
		out.Push(Lists_IsBlank(line) ? line : w[1] Trim(line, " `t") w[2])
	}
	return out
}

; Surround, then join: a quoted, delimited list on one line.
TF_surroundjoin(text, ctx) {
	w := Lists_Wrapper(ctx)
	return StrJoin(Lists_Surround(Lists_Items(Lists_Parse(text)["lines"]), w), Lists_Delimiter(ctx))
}

; Break each line longer than [Lists] WrapWidth at spaces. A line that fits
; is untouched; a wrapped line keeps its indentation on every piece, and its
; runs of spaces become single spaces. A word longer than the width is left
; whole. Lines are never joined, so paragraphs and lists keep their shape.
TF_hardwrap(text, ctx) {
	width := Lists_Width(ctx)
	return Lists_Each(text, (lines) => Lists_WrapAll(lines, width))
}

Lists_WrapAll(lines, width) {
	out := []
	for line in lines {
		for piece in Lists_WrapLine(line, width)
			out.Push(piece)
	}
	return out
}

Lists_WrapLine(line, width) {
	if (StrLen(line) <= width)
		return [line]
	RegExMatch(line, "^[ \t]*", &im)
	indent := im[0]
	cur := indent
	started := false
	out := []
	for word in StrSplit(SubStr(line, StrLen(indent) + 1), [" ", "`t"]) {
		if (word == "")
			continue
		if (!started) {
			cur .= word
			started := true
		} else if (StrLen(cur) + 1 + StrLen(word) <= width) {
			cur .= " " word
		} else {
			out.Push(cur)
			cur := indent word
		}
	}
	out.Push(cur)
	return out
}
