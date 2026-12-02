# Case study 3 — differential fuzzing across two clients of one protocol

One wire format, two reference implementations: one in Python, one in
JavaScript. Both have their own unit-test suites, and both suites passed.
That proves each implementation is self-consistent; it says nothing about
whether the two agree with each other.

So I ran them against each other.

## Method

Every input is fed to both implementations, and the *outcomes* are compared as
structured values — not as strings, because two different messages can mean the
same thing and one message can be worded two ways.

Four input families:

| family | count | what it probes |
|---|---|---|
| hand-written seeds | 61 | the documented edge cases from the spec vectors |
| generated cases | 1,050 | parameter combinations across the option space |
| type permutations on signed receipts | 510 | passing the wrong type into each field of a receipt (string where a number is expected, list where a string is expected, …) |
| mutations of the canonical JSON terms | 441 | the pre-image of the terms hash |

## What the 510 receipt permutations established

This family produced **no divergence**, and that is worth stating precisely,
because the tempting conclusion is wrong. Passing a string or an object where
the receipt verifier expects a number *does* change internal values in the
JavaScript path — it coerces them. What it does not change is the verdict:
the receipt is signed, the backing terms hash is covered by the signature, so
the status remains `verified` on both sides regardless. A fuzzer that only
compared the internal numbers would have reported a false positive here. The
comparison has to be made at the level of the observable outcome.

## What the 441 terms mutations found

336 of them produced a hash on both sides, and the two hashes were identical.
105 produced a hash on only one side — and every one of those 105 was the same
underlying defect:

**A lone UTF-16 surrogate hashes two different ways.**

```js
// js/src/bytes.js
utf8(s) { return new TextEncoder().encode(s) }   // U+D800 → U+FFFD
```

```python
# python/src/valun/client.py
def sha256_hex(s):
    return hashlib.sha256(s.encode("utf-8")).hexdigest()   # raises
```

JavaScript's `TextEncoder` silently replaces a lone surrogate with `U+FFFD`
before hashing, so `termsHash({b: "a\ud800b"})` returns a real digest —
`b0ccce93…` — of a string that nobody ever sent. Python refuses the input with
`UnicodeEncodeError: surrogates not allowed`.

Neither behaviour is obviously wrong in isolation. Together they mean one
client will sign terms the other cannot even represent.

The fix I proposed refuses the input in *both* languages rather than making
them agree on the replacement character: accepting `U+FFFD` would give two
distinct strings the same hash, which is a worse failure than an error.

## The other divergence: a helper that under-reported capacity by 25%

The envelope builder exposed a helper, `max_plaintext_bytes(max_chars, …)`,
that answers "how many bytes will fit in this field?". Its implementation:

```python
room = max_chars - envelope_chars(0, network, field_kind)
return min(MAX_PLAINTEXT_BYTES, room * 3 // 4)
```

The `* 3 // 4` is wrong. `envelope_chars(n, …)` already returns the number of
envelope characters needed for `n` plaintext bytes, and the envelope is pure
ASCII, so one byte is one character. The multiplication discards a quarter of
the available room for no reason.

Measured on `valun-testnet-1`, field kind `description`:

| | value |
|---|---|
| envelope characters available (`max_chars`) | 2000 |
| envelope overhead with an empty payload | 292 |
| what the helper reports | **1281** |
| `envelope_chars(1281)` | 2000 — exactly fits |
| `envelope_chars(1282)` | 2002 — one over |
| largest payload actually accepted, by bisection | **1281 bytes** |

So the helper happens to be right for this one field, by coincidence, and
wrong by 25% in general: driving the primitive directly produced an envelope
2692 characters long (900 `é` characters = 1800 bytes) where the helper
claimed the ceiling was lower. A 1,708-byte payload — comfortably inside the
format's limit — was rejected by the client with
`a private description holds at most 1281`.

## Result

- 1,211 cases, compared as structured outcomes.
- Two real divergences, both reproduced minimally and written up with a
  concrete fix and a note on which published test vectors would need
  regenerating.
- One input family that looks like a divergence and isn't, documented so the
  next person does not re-chase it.

The honest summary: the fuzzer found less than I hoped and more than nothing,
and the most useful output was the negative result — knowing which of the
1,100 agreeing cases would have *looked* like bugs to a weaker comparator.

Environment: Python 3.11, Node 24, `valun` 0.8.16 on both sides.
