use feature qw(state);

state $top;
BEGIN { $top = 2 }

state @items;
BEGIN { push @items, 3 }

state @reset = (1);
BEGIN { push @reset, 9 }

sub named {
    state $value;
    BEGIN { $value = 4 }
    return defined($value) ? $value : 'u';
}

my $anonymous = sub {
    state $value;
    BEGIN { $value = 5 }
    return defined($value) ? $value : 'u';
};

print $top, ':', scalar(@items), ':', $items[0], ':', scalar(@reset), ':', $reset[0], ':',
      named(), ':', named(), ':', $anonymous->(), ':', $anonymous->();
