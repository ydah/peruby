# Design overview

Peruby is a pure-Ruby tree interpreter with an optional lambda-composed fast
path. Source passes through these stages:

1. the stateful lexer resolves Perl's quote, slash, and brace ambiguities;
2. the generated Racc parser creates immutable nodes with file/line metadata;
3. the compiler produces small `Peruby::Op` objects;
4. hot Ops compose into Ruby lambdas, while unsupported shapes call the same
   tree Ops; `--interpreter=tree` disables composition;
5. `Peruby::Runtime` owns packages, lexicals, I/O, regex state, phases, modules,
   and object destruction.

Scalars are mutable cells so aliases in `@_`, `foreach`, and `map` share the
same storage. Arrays and hashes contain cells. Every operation receives an
explicit scalar/list/void context.

`CompileUnit` makes nested `require`, string `eval`, and compile phases
reentrant. User `@INC` paths are searched before internal Ruby-backed modules.
The symbol table and lexical environment carry generation counters so cached
lookups are invalidated by declarations and subroutine redefinition.

The generated parser is committed beside `grammar.y`. `rake grammar:check`
enforces zero undocumented conflicts. Compatibility is measured against the
system Perl rather than inferred from unit tests alone.
