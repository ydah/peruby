package C42; sub v { 42 } package main; my $o=bless {},"C42"; print $o->v, "\n";
