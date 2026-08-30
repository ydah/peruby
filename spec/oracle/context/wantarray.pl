# SKIP: evaluator is implemented in P4-P6
sub context { return !defined(wantarray) ? 'void' : wantarray ? 'list' : 'scalar' } my $s = context(); my @l = context(); context(); print "$s|@l\n";
