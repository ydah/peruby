my %count;
for my $word (split /\s+/, "the quick brown fox the fox") {
  my $current = $count{$word};
  $count{$word} = $current + 1;
}
print "fox=", $count{fox}, "\n";
