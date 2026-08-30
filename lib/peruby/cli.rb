# frozen_string_literal: true

require 'optparse'

module Peruby
  # Command-line entry point for the interpreter.
  class CLI
    def self.run(argv, out: $stdout, err: $stderr)
      new(argv, out:, err:).run
    end

    def initialize(argv, out:, err:)
      @argv = argv
      @out = out
      @err = err
    end

    def run
      parser.parse!(@argv)
      return 0 if @shown_version
      return dump_tokens if @dump_tokens
      return dump_ast if @dump_ast

      execute
    rescue OptionParser::ParseError => e
      @err.puts e.message
      1
    rescue CompileError => e
      @err.puts e.message
      @err.puts "Execution of #{@file} aborted due to compilation errors." if @file
      1
    rescue PerlError => e
      @err.print @runtime.error_message(e.message, file: @file)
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
        options.on('-e CODE', 'Execute one line of program') { |code| @code = code }
        options.on('-E CODE', 'Execute one line with features enabled') { |code| @code = code }
        options.on('-c', 'Check syntax only') { @check = true }
        options.on('-I DIRECTORY', 'Add a module search path') { |path| (@include_paths ||= []) << path }
        options.on('--interpreter MODE', %w[compiled tree], 'Select compiled or tree execution') do |mode|
          @interpreter = mode.to_sym
        end
        options.on('--refcount', 'Run DESTROY when tracked references are released') { @refcount = true }
      end
    end

    def dump_tokens
      @file = @argv.shift or raise CompileError, 'no program file supplied'
      Lexer.new(File.read(@file), file: @file).each { |token| @out.puts token }
      0
    end

    def dump_ast
      @file = @argv.shift or raise CompileError, 'no program file supplied'
      @out.puts Parser.parse(File.read(@file), file: @file).to_sexp.inspect
      0
    end

    def execute
      @file = @code ? '-e' : @argv.shift
      raise CompileError, 'no program supplied' unless @file

      source = @code || File.read(@file)
      @runtime = Runtime.new(stdout: @out, stderr: @err, refcount: @refcount)
      Array(@include_paths).reverse_each do |path|
        @runtime.stash.glob('INC').array.cells.unshift(Scalar.new(path))
      end
      unit = CompileUnit.new(runtime: @runtime, file: @file, interpreter: @interpreter || :compiled)
      if @check
        unit.compile(source)
        @out.puts "#{@file} syntax OK"
      else
        unit.run(source)
      end
      0
    ensure
      @runtime&.shutdown
    end
  end
end
