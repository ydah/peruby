$ENV{TZ} = 'UTC'; my $scalar = localtime(0); my @list = localtime(0); print "$scalar|@list\n";
