; Harness self-tests: prove the runner, assertions, and version constant work.
Register_HarnessTests(t) {
	t.Add("harness: Eq passes on equal strings", Test_Harness_Eq)
	t.Add("harness: version constant", Test_Harness_Version)
}

Test_Harness_Eq(t) {
	t.Eq("abc", "ab" "c")
}

Test_Harness_Version(t) {
	t.Eq("1.2.0", TA_VERSION)
}
