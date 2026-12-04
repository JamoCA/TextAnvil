; Align group: operator alignment (all columns or first), whitespace columns.
Register_AlignTests(t) {
	t.Add("align: one operator, spacing and padding", Test_Align_Basic)
	t.Add("align: operator choice, longest match, lines left alone", Test_Align_Choice)
	t.Add("align: all columns versus first", Test_Align_Columns)
	t.Add("align: [Align] settings", Test_Align_Settings)
	t.Add("align: whitespace columns", Test_Align_Spaces)
	t.Add("align: selection that starts after the first line's indentation", Test_Align_LostIndent)
	t.Add("align: line breaks preserved", Test_Align_Eol)
}

; A context whose [Align] section comes from ini text.
Align_TestCtx(body) {
	return Ctx_New(Config_Parse("[Align]`n" body), true)
}

Test_Align_Basic(t) {
	ctx := Ctx_New()
	t.Eq("a   = 1`nbbb = 22`ncc  = 3", Transform_Run("alignall", "a=1`nbbb = 22`ncc  =3", ctx), "equals signs line up, one space either side")
	t.Eq("name    : x`nlongname: y", Transform_Run("alignall", "name: x`nlongname:   y", ctx), "a colon stays against its key")
	t.Eq("  a    = 1`n    bb = 2", Transform_Run("alignall", "  a = 1`n    bb = 2", ctx), "columns count from the start of the line")
	t.Eq("a  => 1`nbb => 2", Transform_Run("alignall", "a => 1`nbb=>2", ctx), "=> is not split into = and >")
	t.Eq("x  != 1`nyy != 2", Transform_Run("alignall", "x!=1`nyy != 2", ctx))
	t.Eq("a   := 1`nbbb := 2", Transform_Run("alignall", "a := 1`nbbb:=2", ctx))
	t.Eq("a = 1", Transform_Run("alignall", "a=1", ctx), "one line is just normalized")
	t.Eq("", Transform_Run("alignall", "", ctx))
}

Test_Align_Choice(t) {
	ctx := Ctx_New()
	t.Eq("a  = 1`nbb = 2`nccc: 3", Transform_Run("alignall", "a = 1`nbb = 2`nccc: 3", ctx), "the operator most lines have wins; the odd line is untouched")
	t.Eq("a  = 1`n`nplain`nbb = 2", Transform_Run("alignall", "a=1`n`nplain`nbb=2", ctx), "blank and operator-free lines are left alone")
	t.Eq("a = 1", Transform_Run("alignall", "a   =   1", ctx), "extra spaces around the operator collapse")
	t.Eq("a =", Transform_Run("alignall", "a =", ctx), "nothing after the operator, no trailing space")
}

Test_Align_Columns(t) {
	ctx := Ctx_New()
	src := "a=1, b=2`nccc=3, dd=4"
	t.Eq("a   = 1, b  = 2`nccc = 3, dd = 4", Transform_Run("alignall", src, ctx), "every column")
	t.Eq("a   = 1, b=2`nccc = 3, dd=4", Transform_Run("alignfirst", src, ctx), "first column only")
}

Test_Align_Settings(t) {
	t.Eq("a  | b`ncc | d", Transform_Run("alignall", "a|b`ncc|d", Align_TestCtx("Chars=|`n")), "an operator from Chars")
	t.Eq("a  =1`nbbb=2", Transform_Run("alignall", "a =1`nbbb=2", Align_TestCtx("Chars==`nSpaceBefore=0`nSpaceAfter=0`nNoSpaceBefore=`n")), "no spaces")
	t.Eq("a   =  1`nbbb =  2", Transform_Run("alignall", "a=1`nbbb=2", Align_TestCtx("Chars==`nNoSpaceBefore=`nSpaceAfter=2`n")), "two spaces after")
	t.Eq("a = 1`nbb= 2", Transform_Run("alignall", "a = 1`nbb = 2", Align_TestCtx("Chars==`nNoSpaceBefore==`n")), "NoSpaceBefore")
	t.Eq("a  = 1`nbb = 2", Transform_Run("alignall", "a=1`nbb=2", Align_TestCtx("SpaceBefore=oops`n")), "an invalid number falls back to the default")
}

Test_Align_Spaces(t) {
	ctx := Ctx_New()
	t.Eq("a   bb c`nddd e  f", Transform_Run("alignspaces", "a  bb   c`nddd e f", ctx))
	t.Eq("  a    b`n    cc d", Transform_Run("alignspaces", "  a b`n    cc d", ctx), "indentation is kept and counts toward the column")
	t.Eq("a b`n`nc d", Transform_Run("alignspaces", "a   b`n`nc`td", ctx), "blank lines stay; tabs count as whitespace")
}

Test_Align_Eol(t) {
	ctx := Ctx_New()
	t.Eq("a  = 1`r`nbb = 2`r`n", Transform_Run("alignall", "a=1`r`nbb=2`r`n", ctx), "CRLF and trailing break kept")
	t.Eq("a  b`r`nbb c", Transform_Run("alignspaces", "a b`r`nbb c", ctx))
}

; Selecting from the first character of the first line leaves its indentation
; out of the selection; the other lines arrive with theirs.
Test_Align_LostIndent(t) {
	ctx := Ctx_New()
	t.Eq("method = 'get',`n    url    = x,`n    data   = y", Transform_Run("alignall", "method = 'get',`n    url = x,`n    data = y", ctx), "the first line is measured as indented like the rest")
	t.Eq("a  b`n    cc d", Transform_Run("alignspaces", "a b`n    cc d", ctx), "same for whitespace columns")
	t.Eq("a  = 1`n    bb = 2", Transform_Run("alignall", "a = 1`n    bb = 2", ctx), "a short first line lines up with its indented neighbors")
	t.Eq("  a    = 1`n    bb = 2", Transform_Run("alignall", "  a = 1`n    bb = 2", ctx), "an indented first line is taken as it is")
	t.Eq("a  = 1`nbb = 2", Transform_Run("alignall", "a = 1`nbb = 2", ctx), "no indentation anywhere, nothing assumed")
}
