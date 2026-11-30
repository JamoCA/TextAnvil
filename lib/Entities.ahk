; HTML entity decoding: numeric (&#39; &#x2019;) and the HTML 4.01 named set
; (252 names plus apos). Unknown names are left untouched. Names are
; case-sensitive (Eacute and eacute differ), so the table Map is too.

Html_EntityTable() {
	static table := ""
	if (IsObject(table))
		return table
	table := Map()
	; special
	table["quot"] := 34, table["amp"] := 38, table["lt"] := 60, table["gt"] := 62, table["apos"] := 39
	table["OElig"] := 338, table["oelig"] := 339, table["Scaron"] := 352, table["scaron"] := 353, table["Yuml"] := 376
	table["circ"] := 710, table["tilde"] := 732, table["ensp"] := 8194, table["emsp"] := 8195, table["thinsp"] := 8201
	table["zwnj"] := 8204, table["zwj"] := 8205, table["lrm"] := 8206, table["rlm"] := 8207
	table["ndash"] := 8211, table["mdash"] := 8212, table["lsquo"] := 8216, table["rsquo"] := 8217, table["sbquo"] := 8218
	table["ldquo"] := 8220, table["rdquo"] := 8221, table["bdquo"] := 8222, table["dagger"] := 8224, table["Dagger"] := 8225
	table["permil"] := 8240, table["lsaquo"] := 8249, table["rsaquo"] := 8250, table["euro"] := 8364
	; Latin-1
	table["nbsp"] := 160, table["iexcl"] := 161, table["cent"] := 162, table["pound"] := 163, table["curren"] := 164
	table["yen"] := 165, table["brvbar"] := 166, table["sect"] := 167, table["uml"] := 168, table["copy"] := 169
	table["ordf"] := 170, table["laquo"] := 171, table["not"] := 172, table["shy"] := 173, table["reg"] := 174
	table["macr"] := 175, table["deg"] := 176, table["plusmn"] := 177, table["sup2"] := 178, table["sup3"] := 179
	table["acute"] := 180, table["micro"] := 181, table["para"] := 182, table["middot"] := 183, table["cedil"] := 184
	table["sup1"] := 185, table["ordm"] := 186, table["raquo"] := 187, table["frac14"] := 188, table["frac12"] := 189
	table["frac34"] := 190, table["iquest"] := 191, table["Agrave"] := 192, table["Aacute"] := 193, table["Acirc"] := 194
	table["Atilde"] := 195, table["Auml"] := 196, table["Aring"] := 197, table["AElig"] := 198, table["Ccedil"] := 199
	table["Egrave"] := 200, table["Eacute"] := 201, table["Ecirc"] := 202, table["Euml"] := 203, table["Igrave"] := 204
	table["Iacute"] := 205, table["Icirc"] := 206, table["Iuml"] := 207, table["ETH"] := 208, table["Ntilde"] := 209
	table["Ograve"] := 210, table["Oacute"] := 211, table["Ocirc"] := 212, table["Otilde"] := 213, table["Ouml"] := 214
	table["times"] := 215, table["Oslash"] := 216, table["Ugrave"] := 217, table["Uacute"] := 218, table["Ucirc"] := 219
	table["Uuml"] := 220, table["Yacute"] := 221, table["THORN"] := 222, table["szlig"] := 223, table["agrave"] := 224
	table["aacute"] := 225, table["acirc"] := 226, table["atilde"] := 227, table["auml"] := 228, table["aring"] := 229
	table["aelig"] := 230, table["ccedil"] := 231, table["egrave"] := 232, table["eacute"] := 233, table["ecirc"] := 234
	table["euml"] := 235, table["igrave"] := 236, table["iacute"] := 237, table["icirc"] := 238, table["iuml"] := 239
	table["eth"] := 240, table["ntilde"] := 241, table["ograve"] := 242, table["oacute"] := 243, table["ocirc"] := 244
	table["otilde"] := 245, table["ouml"] := 246, table["divide"] := 247, table["oslash"] := 248, table["ugrave"] := 249
	table["uacute"] := 250, table["ucirc"] := 251, table["uuml"] := 252, table["yacute"] := 253, table["thorn"] := 254
	table["yuml"] := 255
	; symbols and Greek
	table["fnof"] := 402, table["Alpha"] := 913, table["Beta"] := 914, table["Gamma"] := 915, table["Delta"] := 916
	table["Epsilon"] := 917, table["Zeta"] := 918, table["Eta"] := 919, table["Theta"] := 920, table["Iota"] := 921
	table["Kappa"] := 922, table["Lambda"] := 923, table["Mu"] := 924, table["Nu"] := 925, table["Xi"] := 926
	table["Omicron"] := 927, table["Pi"] := 928, table["Rho"] := 929, table["Sigma"] := 931, table["Tau"] := 932
	table["Upsilon"] := 933, table["Phi"] := 934, table["Chi"] := 935, table["Psi"] := 936, table["Omega"] := 937
	table["alpha"] := 945, table["beta"] := 946, table["gamma"] := 947, table["delta"] := 948, table["epsilon"] := 949
	table["zeta"] := 950, table["eta"] := 951, table["theta"] := 952, table["iota"] := 953, table["kappa"] := 954
	table["lambda"] := 955, table["mu"] := 956, table["nu"] := 957, table["xi"] := 958, table["omicron"] := 959
	table["pi"] := 960, table["rho"] := 961, table["sigmaf"] := 962, table["sigma"] := 963, table["tau"] := 964
	table["upsilon"] := 965, table["phi"] := 966, table["chi"] := 967, table["psi"] := 968, table["omega"] := 969
	table["thetasym"] := 977, table["upsih"] := 978, table["piv"] := 982, table["bull"] := 8226, table["hellip"] := 8230
	table["prime"] := 8242, table["Prime"] := 8243, table["oline"] := 8254, table["frasl"] := 8260, table["weierp"] := 8472
	table["image"] := 8465, table["real"] := 8476, table["trade"] := 8482, table["alefsym"] := 8501, table["larr"] := 8592
	table["uarr"] := 8593, table["rarr"] := 8594, table["darr"] := 8595, table["harr"] := 8596, table["crarr"] := 8629
	table["lArr"] := 8656, table["uArr"] := 8657, table["rArr"] := 8658, table["dArr"] := 8659, table["hArr"] := 8660
	table["forall"] := 8704, table["part"] := 8706, table["exist"] := 8707, table["empty"] := 8709, table["nabla"] := 8711
	table["isin"] := 8712, table["notin"] := 8713, table["ni"] := 8715, table["prod"] := 8719, table["sum"] := 8721
	table["minus"] := 8722, table["lowast"] := 8727, table["radic"] := 8730, table["prop"] := 8733, table["infin"] := 8734
	table["ang"] := 8736, table["and"] := 8743, table["or"] := 8744, table["cap"] := 8745, table["cup"] := 8746
	table["int"] := 8747, table["there4"] := 8756, table["sim"] := 8764, table["cong"] := 8773, table["asymp"] := 8776
	table["ne"] := 8800, table["equiv"] := 8801, table["le"] := 8804, table["ge"] := 8805, table["sub"] := 8834
	table["sup"] := 8835, table["nsub"] := 8836, table["sube"] := 8838, table["supe"] := 8839, table["oplus"] := 8853
	table["otimes"] := 8855, table["perp"] := 8869, table["sdot"] := 8901, table["lceil"] := 8968, table["rceil"] := 8969
	table["lfloor"] := 8970, table["rfloor"] := 8971, table["lang"] := 9001, table["rang"] := 9002, table["loz"] := 9674
	table["spades"] := 9824, table["clubs"] := 9827, table["hearts"] := 9829, table["diams"] := 9830
	return table
}

; Decode &name; &#NNN; and &#xHHH; entities. Anything unrecognized stays as-is.
Html_DecodeEntities(text) {
	if (!InStr(text, "&"))
		return text
	table := Html_EntityTable()
	out := ""
	pos := 1
	while (RegExMatch(text, "&(#x[0-9A-Fa-f]+|#[0-9]+|[A-Za-z][A-Za-z0-9]*);", &m, pos)) {
		out .= SubStr(text, pos, m.Pos - pos)
		ref := m[1]
		replacement := m[0]
		if (SubStr(ref, 1, 2) = "#x") {
			cp := Integer("0x" SubStr(ref, 3))
			if (cp > 0 && cp <= 0x10FFFF)
				replacement := Chr(cp)
		} else if (SubStr(ref, 1, 1) = "#") {
			cp := Integer(SubStr(ref, 2))
			if (cp > 0 && cp <= 0x10FFFF)
				replacement := Chr(cp)
		} else if (table.Has(ref)) {
			replacement := Chr(table[ref])
		}
		out .= replacement
		pos := m.Pos + m.Len
	}
	return out SubStr(text, pos)
}
