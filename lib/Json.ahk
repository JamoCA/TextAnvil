; Minimal JSON output (spec 7.3). Strings are escaped so that every code unit
; at or above 0x80 becomes \uXXXX; the bytes written are pure ASCII and
; survive any stdout decoding on the ColdFusion side.
;
; AutoHotkey v2 has no Boolean type (true is the Integer 1), so booleans are
; expressed with Json_Bool(), which yields a JsonRaw marker.

class JsonRaw {
	__New(text) {
		this.text := text
	}
}

Json_Raw(text) {
	return JsonRaw(text)
}

Json_Bool(value) {
	return JsonRaw(value ? "true" : "false")
}

Json_Str(s) {
	out := '"'
	Loop Parse s {
		c := A_LoopField
		cp := Ord(c)
		if (c == '"')
			out .= '\"'
		else if (c == "\")
			out .= "\\"
		else if (cp = 10)
			out .= "\n"
		else if (cp = 13)
			out .= "\r"
		else if (cp = 9)
			out .= "\t"
		else if (cp = 8)
			out .= "\b"
		else if (cp = 12)
			out .= "\f"
		else if (cp < 32 || cp >= 0x80)
			out .= "\u" Format("{:04x}", cp)
		else
			out .= c
	}
	return out '"'
}

; Encode one value: JsonRaw, Integer, Array (of values), or String.
Json_Value(v) {
	if (v is JsonRaw)
		return v.text
	if (v is Array)
		return Json_Arr(v)
	; Type check, not value check: IsInteger("0123") is true, and a
	; numeric-looking STRING must stay a JSON string (the serializeJSON
	; pitfall this tool exists to avoid).
	if (v is Integer)
		return String(v)
	; a Float is written with one decimal (averages and the Flesch score)
	if (v is Float)
		return Format("{:.1f}", v)
	return Json_Str(String(v))
}

Json_Arr(items) {
	out := "["
	for i, item in items
		out .= (i > 1 ? "," : "") Json_Value(item)
	return out "]"
}

; pairs: Array of [key, value] in output order.
Json_Obj(pairs) {
	out := "{"
	for i, pair in pairs
		out .= (i > 1 ? "," : "") Json_Str(pair[1]) ":" Json_Value(pair[2])
	return out "}"
}
