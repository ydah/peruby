# frozen_string_literal: true

require 'bundler/gem_tasks'
require 'open3'
require 'rake/testtask'

GRAMMAR_Y = 'lib/peruby/parser/grammar.y'
GRAMMAR_RB = 'lib/peruby/parser/grammar.rb'
GRAMMAR_OUTPUT = 'tmp/grammar.output'

file GRAMMAR_RB => GRAMMAR_Y do |task|
  mkdir_p 'tmp'
  sh 'racc', '-F', '-o', task.name, '-v', '-O', GRAMMAR_OUTPUT, GRAMMAR_Y
end

desc 'Generate the parser'
task parser: GRAMMAR_RB

namespace :grammar do
  desc 'Check that the generated grammar has no undocumented conflicts'
  task check: :parser do
    ruby 'tools/conflict_check.rb', GRAMMAR_OUTPUT
  end
end

Rake::TestTask.new(:test) do |task|
  task.libs << 'test'
  task.pattern = 'test/**/*_test.rb'
end

desc 'Run Perl TAP tests with peruby'
task :t do
  files = Dir['t/*.t']
  tests = files.sum do |file|
    stdout, stderr, status = Open3.capture3('bin/peruby', '-I', 't/lib', file)
    print stdout
    warn stderr unless stderr.empty?
    planned = stdout.lines.filter_map { |line| line[/^1\.\.(\d+)/, 1]&.to_i }.last
    passed = stdout.lines.count { |line| line.match?(/^ok \d+/) }
    failed = stdout.lines.any? { |line| line.match?(/^not ok \d+/) }
    raise "#{file}: invalid or failing TAP" unless status.success? && planned == passed && !failed

    passed
  end
  puts "#{files.length} file(s), #{tests} test(s), all successful"
end

desc 'Compare oracle scripts with perl'
task :oracle do
  ruby 'tools/oracle_runner.rb'
end

namespace :oracle do
  desc 'Record oracle results from perl'
  task :record do
    ruby 'tools/oracle_runner.rb', '--record'
  end
end

namespace :compat do
  desc 'Report compatibility for the migrated perl op tests'
  task :perl do
    ruby 'tools/compat_report.rb'
  end

  desc 'Report compatibility for unpacked CPAN distributions'
  task :cpan do
    ruby 'tools/cpan_report.rb', *ENV.fetch('DISTS', '').split
  end
end

desc 'Run RuboCop'
task :rubocop do
  sh 'rubocop', '--cache', 'false'
end

desc 'Compare peruby and perl benchmark timings'
task :bench do
  ruby 'tools/benchmark.rb'
end

namespace :bench do
  desc 'Measure compiled execution without process startup'
  task :execution do
    ruby 'tools/execution_benchmark.rb'
  end
end

desc 'Count interpreter method calls for one benchmark'
task :profile do
  ruby 'tools/profile.rb', ENV.fetch('SCRIPT', 'bench/fib.pl')
end

task default: %i[parser test grammar:check]
