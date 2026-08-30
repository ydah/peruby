# Roadmap

The 0.1 line targets L4: modules and the selected core library on top of the
implemented procedural, regex, reference, I/O, and OO layers.

L5 work is driven by measured CPAN failures:

- complete prototype and import syntax used by upstream test suites;
- implement the remaining `Test::Builder` surface and TAP directives;
- extend operator overloading beyond the L4 set and add tied variables;
- support `Text::CSV_PP`, `URI::Escape`, `MIME::Base64` pure-Perl paths,
  `Time::Local`, and `Try::Tiny` one suite at a time;
- improve runtime line tracking and Perl's byte/UTF8 duality;
- raise the official CPAN result from the current 0/123 files while keeping the
  616-script oracle corpus at 100%.

XS, ithreads, taint mode, source filters, and regex code execution remain out
of scope.
