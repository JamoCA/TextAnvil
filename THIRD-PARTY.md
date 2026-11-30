# Third-party notices

TextAnvil itself is released under the MIT License (see LICENSE). It ships
with, or was informed by, the following third-party work.

## AnyAscii 0.3.3

The transliteration data in `data/anyascii.bin` is generated from the
AnyAscii Java artifact `anyascii-0.3.3.jar` (https://anyascii.com,
https://github.com/anyascii/anyascii). The data is used unchanged; only the
container format differs. AnyAscii is licensed under the ISC License:

```
ISC License

Copyright (c) 2020-2025, Hunter WB <hunterwb.com>

Permission to use, copy, modify, and/or distribute this software for any
purpose with or without fee is hereby granted, provided that the above
copyright notice and this permission notice appear in all copies.

THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
```

## TextTransform.cfc and UDF.cfc

The pseudolocalization table, the keyString algorithm, the
symbols-to-ASCII punctuation table, and the URL and email patterns are
ported from ColdFusion code written by James Moberg (SunStar Media), the
author of TextAnvil.

## TextStatsAnalyzer

The Flesch reading ease label bands and the vowel-group syllable heuristic
in the stats follow TextStatsAnalyzer by kunkel321
(https://github.com/kunkel321/TextStatsAnalyzer). No code from it is
included in TextAnvil.

## whitespace.cfc

The hidden whitespace character table (lib\Spaces.ahk) is James Moberg's
own list from whitespace.cfc
(https://gist.github.com/JamoCA/68673cbac81d5924c80754c3fe4effcf), with
Unicode names in American spelling.
