package C5; sub v { 5 } package main; my $o=bless {},"C5"; print $o->v, "\n";
