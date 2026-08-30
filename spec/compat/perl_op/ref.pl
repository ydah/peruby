my $a = [1, 2];
print $a->[1], "\n";
my $h = {a => 3};
print $h->{a}, "\n";
$h->{nested} = [4, 5];
print $h->{nested}[0], "\n";
print ref($a), "\n";
