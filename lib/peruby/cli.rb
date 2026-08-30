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
      return dump_tokens if @dump_tokens
      return dump_ast if @dump_ast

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
        options.on('--dump-tokens', 'Print lexer tokens') { @dump_tokens = true }
        options.on('--dump-ast', 'Print the syntax tree') { @dump_ast = true }
      end
    end

    def dump_tokens
      file = @argv.shift or raise CompileError, 'no program file supplied'
      Lexer.new(File.read(file), file:).each { |token| @out.puts token }
      0
    end

    def dump_ast
      file = @argv.shift or raise CompileError, 'no program file supplied'
      @out.puts Parser.parse(File.read(file), file:).to_sexp.inspect
      0
    end
  end
end
