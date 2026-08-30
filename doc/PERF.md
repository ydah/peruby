# Performance

Measurements were taken on 2026-08-30 with Ruby 4.0.0 and the system Perl.
`RUNS=5 bundle exec rake bench` reports the median wall time including process
startup. Absolute values vary by host; the before/after comparison used the
same machine and scripts.

| benchmark | P14 baseline (s) | compiled (s) | improvement |
|---|---:|---:|---:|
| fib.pl | 0.6183 | 0.4818 | 22.1% |
| loop.pl | 1.3195 | 0.5335 | 59.6% |
| method.pl | 1.0338 | 0.6630 | 35.9% |
| regexp.pl | 1.2591 | 0.6217 | 50.6% |
| total | 4.2307 | 2.3000 | 45.6% (1.84x) |

Process startup puts a fixed floor under the command comparison. The P15-05
acceptance measurement compiles once and times execution with
`bundle exec rake bench:execution`. Set `INTERPRETER=tree` to measure the
fallback with the same harness:

| benchmark | P14 tree (s) | compiled (s) | speedup |
|---|---:|---:|---:|
| fib.pl | 0.3577 | 0.2653 | 1.35x |
| loop.pl | 1.0294 | 0.3155 | 3.26x |
| method.pl | 0.7679 | 0.4565 | 1.68x |
| regexp.pl | 0.9859 | 0.4002 | 2.46x |
| total | 3.1409 | 1.4375 | 2.18x |

The loop target of at least 30%, the fib target of at least 20%, and the 2x
combined execution target are met. Use `INTERPRETER=tree` for
`bench:execution`, or `PERUBY_ARGS=--interpreter=tree` for the process-level
benchmark, to measure the fallback tree walker.

## Hotspots and changes

Run `SCRIPT=bench/fib.pl bundle exec rake profile` for a stdlib-only method-call
profile. `stackprof` and `vernier` are deliberately not development dependencies;
TracePoint keeps the profile reproducible with the supported Ruby alone.

The measured hot paths led to these changes:

- compound assignment applies coercion directly instead of allocating three temporary Ops;
- lexical and code-glob lookup use generation-based caches with invalidation on declarations and redefinition;
- simple final `return` avoids a throw/catch round trip;
- static regexes and simple interpolation templates compile once;
- hot expression, branch, loop, and sequence Ops compose into lambdas, with `--interpreter=tree` as fallback.

Regex compilation was already cached by pattern and modifiers. Method resolution
now has the same symbol-generation fast path. Further work should target call
frame allocation and method arguments; those dominate the remaining gap.
