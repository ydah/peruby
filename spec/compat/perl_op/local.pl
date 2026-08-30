my $x = 1;
{ my $x = 2; print "$x\n" }
print "$x\n";
$main::value = 3;
{ local $main::value = 4; print "$main::value\n" }
print "$main::value\n";
