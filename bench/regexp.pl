my $i = 0;
my $matched = 0;
while ($i < 100000) { if ("item-$i" =~ /^item-\d+$/) { $matched += 1; } $i += 1; }
print $matched, "\n";
