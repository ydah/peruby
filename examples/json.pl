use JSON::PP qw(encode_json);
print encode_json({language => "Perl", numbers => [1, 2, 3]}), "\n";
