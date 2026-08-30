package Greeter;
sub new { my ($class, $name) = @_; return bless {name => $name}, $class; }
sub hello { my ($self) = @_; print "Hello, ", $self->{name}, "\n"; }
package main;
Greeter->new("Ruby")->hello();
