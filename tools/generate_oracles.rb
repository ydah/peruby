# frozen_string_literal: true

require 'fileutils'
require 'json'
require 'open3'

ROOT = File.expand_path('..', __dir__)
BASE = File.join(ROOT, 'spec/oracle')

SPRINTF_CASES = begin
  cases = %w[d i u o x X b B].product([-255, -1, 0, 1, 7, 15, 255, 4096]).map do |conversion, value|
    %(printf "%#{conversion}\\n", #{value};\n)
  end
  cases.concat(%w[e E f g G].product([-1234.5, -1.25, 0, 0.125, 1.5, 12.3456, 1e10, 1e-6]).map do |format, value|
    %(printf "%#{format}\\n", #{value};\n)
  end)
  flags = ['%+d', '% d', '%08d', '%-8d', '%#x', '%#o', '%#b', '%.5d']
  cases.concat(flags.product([-12, 0, 12]).map do |format, value|
    %(printf "#{format}\\n", #{value};\n)
  end)
  cases.push(
    "printf \"%s\\n\", \"peruby\";\n", "printf \"%8s\\n\", \"ruby\";\n",
    "printf \"%-8s!\\n\", \"ruby\";\n", "printf \"%.3s\\n\", \"peruby\";\n",
    "printf \"%8.3s\\n\", \"peruby\";\n", "printf \"%c\\n\", 65;\n",
    "printf \"%c\\n\", 90;\n", "printf \"100%%\\n\";\n",
    "printf \"%*d\\n\", 6, 12;\n", "printf \"%*d!\\n\", -6, 12;\n",
    "printf \"%.*f\\n\", 2, 1.25;\n", "printf \"%*.*f\\n\", 8, 3, 1.25;\n",
    "printf \"%2\\$s:%1\\$s\\n\", \"a\", \"b\";\n", "printf \"%2\\$d:%1\\$d\\n\", 10, 20;\n",
    "printf \"%vd\\n\", \"AB\";\n", "printf \"%vX\\n\", \"AB\";\n",
    "printf \"%vo\\n\", \"AB\";\n", "printf \"%vb\\n\", \"AB\";\n",
    "printf \"%#x:%#X\\n\", 255, 255;\n", "printf \"%+08d\\n\", 42;\n",
    "printf \"%-#8x!\\n\", 42;\n", "printf \"%.0f:%.4g\\n\", 1.5, 12.3456;\n"
  )
  cases.freeze
end

GENERATORS = {
  'numeric' => ->(n) { "print #{n} * 3 + 1, \"\\n\";\n" },
  'string' => ->(n) { "print \"x\" x #{(n % 5) + 1}, \"#{n}\\n\";\n" },
  'regex' => ->(n) { "my $s=\"item#{n}\"; print $s =~ /^item#{n}$/, \"\\n\";\n" },
  'sprintf' => ->(n) { SPRINTF_CASES.fetch(n) },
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
  (category == 'sprintf' ? SPRINTF_CASES.length : 50).times do |index|
    script = File.join(directory, format('case_%03d.pl', index))
    File.write(script, generator.call(index))
    stdout, stderr, status = Open3.capture3('perl', script)
    expected = { 'stdout' => stdout, 'stderr' => stderr, 'exit' => status.exitstatus }
    File.write("#{script}.expected", JSON.pretty_generate(expected) << "\n")
  end
end

puts "generated #{((GENERATORS.size - 1) * 50) + SPRINTF_CASES.length} oracle scripts"
