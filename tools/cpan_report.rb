# frozen_string_literal: true

require 'open3'

# Validates and summarizes CPAN test-suite TAP produced by peruby.
module CpanReport
  module_function

  def classify(stdout, success:)
    return :failed unless success
    return :failed if stdout.match?(/^Bail out!/i)

    plans = stdout.lines.filter_map { |line| line.match(/^1\.\.(\d+)(?:\s+#\s*(.*))?\s*$/) }
    return :failed unless plans.one?

    plan = plans.first
    count = plan[1].to_i
    return plan[2]&.match?(/\bSKIP\b/i) ? :skipped : :failed if count.zero?

    results = stdout.lines.grep(/^(?:not )?ok\b/)
    return :failed unless results.length == count
    return :failed if results.any? { |line| line.start_with?('not ok') && !line.match?(/#\s*TODO\b/i) }

    :passed
  end

  def run(arguments)
    abort 'usage: cpan_report.rb DIST...' if arguments.empty?

    command = File.expand_path('../bin/peruby', __dir__)
    puts '| distribution | passed | skipped | files | rate |'
    puts '|---|---:|---:|---:|---:|'

    arguments.each do |argument|
      distribution = File.expand_path(argument)
      tests = Dir[File.join(distribution, 't/*.t')]
      results = tests.map do |test|
        stdout, _, status = Open3.capture3(command, '-I', File.join(distribution, 'lib'), test, chdir: distribution)
        classify(stdout, success: status.success?)
      end
      passed = results.count(:passed)
      skipped = results.count(:skipped)
      rate = tests.empty? ? 0 : (passed * 100.0 / tests.size).round(1)
      puts "| #{File.basename(distribution)} | #{passed} | #{skipped} | #{tests.size} | #{rate}% |"
    end
  end
end

CpanReport.run(ARGV) if $PROGRAM_NAME == __FILE__
