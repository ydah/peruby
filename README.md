# Peruby

Peruby is a Perl 5 interpreter written in pure Ruby. The implementation is in an early development stage.

## Requirements

- Ruby 3.2 or newer
- Racc (a Ruby default gem)

## Development

```sh
bundle install
bundle exec rake
```

Generate and inspect the parser with `bundle exec rake parser grammar:check`. Run the oracle comparison with
`bundle exec rake oracle`.

## Usage

```sh
bin/peruby --version
```

Script execution will become available at the L0 milestone.

## License

MIT. See [LICENSE.txt](LICENSE.txt).
