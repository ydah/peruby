# SKIP: list assignment from a subroutine call is not parsed yet
sub values { return (1, 2, 3) } my ($a, $b); my $n = (($a, $b) = values()); print "$n|$a|$b\n";
