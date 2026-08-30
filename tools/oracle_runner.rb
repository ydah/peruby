# frozen_string_literal: true

require 'json'
require 'open3'
require 'tempfile'

ROOT = File.expand_path('..', __dir__)
RECORD = ARGV.delete('--record')

def run(*command)
  stdout, stderr, status = Open3.capture3(*command)
  { 'stdout' => stdout, 'stderr' => stderr, 'exit' => status.exitstatus }
end

def diff(expected, actual)
  Tempfile.create(%w[expected .json]) do |left|
    Tempfile.create(%w[actual .json]) do |right|
      left.write(JSON.pretty_generate(expected))
      left.flush
      right.write(JSON.pretty_generate(actual))
      right.flush
      return Open3.capture3('diff', '-u', left.path, right.path).first
    end
  end
end

scripts = Dir[File.join(ROOT, 'spec/oracle/**/*.pl')]
counts = Hash.new(0)
perl = system('perl', '-v', out: File::NULL, err: File::NULL)

scripts.each do |script|
  if File.foreach(script).first&.match?(/#\s*SKIP:/)
    counts[:skipped] += 1
    next
  end

  expected_path = "#{script}.expected"
  expected = perl ? run('perl', script) : JSON.parse(File.read(expected_path))
  if RECORD
    File.write(expected_path, JSON.pretty_generate(expected) << "\n")
    counts[:recorded] += 1
    next
  end
  actual = run(File.join(ROOT, 'bin/peruby'), script)
  if actual == expected
    counts[:passed] += 1
  else
    counts[:failed] += 1
    warn "FAIL: #{script.delete_prefix("#{ROOT}/")}"
    warn diff(expected, actual)
  end
end

puts counts.sort.map { |name, count| "#{count} #{name}" }.join(', ')
exit 1 if counts[:failed].positive?
