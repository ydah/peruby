<div align="center">

# Peruby

<p align="center">
  <a href="https://rubygems.org/gems/peruby"><img src="https://img.shields.io/gem/v/peruby?style=flat-square&amp;label=gem&amp;color=319e8c&amp;logo=rubygems&amp;logoColor=white" alt="RubyGems version"></a>
  <a href="https://rubygems.org/gems/peruby"><img src="https://img.shields.io/gem/dt/peruby?style=flat-square&amp;label=downloads&amp;color=4d69af" alt="Total RubyGems downloads"></a>
  <a href="peruby.gemspec"><img src="https://img.shields.io/badge/Ruby-3.2%2B-cc342d?style=flat-square&amp;logo=ruby&amp;logoColor=white" alt="Ruby &gt;= 3.2.0"></a>
  <a href="https://github.com/ydah/peruby/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/ydah/peruby/ci.yml?style=flat-square&amp;branch=main&amp;label=CI" alt="CI status"></a>
  <a href="LICENSE.txt"><img src="https://img.shields.io/badge/license-MIT-356aa0?style=flat-square" alt="MIT license"></a>
</p>

<p align="center">
  <a href="https://github.com/ydah/peruby/actions/workflows/codeql.yml"><img src="https://img.shields.io/github/actions/workflow/status/ydah/peruby/codeql.yml?style=flat-square&amp;branch=main&amp;label=CodeQL" alt="CodeQL status"></a>
  <a href="https://github.com/ydah/peruby/actions/workflows/zizmor.yml"><img src="https://img.shields.io/github/actions/workflow/status/ydah/peruby/zizmor.yml?style=flat-square&amp;branch=main&amp;label=zizmor" alt="zizmor status"></a>
  <a href="CHANGELOG.md"><img src="https://img.shields.io/badge/changelog-history-626b80?style=flat-square" alt="Changelog"></a>
  <a href="https://github.com/ydah/peruby/issues"><img src="https://img.shields.io/github/issues/ydah/peruby?style=flat-square&amp;label=issues" alt="Open issues"></a>
</p>

<p align="center">
  <a href="#installation">Installation</a> · <a href="#usage">Usage</a> · <a href="#development">Development</a> · <a href="#license">License</a>
</p>

</div>

Peruby is a Perl 5 interpreter written in pure Ruby. It runs a practical L4
subset: procedural Perl, regexes, references, file I/O, objects, `use` /
`require`, compile phases, and selected core modules. It does not invoke a Perl
binary at runtime.

## Installation

Peruby requires Ruby 3.2 or newer.

```sh
gem install peruby
peruby --version
```

From a checkout, use `bundle exec bin/peruby`.

## Usage

```sh
peruby script.pl arg1 arg2
peruby -e 'print "hello\n";'
peruby -n -l -a -F: -e 'print $F[0];' data.txt
peruby -MList::Util=sum -e 'print sum(1, 2, 3);'
```

Supported command switches include `-e`, `-E`, `-c`, `-I`, `-n`, `-p`, `-l`,
`-a`, `-F`, `-0`, `-M`, `-m`, and `-s`. Debugging switches include
`--dump-tokens`, `--dump-ast`, `--dump-ops`, `--trace-ops`, and
`--interpreter=tree`. Set `PERUBY_DEBUG=lexer,parser` for both front-end traces.

The exact measured scope is in [the compatibility report](doc/COMPAT.md), and
known differences are listed in [INCOMPATIBILITIES.md](doc/INCOMPATIBILITIES.md).
Pure-Perl CPAN compatibility is ongoing L5 work rather than a current promise.

## Development

```sh
bundle install
bundle exec rake
bundle exec rake oracle
bundle exec rake bench
```

See [CONTRIBUTING.md](doc/CONTRIBUTING.md), [DESIGN.md](doc/DESIGN.md), and the
[roadmap](doc/ROADMAP.md).

## License

MIT. See [LICENSE.txt](LICENSE.txt).
