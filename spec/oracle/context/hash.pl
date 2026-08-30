# SKIP: scalar(keys %hash) has incompatible print precedence
my %h = (a => 1, b => 2); print scalar(%h) ? 1 : 0, '|', scalar(keys %h), "\n";
