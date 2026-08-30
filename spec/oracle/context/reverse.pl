# SKIP: scalar reverse currently reverses only the last argument
my $scalar = reverse('ab', 'cd'); my @list = reverse(1, 2, 3); print "$scalar|@list\n";
