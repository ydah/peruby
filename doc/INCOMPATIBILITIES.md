# Known incompatibilities

This list reflects measurements made on 2026-08-30. See [COMPAT.md](COMPAT.md)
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
| `%SIG` | Signal handling is not implemented | Handle signals in the Ruby host |
| Scalar `reverse` | Reverses only the final argument | Concatenate first, then reverse |
| `wantarray` | Bare `defined(wantarray)` forms and some void positions are not parsed | Use explicit context-free code |
| Runtime error locations | Perl-shaped `at FILE line N.` output is emitted, but runtime line tracking currently reports line 1 | Use stack-free messages only for compatibility checks |
| `each` | Not implemented | Use `keys` and indexed iteration |
| `$ENV{TZ}` | Does not change Ruby's process timezone | Set `TZ` before launching peruby |
| List assignment from calls | Some parenthesized forms do not parse | Assign through an intermediate array |
| CPAN ecosystem | The five P14-03 upstream suites currently pass 0/123 files | L5 work; core-module substitutes remain available |

The oracle corpus has six explicit skips covering the concrete `each`,
timezone, scalar `reverse`, hash-print precedence, `wantarray`, and list
assignment differences above. The remaining 507 scripts match Perl exactly.
