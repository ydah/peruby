# Compatibility report

Measured on 2026-08-30 by comparing each output line with the system Perl.

## Oracle corpus

All 613 scripts pass against the system Perl (100%). The corpus covers context,
regexes, formatting, sorting, references, objects, I/O, numeric/string behavior,
and dynamic scoping.

## Migrated perl `t/op` subsets

Run `bundle exec rake compat:perl` to reproduce this table.

| file | passed | cases | rate |
|---|---:|---:|---:|
| arith.pl | 3 | 4 | 75.0% |
| cond.pl | 0 | 4 | 0.0% |
| context.pl | 0 | 4 | 0.0% |
| local.pl | 0 | 4 | 0.0% |
| ref.pl | 4 | 4 | 100.0% |
| sort.pl | 4 | 4 | 100.0% |
| substr.pl | 4 | 4 | 100.0% |

These are small, independently written adaptations of the corresponding Perl
core test themes; the Perl source distribution itself is not vendored.
Zero-result files currently fail during parsing before producing their first
case; these measurements intentionally record that limitation.

## CPAN suites

The official release archives were unpacked outside the repository and every
top-level `t/*.t` file was run with its distribution `lib/` directory on
peruby's include path. A file passes only when it exits successfully, emits
TAP, and contains no `not ok` line.

| distribution | passed | files | rate |
|---|---:|---:|---:|
| Text-CSV-2.06 (`Text::CSV_PP`) | 0 | 40 | 0.0% |
| URI-5.36 (`URI::Escape`) | 0 | 64 | 0.0% |
| MIME-Base64-3.16 (`MIME::Base64`) | 0 | 6 | 0.0% |
| Time-Local-1.35 (`Time::Local`) | 0 | 2 | 0.0% |
| Try-Tiny-0.32 (`Try::Tiny`) | 0 | 11 | 0.0% |

Run the same measurement after unpacking the releases:

```sh
DISTS="/path/Text-CSV-2.06 /path/URI-5.36 /path/MIME-Base64-3.16 \
  /path/Time-Local-1.35 /path/Try-Tiny-0.32" bundle exec rake compat:cpan
```

This is an L5 baseline, not a claim of CPAN compatibility. The suites stop on
unsupported prototype/import syntax and module APIs before producing passing
TAP files. Release archives are not vendored.
