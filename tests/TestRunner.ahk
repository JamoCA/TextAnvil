; Minimal test runner for AutoHotkey v2.
; Cases are registered with Add(name, fn); fn receives the runner and uses
; Eq / True / Throws. Run(filter) executes matching cases, prints one line per
; case plus a summary to stdout and tests\results.txt, and returns the number
; of failed cases (used as the process exit code).
class TestRunner {
	__New() {
		this.cases := []
		this.lines := []
		this.passes := 0
		this.failures := 0
		this.currentFailed := false
		this.currentMessage := ""
	}

	Add(name, fn) {
		this.cases.Push(Map("name", name, "fn", fn))
	}

	Eq(expected, actual, label := "") {
		if (expected == actual)
			return true
		this.Fail("expected [" this.Show(expected) "] got [" this.Show(actual) "]", label)
		return false
	}

	True(cond, label := "") {
		if (cond)
			return true
		this.Fail("expected a true condition", label)
		return false
	}

	Throws(fn, label := "") {
		try {
			fn()
		} catch {
			return true
		}
		this.Fail("expected an error to be thrown", label)
		return false
	}

	Fail(message, label := "") {
		if (this.currentFailed)
			return
		this.currentFailed := true
		this.currentMessage := (label != "" ? label ": " : "") message
	}

	Show(value) {
		if (!IsObject(value)) {
			s := String(value)
			if (StrLen(s) > 200)
				s := SubStr(s, 1, 200) "..."
			return s
		}
		return "<object>"
	}

	Run(filter := "") {
		for c in this.cases {
			if (filter != "" && !InStr(c["name"], filter))
				continue
			this.currentFailed := false
			this.currentMessage := ""
			try {
				c["fn"](this)
			} catch Error as e {
				this.Fail("error: " e.Message " (" e.File ":" e.Line ")")
			}
			if (this.currentFailed) {
				this.failures += 1
				this.Emit("FAIL " c["name"] ": " this.currentMessage)
			} else {
				this.passes += 1
				this.Emit("PASS " c["name"])
			}
		}
		this.Emit(this.passes " passed, " this.failures " failed")
		this.WriteResults()
		return this.failures
	}

	Emit(line) {
		this.lines.Push(line)
	}

	WriteResults() {
		path := A_ScriptDir "\results.txt"
		f := FileOpen(path, "w", "UTF-8-RAW")
		for line in this.lines
			f.Write(line "`n")
		f.Close()
	}
}
