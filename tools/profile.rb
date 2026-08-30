# frozen_string_literal: true

require 'stringio'
require_relative '../lib/peruby'

script = File.expand_path(ARGV.fetch(0), File.expand_path('..', __dir__))
runtime = Peruby::Runtime.new(stdout: StringIO.new)
operation = Peruby::CompileUnit.new(runtime:, file: script).compile(File.read(script))
counts = Hash.new(0)
root = File.expand_path('../lib/peruby', __dir__)
trace = TracePoint.new(:call) do |event|
  counts[[event.defined_class, event.method_id]] += 1 if event.path.start_with?(root)
end

started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
trace.enable { operation.run(runtime.env, :void) }
elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started

puts format('script: %<script>s (%<elapsed>.4fs)', script:, elapsed:)
counts.sort_by { |_, count| -count }.first(15).each do |(owner, method), count|
  puts format('%<count>8d %<owner>s#%<method>s', count:, owner:, method:)
end
