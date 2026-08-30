# frozen_string_literal: true

require 'optparse'

module Peruby
  # Command-line entry point for the interpreter.
  class CLI
    def self.run(argv, out: $stdout)
      new(argv, out:).run
    end

    def initialize(argv, out:)
      @argv = argv
      @out = out
    end

    def run
      parser.parse!(@argv)
      return 0 if @shown_version

      raise CompileError, 'no program supplied'
    rescue OptionParser::ParseError, CompileError => e
      warn e.message
      1
    end

    private

    def parser
      OptionParser.new do |options|
        options.banner = 'Usage: peruby [options] [programfile]'
        options.on('-v', '--version', 'Print the version') do
          @out.puts "peruby #{VERSION}"
          @shown_version = true
        end
      end
    end
  end
end
