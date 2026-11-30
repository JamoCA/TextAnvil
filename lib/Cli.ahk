; CLI face (spec section 7): argument parsing, plain and JSON output, exit
; codes. Cli_Main takes an io Map so tests can drive it without a console:
;   io["stdout"](s), io["stderr"](s), io["stdin"]() -> String,
;   io["stdinRedirected"]() -> Bool

; How the exe was started: "gui" when there are no arguments or only the GUI
; switches /child and /ini <path> (any case); anything else is "cli".
; Returns Map("mode", "hideTray", "iniPath").
Main_Mode(args) {
	m := Map("mode", "gui", "hideTray", false, "iniPath", "")
	i := 1
	n := args.Length
	while (i <= n) {
		a := args[i]
		if (a = "/child") {
			m["hideTray"] := true
			i += 1
		} else if (a = "/ini" && i < n) {
			m["iniPath"] := args[i + 1]
			i += 2
		} else {
			m["mode"] := "cli"
			break
		}
	}
	return m
}

Cli_RealIo() {
	io := Map()
	io["stdout"] := Io_StdoutWrite
	io["stderr"] := Io_StderrWrite
	io["stdin"] := Io_ReadStdin
	io["stdinRedirected"] := Io_StdinIsRedirected
	return io
}

Cli_Usage() {
	return TA_NAME " " TA_VERSION " - transform text from the command line`n"
		. "`n"
		. "Usage:`n"
		. "  textanvil-cli --type <id>[,<id>...] [options] [text...]`n"
		. "  textanvil-cli --count [--in <file>] [--json] [text...]`n"
		. "  textanvil-cli --stats [--in <file>] [--json] [text...]`n"
		. "  textanvil-cli --list [--json]`n"
		. "  textanvil-cli --version | --help`n"
		. "`n"
		. "Options:`n"
		. "  -t, --type <ids>   Transform id, or a comma-separated chain applied left to right`n"
		. "  -i, --in <file>    Read input from a file (UTF-8; UTF-8 or UTF-16 BOM honored)`n"
		. "  -o, --out <file>   Write output to a file as UTF-8 without BOM`n"
		. "  -j, --json         Print a JSON envelope (pure ASCII) instead of plain text`n"
		. "      --ini <file>   Read settings from this ini instead of the one next to the exe`n"
		. "      --no-protect   Do not shield URLs, emails, GUIDs, @handles, #hashtags`n"
		. "      --protect      Shield them (the default)`n"
		. "      --random       Pseudolocalize with a random variant per character`n"
		. "      --seed <n>     Seed for --random and pseudo1 (reproducible output)`n"
		. "      --count        Count words and characters instead of transforming`n"
		. "      --stats        Print word, sentence, readability, and hidden-whitespace statistics`n"
		. "      --list         List transform ids`n"
		. "      --exit         Stop the running tray utility (useful when its icon is hidden)`n"
		. "      --version      Print the version`n"
		. "  -h, --help         This text`n"
		. "`n"
		. "Input precedence: --in, then text arguments, then piped stdin.`n"
		. "Exit codes: 0 ok, 1 usage, 2 unknown type, 3 input unreadable, 4 output unwritable, 5 transform error.`n"
}

