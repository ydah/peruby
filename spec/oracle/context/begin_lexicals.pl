my $root;
BEGIN { $root = 2 }
CHECK { $root++ }
INIT { $root++ }

sub value {
    my $call;
    BEGIN { $call = 5 }
    return defined($call) ? $call : 'u';
}

my @items;
BEGIN { push @items, 2 }
my ($left, @right);
BEGIN { $left = 5; push @right, 6 }
my ($overwrite, @values) = (7, 8);
BEGIN { $overwrite = 9; push @values, 10 }

for (my $loop; 0;) {
    BEGIN { $loop = 7 }
}
our $outside;
BEGIN { $outside = defined($loop) ? $loop : 'u' }

print $root, ':', value(), ':', value(), ':', scalar(@items), ':', $items[0], ':',
      $left, ':', scalar(@right), ':', $right[0], ':', $outside;
print ':', $overwrite, ':', scalar(@values), ':', $values[0];
END { print ':', $root }
