; Type it out: text preparation, delay pacing, and the empty-text short circuit.
Register_TypeOutTests(t) {
	t.Add("typeout: prepare", Test_TypeOut_Prepare)
	t.Add("typeout: delay pacing", Test_TypeOut_Delay)
	t.Add("typeout: empty text types nothing", Test_TypeOut_Empty)
}

Test_TypeOut_Prepare(t) {
	t.Eq("it's a b c d e", TypeOut_Prepare("it" Chr(0x2019) "s a`tb" Chr(0xA0) "c`r`nd`re"))
	t.Eq("a`nb`nc", TypeOut_Prepare("a`r`nb`rc", "enter"))
	t.Eq("a`nb", TypeOut_Prepare("a`r`nb", "shiftenter"))
	t.Eq("  ", TypeOut_Prepare("`r`n`t"), "only breaks and tabs become spaces")
	t.Eq("", TypeOut_Prepare(""))
	t.Eq("a b", TypeOut_Prepare("a`nb", "Space"), "mode name is case-insensitive")
}

Test_TypeOut_Delay(t) {
	cfg := Config_Parse("[TypeOut]`nMinMs=50`nMaxMs=150`nSlowEvery=3`nSlowMinMs=150`nSlowMaxMs=350`n")
	gen := Rng(11)
	slow := 0
	fast := 0
	loop 300 {
		d := TypeOut_Delay(gen, cfg)
		t.True(d >= 50 && d <= 350, "delay in range: " d)
		if (d > 150)
			slow += 1
		else
			fast += 1
	}
	t.True(slow > 40 && slow < 160, "about one in three is slow: " slow)
	fixed := Config_Parse("[TypeOut]`nMinMs=1`nMaxMs=1`nSlowEvery=0`nSlowMinMs=9`nSlowMaxMs=9`n")
	t.Eq(1, TypeOut_Delay(Rng(1), fixed), "SlowEvery 0 never slows")
	d := TypeOut_Delay(Rng(5), Config_Parse("[TypeOut]`nMinMs=abc`n"))
	t.True(d >= 50 && d <= 350, "bad ini values fall back to the defaults: " d)
}

Test_TypeOut_Empty(t) {
	t.Eq(0, TypeOut_Send("", Config_Defaults()))
}
