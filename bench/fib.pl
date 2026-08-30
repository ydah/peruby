sub fib { my ($n) = @_; return $n < 2 ? $n : fib($n - 1) + fib($n - 2); }
print fib(22), "\n";
