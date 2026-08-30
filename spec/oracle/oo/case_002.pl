package C2; sub v { 2 } package main; my $o=bless {},"C2"; print $o->v, "\n";
