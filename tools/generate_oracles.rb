# frozen_string_literal: true

require 'fileutils'
require 'json'
require 'open3'

ROOT = File.expand_path('..', __dir__)
BASE = File.join(ROOT, 'spec/oracle')

GENERATORS = {
  'numeric' => ->(n) { "print #{n} * 3 + 1, \"\\n\";\n" },
  'string' => ->(n) { "print \"x\" x #{(n % 5) + 1}, \"#{n}\\n\";\n" },
  'regex' => ->(n) { "my $s=\"item#{n}\"; print $s =~ /^item#{n}$/, \"\\n\";\n" },
  'sprintf' => ->(n) { "printf \"%04d\\n\", #{n};\n" },
  'sort' => ->(n) { "print sort (#{n + 2},#{n},#{n + 1}), \"\\n\";\n" },
  'ref' => ->(n) { "my $r=[#{n},#{n + 1}]; print $r->[1], \"\\n\";\n" },
  'oo' => lambda { |n|
    "package C#{n}; sub v { #{n} } package main; my $o=bless {},\"C#{n}\"; print $o->v, \"\\n\";\n"
  },
  'io' => ->(n) { "print \"line#{n}\\n\";\n" },
  'context' => ->(n) { "my @a=(#{n},#{n + 1}); print scalar(@a),\":\",@a,\"\\n\";\n" },
  'local' => ->(n) { "my $x=#{n}; { my $x=#{n + 1}; print $x,\":\"; } print $x,\"\\n\";\n" }
}.freeze

GENERATORS.each do |category, generator|
  directory = File.join(BASE, category)
  FileUtils.mkdir_p(directory)
  50.times do |index|
    script = File.join(directory, format('case_%03d.pl', index))
    File.write(script, generator.call(index))
    stdout, stderr, status = Open3.capture3('perl', script)
    expected = { 'stdout' => stdout, 'stderr' => stderr, 'exit' => status.exitstatus }
    File.write("#{script}.expected", JSON.pretty_generate(expected) << "\n")
  end
end

puts "generated #{GENERATORS.size * 50} oracle scripts"
