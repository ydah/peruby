# frozen_string_literal: true

module Peruby
  # Minimal TAP producer shared by Test::More and Test::Simple.
  class TestBuilder
    Context = Struct.new(:tests_run, :planned, :indent)

    def initialize(output)
      @output = output
      @contexts = [Context.new(0, nil, '')]
    end

    def plan(count)
      current.planned = count.to_i
      @output.puts "#{current.indent}1..#{current.planned}"
      1
    end

    def ok(success, name = '')
      current.tests_run += 1
      label = name.to_s.empty? ? '' : " - #{name}"
      @output.puts "#{current.indent}#{success ? 'ok' : 'not ok'} #{current.tests_run}#{label}"
      success ? 1 : ''
    end

    def done_testing
      @output.puts "#{current.indent}1..#{current.tests_run}" unless current.planned
      1
    end

    def subtest(name)
      @output.puts "#{current.indent}# Subtest: #{name}"
      @contexts << Context.new(0, nil, "#{current.indent}    ")
      yield
      done_testing
      @contexts.pop
      ok(true, name)
    rescue StandardError
      @contexts.pop if @contexts.length > 1
      ok(false, name)
    end

    private

    def current = @contexts.last
  end
end
