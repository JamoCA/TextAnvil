; File, stdin, stdout, and stderr helpers for the CLI (spec 7.1, 7.2, 7.5).
; Output is written as UTF-8 bytes through WriteFile when stdout is a pipe or
; file, and through WriteConsoleW when it is a console, so text survives both
; capture and interactive use. A GUI-subsystem process that was started from
; a console attaches to it on first write (AttachConsole) as a courtesy.

; Read a whole text file. UTF-8 BOM, UTF-16LE BOM, and UTF-16BE BOM are
; honored and stripped; anything else is read as UTF-8.
Io_ReadFileText(path) {
	; FileRead with "RAW" returns the bytes untouched; FileOpen("r") would
	; consume a BOM on open and hide it from the detection below.
	buf := FileRead(path, "RAW")
	size := buf.Size
	if (size = 0)
		return ""
	b0 := NumGet(buf, 0, "UChar")
	b1 := size > 1 ? NumGet(buf, 1, "UChar") : 0
	b2 := size > 2 ? NumGet(buf, 2, "UChar") : 0
	if (size >= 3 && b0 = 0xEF && b1 = 0xBB && b2 = 0xBF)
		return StrGet(buf.Ptr + 3, size - 3, "UTF-8")
	if (size >= 2 && b0 = 0xFF && b1 = 0xFE)
		return StrGet(buf.Ptr + 2, (size - 2) // 2, "UTF-16")
	if (size >= 2 && b0 = 0xFE && b1 = 0xFF) {
		i := 2
		while (i + 1 < size) {
			lo := NumGet(buf, i, "UChar")
			NumPut("UChar", NumGet(buf, i + 1, "UChar"), buf, i)
			NumPut("UChar", lo, buf, i + 1)
			i += 2
		}
		return StrGet(buf.Ptr + 2, (size - 2) // 2, "UTF-16")
	}
	return StrGet(buf.Ptr, size, "UTF-8")
}

; Write text as UTF-8 without a BOM, no line-ending translation.
Io_WriteFileUtf8(path, text) {
	f := FileOpen(path, "w", "UTF-8-RAW")
	f.Write(text)
	f.Close()
}

Io_StdHandle(which) {
	h := DllCall("GetStdHandle", "Int", which, "Ptr")
	return (h = 0 || h = -1) ? 0 : h
}

; FILE_TYPE_DISK = 1, FILE_TYPE_CHAR = 2 (console), FILE_TYPE_PIPE = 3
Io_HandleType(h) {
	return DllCall("GetFileType", "Ptr", h, "UInt")
}

Io_StdinIsRedirected() {
	h := Io_StdHandle(-10)
	if (!h)
		return false
	fileType := Io_HandleType(h)
	return (fileType = 1 || fileType = 3)
}

; Read all of stdin as UTF-8 (BOM stripped if present).
Io_ReadStdin() {
	h := Io_StdHandle(-10)
	if (!h)
		return ""
	chunk := Buffer(65536)
	data := Buffer(0)
	total := 0
	loop {
		read := 0
		ok := DllCall("ReadFile", "Ptr", h, "Ptr", chunk, "UInt", chunk.Size, "UInt*", &read, "Ptr", 0)
		if (!ok || read = 0)
			break
		grown := Buffer(total + read)
		if (total)
			DllCall("RtlMoveMemory", "Ptr", grown, "Ptr", data, "UPtr", total)
		DllCall("RtlMoveMemory", "Ptr", grown.Ptr + total, "Ptr", chunk, "UPtr", read)
		data := grown
		total += read
	}
	if (total = 0)
		return ""
	if (total >= 3 && NumGet(data, 0, "UChar") = 0xEF && NumGet(data, 1, "UChar") = 0xBB && NumGet(data, 2, "UChar") = 0xBF)
		return StrGet(data.Ptr + 3, total - 3, "UTF-8")
	return StrGet(data.Ptr, total, "UTF-8")
}

Io_AttachParentConsole() {
	static attached := false
	if (attached)
		return
	attached := true
	DllCall("AttachConsole", "UInt", -1)
}

Io_WriteHandle(which, text) {
	if (text = "")
		return
	h := Io_StdHandle(which)
	if (!h) {
		Io_AttachParentConsole()
		h := Io_StdHandle(which)
		if (!h)
			return
	}
	written := 0
	if (Io_HandleType(h) = 2) {
		DllCall("WriteConsoleW", "Ptr", h, "Str", text, "UInt", StrLen(text), "UInt*", &written, "Ptr", 0)
		return
	}
	capacity := StrPut(text, "UTF-8")    ; bytes including the terminating null
	buf := Buffer(capacity)
	StrPut(text, buf, "UTF-8")
	DllCall("WriteFile", "Ptr", h, "Ptr", buf, "UInt", capacity - 1, "UInt*", &written, "Ptr", 0)
}

; Read an RCDATA resource embedded by Ahk2Exe (;@Ahk2Exe-AddResource) into a
; Buffer. Nothing is written to disk.
Res_ReadBytes(name) {
	hModule := DllCall("GetModuleHandle", "Ptr", 0, "Ptr")
	hRes := DllCall("FindResource", "Ptr", hModule, "Str", name, "Ptr", 10, "Ptr")
	if (!hRes)
		throw Error("Embedded resource not found: " name)
	size := DllCall("SizeofResource", "Ptr", hModule, "Ptr", hRes, "UInt")
	hData := DllCall("LoadResource", "Ptr", hModule, "Ptr", hRes, "Ptr")
	if (!hData)
		throw Error("Embedded resource could not be loaded: " name)
	src := DllCall("LockResource", "Ptr", hData, "Ptr")
	buf := Buffer(size)
	DllCall("RtlMoveMemory", "Ptr", buf, "Ptr", src, "UPtr", size)
	return buf
}

Io_StdoutWrite(text) {
	Io_WriteHandle(-11, text)
}

Io_StderrWrite(text) {
	Io_WriteHandle(-12, text)
}
