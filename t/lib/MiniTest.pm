package MiniTest;

our $count = 0;

sub ok {
    my ($value, $name) = @_;
    $count += 1;
    print($value ? "ok " : "not ok ", $count, defined($name) ? " - $name" : "", "\n");
    return $value ? 1 : 0;
}

sub is {
    my ($got, $expected, $name) = @_;
    return ok(defined($got) && defined($expected) && $got eq $expected, $name);
}

sub done_testing {
    print "1..$count\n";
    return 1;
}

1;
