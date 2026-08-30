#!/usr/bin/env perl
use strict;
use warnings;
no warnings 'numeric';
use JSON::PP;

my @values = (undef, '', '0', '0.0', '3abc', '  -4.5e2xx', 'abc', '.5', 0, 1, -1);
my @cases = map {
    my $value = $_;
    {
        input  => defined($value) ? "$value" : undef,
        truthy => $value ? JSON::PP::true : JSON::PP::false,
        number => 0 + ($value // 0),
        string => '' . ($value // ''),
    }
} @values;

print JSON::PP->new->canonical->pretty->encode(\@cases);
