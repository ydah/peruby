# Performance

Measurements were taken on 2026-08-30 with Ruby 4.0.0 and the system Perl.
`RUNS=5 bundle exec rake bench` reports the median wall time including process
startup. Absolute values vary by host; the before/after comparison used the
same machine and scripts.

| benchmark | P14 baseline (s) | compiled (s) | improvement |
|---|---:|---:|---:|
| fib.pl | 0.6183 | 0.4915 | 20.5% |
| loop.pl | 1.3195 | 0.4644 | 64.8% |
| method.pl | 1.0338 | 0.6404 | 38.1% |
| regexp.pl | 1.2591 | 0.4812 | 61.8% |
| total | 4.2307 | 2.0775 | 50.9% (2.04x) |

Process startup puts a fixed floor under the command comparison. The P15-05
acceptance measurement compiles once and times execution with
`bundle exec rake bench:execution`. Set `INTERPRETER=tree` to measure the
fallback with the same harness:

| benchmark | P14 tree (s) | compiled (s) | speedup |
|---|---:|---:|---:|
| fib.pl | 0.3672 | 0.2766 | 1.33x |
| loop.pl | 0.5486 | 0.2840 | 1.93x |
| method.pl | 0.6302 | 0.4531 | 1.39x |
| regexp.pl | 1.5173 | 0.2987 | 5.08x |
| total | 3.0633 | 1.3124 | 2.33x |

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
- hot variable, argument, expression, branch, loop, method, and regexp paths compose into lambdas, with
  `--interpreter=tree` as fallback.

Regex compilation was already cached by pattern and modifiers. Method resolution
now has the same symbol-generation fast path. Further work should target call
frame allocation and method arguments; those dominate the remaining gap.
