# frozen_string_literal: true

require 'open3'

ROOT = File.expand_path('..', __dir__)
COMMAND = File.join(ROOT, 'bin/peruby')

abort 'usage: cpan_report.rb DIST...' if ARGV.empty?

puts '| distribution | passed | files | rate |'
puts '|---|---:|---:|---:|'

ARGV.each do |argument|
  distribution = File.expand_path(argument)
  tests = Dir[File.join(distribution, 't/*.t')]
  passed = tests.count do |test|
    stdout, _, status = Open3.capture3(COMMAND, '-I', File.join(distribution, 'lib'), test, chdir: distribution)
    status.success? && !stdout.match?(/^not ok\b/) && stdout.match?(/^(?:ok\b|1\.\.)/)
  end
  rate = tests.empty? ? 0 : (passed * 100.0 / tests.size).round(1)
  puts "| #{File.basename(distribution)} | #{passed} | #{tests.size} | #{rate}% |"
end
