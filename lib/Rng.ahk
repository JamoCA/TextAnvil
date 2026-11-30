; Seedable pseudo-random generator (32-bit LCG). AutoHotkey v2's Random()
; cannot be seeded, and --seed must reproduce pseudo1 and --random output.
class Rng {
	__New(seed := 0) {
		if (seed = 0)
			seed := A_TickCount
		this.state := seed & 0xFFFFFFFF
	}

	; Inclusive integer in [min, max].
	Next(min, max) {
		this.state := (this.state * 1664525 + 1013904223) & 0xFFFFFFFF
		span := max - min + 1
		if (span <= 1)
			return min
		return min + Mod(this.state >> 8, span)
	}
}
