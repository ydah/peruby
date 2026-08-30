# frozen_string_literal: true

require 'open3'

ROOT = File.expand_path('..', __dir__)

def lines(command, script)
  stdout, = Open3.capture3(command, script)
  stdout.lines
end

puts '| file | passed | cases | rate |'
puts '|---|---:|---:|---:|'

Dir[File.join(ROOT, 'spec/compat/perl_op/*.pl')].each do |script|
  expected = lines('perl', script)
  actual = lines(File.join(ROOT, 'bin/peruby'), script)
  cases = [expected.size, actual.size].max
  passed = cases.times.count { |index| expected[index] == actual[index] }
  rate = cases.zero? ? 0 : (passed * 100.0 / cases).round(1)
  puts "| #{File.basename(script)} | #{passed} | #{cases} | #{rate}% |"
end
