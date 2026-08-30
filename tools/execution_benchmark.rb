# frozen_string_literal: true

require 'stringio'
require File.join(ENV.fetch('PERUBY_LIB', File.expand_path('../lib', __dir__)), 'peruby')

ROOT = File.expand_path('..', __dir__)
RUNS = Integer(ENV.fetch('RUNS', 5))
INTERPRETER = ENV.fetch('INTERPRETER', 'compiled').to_sym

puts "| benchmark | #{INTERPRETER} execution (s) |"
puts '|---|---:|'

Dir[File.join(ROOT, 'bench/*.pl')].each do |script|
  runtime = Peruby::Runtime.new(stdout: StringIO.new)
  operation = Peruby::CompileUnit.new(runtime:, file: script, interpreter: INTERPRETER).compile(File.read(script))
  timings = RUNS.times.map do
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    operation.run(runtime.env, :void)
    Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
  end
  puts format('| %<file>s | %<time>.4f |', file: File.basename(script), time: timings.sort[RUNS / 2])
end