Cli_ParseArgs(args) {
	o := Map()
	o["types"] := []
	o["inFile"] := ""
	o["outFile"] := ""
	o["iniPath"] := ""
	o["json"] := false
	o["protect"] := ""
	o["random"] := false
	o["seed"] := 0
	o["list"] := false
	o["count"] := false
	o["stats"] := false
	o["exit"] := false
	o["version"] := false
	o["help"] := false
	o["text"] := ""
	o["error"] := ""
	o["errorCode"] := 0
	positional := []
	n := args.Length
	i := 1
	while (i <= n) {
		a := args[i]
		if (a = "--") {
			i += 1
			while (i <= n) {
				positional.Push(args[i])
				i += 1
			}
			break
		}
		needsValue := (a = "--type" || a = "-t" || a = "--in" || a = "-i" || a = "--out" || a = "-o" || a = "--ini" || a = "--seed")
		if (needsValue) {
			if (i = n) {
				Cli_SetError(o, "Option " a " requires a value")
				break
			}
			value := args[i + 1]
			i += 2
			if (a = "--type" || a = "-t") {
				for raw in StrSplit(value, ",") {
					id := Trim(raw, " `t")
					if (id != "")
						o["types"].Push(id)
				}
			} else if (a = "--in" || a = "-i") {
				o["inFile"] := value
			} else if (a = "--out" || a = "-o") {
				o["outFile"] := value
			} else if (a = "--ini") {
				o["iniPath"] := value
			} else if (a = "--seed") {
				if (!IsInteger(value))
					Cli_SetError(o, "--seed requires an integer")
				else
					o["seed"] := Integer(value)
			}
			continue
		}
		if (a = "--json" || a = "-j")
			o["json"] := true
		else if (a = "--no-protect")
			o["protect"] := false
		else if (a = "--protect")
			o["protect"] := true
		else if (a = "--random")
			o["random"] := true
		else if (a = "--list")
			o["list"] := true
		else if (a = "--count")
			o["count"] := true
		else if (a = "--stats")
			o["stats"] := true
		else if (a = "--exit")
			o["exit"] := true
		else if (a = "--version")
			o["version"] := true
		else if (a = "--help" || a = "-h" || a = "/?")
			o["help"] := true
		else if (StrLen(a) > 1 && SubStr(a, 1, 1) = "-" && !RegExMatch(a, "^-\d"))
			Cli_SetError(o, "Unknown option '" a "'")
		else
			positional.Push(a)
		i += 1
	}
	o["text"] := StrJoin(positional, " ")
	if (o["inFile"] != "" && positional.Length)
		Cli_SetError(o, "--in cannot be combined with text arguments")
	if (o["count"] && o["types"].Length)
		Cli_SetError(o, "--count cannot be combined with --type")
	if (o["stats"] && o["types"].Length)
		Cli_SetError(o, "--stats cannot be combined with --type")
	if (o["stats"] && o["count"])
		Cli_SetError(o, "--stats cannot be combined with --count")
	return o
}

Cli_SetError(o, message) {
	if (o["errorCode"])
		return
	o["error"] := message
	o["errorCode"] := 1
}

Cli_TypeIds() {
	ids := []
	for entry in Transforms_Catalog()
		ids.Push(entry["id"])
	return ids
}

Cli_ListPlain() {
	out := ""
	for entry in Transforms_Catalog()
		out .= entry["id"] "`t" entry["label"] "`n"
	return out
}

Cli_ListJson() {
	items := []
	for entry in Transforms_Catalog()
		items.Push(Json_Raw(Json_Obj([["id", entry["id"]], ["label", entry["label"]], ["group", entry["group"]]])))
	return Cli_Envelope(true, [["types", items]])
}

; "N words, N characters, N without spaces" from a Count_Text result; the
; menu's count tooltip prints the same line.
Cli_CountText(c) {
	return c["words"] " words, " c["chars"] " characters, " c["charsNoSpaces"] " without spaces"
}

; The --stats envelope: the 21 keys of Stats_FullKeys in that order, every
; count a JSON number, hiddenWhitespace an array of objects with codePoint,
; code, name, tier, and count.
Cli_StatsJson(s) {
	pairs := []
	for key in Stats_FullKeys() {
		if (key = "hiddenWhitespace") {
			items := []
			for h in s[key]
				items.Push(Json_Raw(Json_Obj([["codePoint", h["codePoint"]], ["code", h["code"]], ["name", h["name"]], ["tier", h["tier"]], ["count", h["count"]]])))
			pairs.Push([key, items])
		} else {
			pairs.Push([key, s[key]])
		}
	}
	return Cli_Envelope(true, pairs)
}

