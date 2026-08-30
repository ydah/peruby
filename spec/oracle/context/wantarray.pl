sub context { return !defined(wantarray) ? 'void' : wantarray ? 'list' : 'scalar' } my $s = context(); my @l = context(); context(); print "$s|@l\n";
