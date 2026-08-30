# SKIP: evaluator is implemented in P4-P6
sub values { return (1, 2, 3) } my ($a, $b); my $n = (($a, $b) = values()); print "$n|$a|$b\n";
