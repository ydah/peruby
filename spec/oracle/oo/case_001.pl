package C1; sub v { 1 } package main; my $o=bless {},"C1"; print $o->v, "\n";
