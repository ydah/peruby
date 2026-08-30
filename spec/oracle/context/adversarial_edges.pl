for (1..5) { print(($_ == 2 .. $_ == 4) ? 1 : 0) }
print q{:}, unpack(q{H*}, q{A} | q{ }), q{:};
my @a = (0, 1, 2, 3);
my @deleted = delete @a[1, 3];
print join(q{:}, @deleted), q{|}, join(q{:}, map { defined($_) ? $_ : q{u} } @a), q{:};
package A;
sub AUTOLOAD { $AUTOLOAD }
package main;
print A->missing, "\n";
eval { my $value = 1 / 0; };
print length($@) > 0, q{:};
eval { my $value = 1 % 0; };
print length($@) > 0, q{:<}, (q{x} x -2), ">\n";
