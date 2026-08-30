package Counter;
sub new { return bless {value => 0}, "Counter"; }
sub inc { my ($self) = @_; my $value = $self->{value}; $self->{value} = $value + 1; }
package main;
my $counter = Counter->new();
my $i = 0;
while ($i < 50000) { $counter->inc(); $i += 1; }
print $counter->{value}, "\n";
