# Known incompatibilities

This list reflects measurements made on 2026-08-31. See [COMPAT.md](COMPAT.md)
for the reproducible reports.

| Area | Current behavior | Workaround or status |
|---|---|---|
| `DESTROY` timing | Runs at shutdown; `--refcount` provides an eager approximation | Do not depend on exact Perl reference-count timing |
| Hash key order | Preserves insertion order instead of Perl's randomized order | Do not depend on iteration order |
| XS modules | Native extensions cannot load | Use a pure-Ruby internal replacement where provided |
| `format` / `write` | Not implemented | None |
| Taint mode | `-T` is rejected | None |
| Source filters | Not implemented | None |
| Regex `(?{ })` and `(??{ })` | Rejected at compilation | None |
| ithreads | Not implemented | None |
| Indirect object syntax | `new Foo(...)` is not parsed | Use `Foo->new(...)` |
| Byte/character duality | Ruby encoding is used; Perl's UTF8 flag is not reproduced | Keep inputs in one explicit encoding |
| Integer overflow | Uses Ruby integers rather than Perl IV overflow | Check numeric bounds explicitly |
| Float stringification | Close to `%.15g`; extreme values can differ | Format explicitly with `sprintf` |
| `local` references | Restoration works, but references taken before localization can differ | Avoid retaining localized slots |
| Prototypes | `*`, `+`, and `_` prototype behavior is incomplete | Use explicit parentheses |
| `goto LABEL` | Not implemented; `goto &sub` is supported | Restructure label jumps |
| `dump`, `study`, `reset` | Not implemented | Remove obsolete calls |
| `%SIG` | Uses Ruby `Signal.trap`; signals unavailable on the host remain unsupported | Restrict handlers to portable signal names |
| Runtime error locations | Perl-shaped `at FILE line N.` output is emitted, but runtime line tracking currently reports line 1 | Use stack-free messages only for compatibility checks |
| `BEGIN` and newly declared lexicals | A `BEGIN` block cannot share a lexical declared earlier in the same source unit; package variables work | Store compile-time state in a package variable |
| CPAN ecosystem | The five P14-03 upstream suites currently pass 1/123 files | L5 work; core-module substitutes remain available |

All 615 scripts in the current oracle corpus match Perl. The remaining rows are
outside that measured corpus or are architectural differences that cannot be
removed by output-level compatibility tests.
