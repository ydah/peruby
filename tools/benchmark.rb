# frozen_string_literal: true

require 'open3'
require 'shellwords'

ROOT = File.expand_path('..', __dir__)
RUNS = Integer(ENV.fetch('RUNS', 3))
COMMANDS = {
  perl: ['perl'],
  peruby: [ENV.fetch('PERUBY', File.join(ROOT, 'bin/peruby')), *Shellwords.split(ENV.fetch('PERUBY_ARGS', ''))]
}.freeze

def measure(command, script)
  RUNS.times.map do
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    _, stderr, status = Open3.capture3(*command, script)
    abort stderr unless status.success?
    Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
  end.sort[RUNS / 2]
end

puts '| benchmark | perl (s) | peruby (s) | ratio |'
puts '|---|---:|---:|---:|'

Dir[File.join(ROOT, 'bench/*.pl')].each do |script|
  timings = COMMANDS.transform_values { |command| measure(command, script) }
  puts format('| %<file>s | %<perl>.4f | %<peruby>.4f | %<ratio>.1fx |',
              file: File.basename(script), perl: timings[:perl], peruby: timings[:peruby],
              ratio: timings[:peruby] / timings[:perl])
end
