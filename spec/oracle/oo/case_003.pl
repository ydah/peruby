package C3; sub v { 3 } package main; my $o=bless {},"C3"; print $o->v, "\n";