; The envelope: ok and version first, then the caller's pairs, one line.
Cli_Envelope(ok, pairs) {
	all := [["ok", Json_Bool(ok)], ["version", TA_VERSION]]
	for pair in pairs
		all.Push(pair)
	return Json_Obj(all) "`n"
}

Cli_Fail(io, o, code, message, withTypes := false) {
	if (o["json"]) {
		pairs := [["errorCode", code], ["error", message]]
		if (withTypes)
			pairs.Push(["types", Cli_TypeIds()])
		io["stdout"](Cli_Envelope(false, pairs))
	} else {
		io["stderr"]("textanvil: " message "`n")
	}
	return code
}

Cli_Main(args, io) {
	o := Cli_ParseArgs(args)
	if (o["help"]) {
		io["stdout"](Cli_Usage())
		return 0
	}
	if (o["version"]) {
		io["stdout"](TA_NAME " " TA_VERSION "`n")
		return 0
	}
	if (o["errorCode"])
		return Cli_Fail(io, o, 1, o["error"])
	if (o["exit"]) {
		stopped := Gui_StopRunningInstance()
		if (o["json"])
			io["stdout"](Cli_Envelope(true, [["stopped", Json_Bool(stopped)]]))
		else
			io["stdout"](stopped ? "TextAnvil stopped`n" : "TextAnvil is not running`n")
		return 0
	}
	if (o["list"]) {
		io["stdout"](o["json"] ? Cli_ListJson() : Cli_ListPlain())
		return 0
	}
	if (!o["count"] && !o["stats"] && !o["types"].Length)
		return Cli_Fail(io, o, 1, "No transform type given; use --type <id>")
	for id in o["types"] {
		if (!Transforms_Has(id))
			return Cli_Fail(io, o, 2, "Unknown transform type '" id "'", true)
	}
	if (o["inFile"] != "") {
		try {
			input := Io_ReadFileText(o["inFile"])
		} catch Error as e {
			return Cli_Fail(io, o, 3, "Cannot read input file '" o["inFile"] "': " e.Message)
		}
	} else if (o["text"] != "") {
		input := o["text"]
	} else if (io["stdinRedirected"]()) {
		input := io["stdin"]()
	} else {
		input := ""
	}
	if (o["stats"]) {
		s := Stats_Full(input)
		io["stdout"](o["json"] ? Cli_StatsJson(s) : Stats_ReportText(s))
		return 0
	}
	if (o["count"]) {
		c := Count_Text(input)
		if (o["json"])
			io["stdout"](Cli_Envelope(true, [["words", c["words"]], ["characters", c["chars"]], ["charactersNoSpaces", c["charsNoSpaces"]]]))
		else
			io["stdout"](Cli_CountText(c) "`n")
		return 0
	}
	iniPath := o["iniPath"] != "" ? o["iniPath"] : A_ScriptDir "\TextAnvil.ini"
	cfg := Config_Load(iniPath)
	protect := (o["protect"] = "") ? Config_Bool(cfg, "Behavior", "Protect", true) : o["protect"]
	ctx := Ctx_New(cfg, protect)
	ctx["random"] := o["random"]
	ctx["seed"] := o["seed"]
	typeList := StrJoin(o["types"], ",")
	try {
		output := Transform_Run(typeList, input, ctx)
	} catch Error as e {
		return Cli_Fail(io, o, 5, "Transform failed: " e.Message)
	}
	if (o["outFile"] != "") {
		try {
			Io_WriteFileUtf8(o["outFile"], output)
		} catch Error as e {
			return Cli_Fail(io, o, 4, "Cannot write output file '" o["outFile"] "': " e.Message)
		}
	}
	if (o["json"]) {
		pairs := [["type", typeList], ["protect", Json_Bool(ctx["protect"])], ["inputLength", StrLen(input)], ["outputLength", StrLen(output)]]
		pairs.Push(o["outFile"] != "" ? ["outFile", o["outFile"]] : ["text", output])
		io["stdout"](Cli_Envelope(true, pairs))
	} else if (o["outFile"] = "") {
		io["stdout"](output "`n")
	}
	return 0
}
