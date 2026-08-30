# Contributing

Use Ruby 3.2 or newer and install dependencies with `bundle install`.

Before submitting a change, run:

```sh
bundle exec rake test grammar:check
bundle exec rubocop --cache false
bundle exec rake oracle
```

When changing `lib/peruby/parser/grammar.y`, regenerate and commit
`grammar.rb` in the same change. New Perl behavior needs a focused unit or
integration test and, when output compatibility matters, an oracle script with
its real-Perl expectation. Document deliberate incompatibilities in
`doc/INCOMPATIBILITIES.md`.

Keep Ops small and single-purpose. Preserve scalar/list/void context, aliasing,
`undef`, and exception restoration paths in tests. Do not add a dependency
when Ruby's standard library covers the behavior.
