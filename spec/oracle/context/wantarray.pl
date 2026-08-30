# SKIP: wantarray and defined without parentheses are not parsed yet
sub context { return !defined(wantarray) ? 'void' : wantarray ? 'list' : 'scalar' } my $s = context(); my @l = context(); context(); print "$s|@l\n";
