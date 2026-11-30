; Special group (spec sections 8.5 and 10): pseudolocalize, one-letter
; pseudolocalize, de-pseudolocalize, and zero-width tools. The character
; table is makePseudoTable() from the author's ColdFusion TextTransform.cfc,
; written as code points (ASCII-only source).

; base code point -> Array of look-alike variant code points
Pseudo_Table() {
	static table := ""
	if (IsObject(table))
		return table
	table := Map()
	table[65] := [192, 193, 194, 195, 196, 197, 256, 258, 260, 506, 512, 514]
	table[66] := [223, 385, 579, 665]
	table[67] := [262, 264, 266, 268]
	table[68] := [270, 272, 393, 394]
	table[69] := [274, 276, 278, 280, 282, 516, 518]
	table[70] := [401]
	table[71] := [284, 286, 288, 290]
	table[72] := [292, 294]
	table[73] := [296, 298, 300, 302, 304]
	table[74] := [309]
	table[75] := [310, 408]
	table[76] := [313, 315, 317, 319, 321]
	table[78] := [323, 325, 327, 330, 413]
	table[79] := [332, 334, 336, 416]
	table[80] := [420]
	table[81] := [490, 492]
	table[82] := [340, 342, 344, 422]
	table[83] := [346, 348, 350, 352]
	table[84] := [354, 356, 358]
	table[85] := [360, 362, 364, 366, 368, 370]
	table[87] := [372]
	table[89] := [374, 376, 435, 562, 590]
	table[90] := [377, 379, 381, 437]
	table[97] := [224, 225, 226, 227, 228, 229, 257, 259, 261, 507, 513, 515]
	table[98] := [384, 386, 387, 388, 389, 595]
	table[99] := [263, 265, 267, 269]
	table[100] := [271, 273]
	table[101] := [275, 277, 279, 281, 283, 517, 519]
	table[102] := [402]
	table[103] := [285, 287, 289, 291]
	table[104] := [293, 295]
	table[105] := [297, 299, 301, 303, 305]
	table[106] := [308]
	table[107] := [311, 312, 409]
	table[108] := [314, 316, 318, 320, 322]
	table[110] := [324, 326, 328, 329, 331, 414]
	table[111] := [333, 335, 337, 417]
	table[112] := [421, 447]
	table[113] := [491, 493, 587]
	table[114] := [341, 343, 345]
	table[115] := [347, 349, 351, 353]
	table[116] := [355, 357, 359]
	table[117] := [361, 363, 365, 367, 369, 371]
	table[119] := [373]
	table[121] := [375, 436, 563, 591]
	table[122] := [378, 380, 382, 438]
	return table
}

; variant code point -> base code point
Pseudo_ReverseTable() {
	static rev := ""
	if (IsObject(rev))
		return rev
	rev := Map()
	for base, variants in Pseudo_Table() {
		for v in variants
			rev[v] := base
	}
	return rev
}

; Map every table letter in a run of plain text (no skip spans inside).
Pseudo_MapRun(run, random, rng) {
	table := Pseudo_Table()
	out := ""
	Loop Parse run {
		cp := Ord(A_LoopField)
		if (table.Has(cp)) {
			variants := table[cp]
			idx := random ? rng.Next(1, variants.Length) : 1
			out .= Chr(variants[idx])
		} else {
			out .= A_LoopField
		}
	}
	return out
}

; Pseudolocalize, skipping {placeholders}, <tags>, &entities; and
; private-use protection placeholders.
Pseudo_Localize(text, random := false, rng := "") {
	if (random && !IsObject(rng))
		rng := Rng()
	out := ""
	pos := 1
	len := StrLen(text)
	while (pos <= len) {
		if (RegExMatch(text, "\{[^}]*\}|<[^>]*>|&[^\s;]*;|[\x{E000}-\x{F8FF}]+", &m, pos)) {
			out .= Pseudo_MapRun(SubStr(text, pos, m.Pos - pos), random, rng) m[0]
			pos := m.Pos + m.Len
		} else {
			out .= Pseudo_MapRun(SubStr(text, pos), random, rng)
			break
		}
	}
	return out
}

; One randomly chosen letter per word (two or more characters, no protected
; token) is replaced by its first variant; the first occurrence of that letter
; in the word is the one replaced, as in the ColdFusion original.
Pseudo_OneLetter(text, rng) {
	table := Pseudo_Table()
	out := ""
	pos := 1
	while (RegExMatch(text, "\S+", &m, pos)) {
		out .= SubStr(text, pos, m.Pos - pos)
		word := m[0]
		if (StrLen(word) > 1 && !RegExMatch(word, "[\x{E000}-\x{F8FF}]")) {
			letter := SubStr(word, rng.Next(1, StrLen(word)), 1)
			cp := Ord(letter)
			if (table.Has(cp)) {
				at := InStr(word, letter, true)
				word := SubStr(word, 1, at - 1) Chr(table[cp][1]) SubStr(word, at + 1)
			}
		}
		out .= word
		pos := m.Pos + m.Len
	}
	return out SubStr(text, pos)
}

; Reverse mapping: any variant becomes its base letter.
Pseudo_Remove(text) {
	if (!RegExMatch(text, "[^\x00-\x7F]"))
		return text
	rev := Pseudo_ReverseTable()
	out := ""
	Loop Parse text {
		cp := Ord(A_LoopField)
		out .= rev.Has(cp) ? Chr(rev[cp]) : A_LoopField
	}
	return out
}

TF_pseudo(text, ctx) {
	return Pseudo_Localize(text, ctx["random"], Rng(ctx["seed"]))
}

TF_pseudo1(text, ctx) {
	return Pseudo_OneLetter(text, Rng(ctx["seed"]))
}

TF_depseudo(text, ctx) {
	return Pseudo_Remove(text)
}

; U+200B between every pair of adjacent letters or digits in any script, so
; pseudolocalized (accented) text gets them too. A combining mark counts as
; the tail of its base letter: the space goes after it, never before it.
TF_zerowidth(text, ctx) {
	return RegExReplace(text, "(?<=[\p{L}\p{N}\p{M}])(?=[\p{L}\p{N}])", Chr(0x200B))
}

TF_stripzerowidth(text, ctx) {
	return RegExReplace(text, "[\x{200B}\x{200C}\x{200D}\x{2060}\x{FEFF}]", "")
}
