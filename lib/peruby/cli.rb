# frozen_string_literal: true

require 'optparse'
require 'pp'

module Peruby
  # Command-line entry point for the interpreter.
  class CLI
    def self.run(argv, input: $stdin, out: $stdout, err: $stderr)
      new(argv, input:, out:, err:).run
    end

    def initialize(argv, input:, out:, err:)
      @argv = argv
      @input = input
      @out = out
      @err = err
      @debug = ENV.fetch('PERUBY_DEBUG', '').split(',')
    end

    def run
      parser.order!(@argv)
      return 0 if @shown_version
      return dump_tokens if @dump_tokens
      return dump_ast if @dump_ast
      return dump_ops if @dump_ops

      execute
    rescue OptionParser::ParseError => e
      @err.puts e.message
      1
    rescue CompileError => e
      @err.puts e.message
      @err.puts "Execution of #{@file} aborted due to compilation errors." if @file
      1
    rescue PerlExit => e
      status = @runtime && @runtime.stash.glob('?').scalar.get
      status.nil? ? e.status : Conv.to_num(status).to_i
    rescue PerlError => e
      @err.print(e.formatted? ? e.message : @runtime.error_message(e.message, file: @file))
      1
    end

    private

    # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength
    def parser
      # rubocop:disable-next Metrics/BlockLength
      OptionParser.new do |options|
        options.banner = 'Usage: peruby [options] [programfile]'
        options.on('-v', '--version', 'Print the version') do
          @out.puts "peruby #{VERSION}"
          @shown_version = true
        end
        options.on('--dump-tokens', 'Print lexer tokens') { @dump_tokens = true }
        options.on('--dump-ast', 'Print the syntax tree') { @dump_ast = true }
        options.on('--dump-ops', 'Print the operation tree') { @dump_ops = true }
        options.on('--trace-ops', 'Trace operation execution') do
          @trace_ops = true
          @interpreter = :tree
        end
        options.on('-e CODE', 'Execute one line of program') { |code| @code = code }
        options.on('-E CODE', 'Execute one line with features enabled') { |code| @code = code }
        options.on('-c', 'Check syntax only') { @check = true }
        options.on('-n', 'Run the program for each input record') { @loop = true }
        options.on('-p', 'Run and print each input record') { @loop = @print_loop = true }
        options.on('-l', 'Chomp input and append a newline to print') { @line_end = true }
        options.on('-a', 'Autosplit input into @F') { @autosplit = true }
        options.on('-F PATTERN', 'Autosplit pattern') do |pattern|
          @split_pattern = pattern
          @autosplit = true
        end
        options.on('-0[OCTAL]', 'Set the input record separator') { |octal| @separator = separator(octal) }
        options.on('-M MODULE', 'Use a module before the program') { |name| (@use_modules ||= []) << name }
        options.on('-m MODULE', 'Load a module without imports') { |name| (@load_modules ||= []) << name }
        options.on('-s', 'Set script switches as package variables') { @script_switches = true }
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

    def dump_ops
      @file = @argv.shift or raise CompileError, 'no program file supplied'
      @runtime = Runtime.new(stdin: @input, stdout: @out, stderr: @err)
      PP.pp(CompileUnit.new(runtime: @runtime, file: @file, interpreter: :tree).compile(File.read(@file)), @out)
      0
    ensure
      @runtime&.shutdown
    end

    def execute
      @file = @code ? '-e' : @argv.shift
      raise CompileError, 'no program supplied' unless @file

      source = module_prelude + (@code || File.read(@file))
      debug_source(source)
      @runtime = Runtime.new(stdin: @input, stdout: @out, stderr: @err, refcount: @refcount)
      configure_runtime
      unit = CompileUnit.new(runtime: @runtime, file: @file, interpreter: @interpreter || :compiled)
      if @check
        unit.compile(source)
        @out.puts "#{@file} syntax OK"
      else
        operation = unit.compile(source)
        @runtime.run_phase(:init)
        run_operation(operation)
      end
      0
    ensure
      @runtime&.shutdown
    end

    def debug_source(source)
      Lexer.new(source, file: @file).each { |token| @err.puts "lexer #{token}" } if @debug.include?('lexer')
      @err.puts "parser #{Parser.parse(source, file: @file).to_sexp.inspect}" if @debug.include?('parser')
    end

    def run_operation(operation)
      execute = -> { @loop ? run_input_loop(operation) : operation.run(@runtime.env, :void) }
      return execute.call unless @trace_ops

      trace = TracePoint.new(:call) do |event|
        next unless event.method_id == :run && event.self.is_a?(Op::Base)

        @err.puts "run #{event.self.class.name.delete_prefix('Peruby::Op::')}"
      end
      trace.enable(&execute)
    end

    def configure_runtime
      Array(@include_paths).reverse_each do |path|
        @runtime.stash.glob('INC').array.cells.unshift(Scalar.new(path))
      end
      Array(@load_modules).each { |name| load_module(name) }
      configure_arguments
      @runtime.stash.glob('/').scalar.set(record_separator)
      @runtime.stash.glob('\\').scalar.set("\n") if @line_end
    end

    def configure_arguments
      if @script_switches
        @argv.delete_if do |argument|
          next false unless argument.match?(/\A-[A-Za-z_]\w*(?:=.*)?\z/)

          name, value = argument.delete_prefix('-').split('=', 2)
          @runtime.stash.glob(name).scalar.set(value || 1)
          true
        end
      end
      cells = @argv.map { |argument| Scalar.new(argument) }
      @runtime.stash.glob('ARGV').array.cells.replace(cells)
    end

    def load_module(name)
      if Op::Use::CORE.include?(name)
        @runtime.stash.glob('INC').hash.slot("#{name.gsub('::', '/')}.pm").set('(peruby internal)')
      else
        @runtime.module_loader.require_module(name)
      end
    end

    def module_prelude
      Array(@use_modules).map do |specification|
        name, imports = specification.split('=', 2)
        imports ? "use #{name} qw(#{imports.tr(',', ' ')});\n" : "use #{name};\n"
      end.join
    end

    def run_input_loop(operation)
      each_input_record do |record|
        record = record.delete_suffix(record_separator.to_s) if @line_end && record_separator
        @runtime.stash.glob('_').scalar.set(record)
        autosplit(record) if @autosplit
        operation.run(@runtime.env, :void)
        @out.print(Conv.to_str(@runtime.stash.glob('_').scalar.get), @line_end ? "\n" : '') if @print_loop
      end
    end

    def each_input_record(&block)
      return each_record(@input, &block) if @argv.empty?

      @argv.each do |path|
        File.open(path) { |input| each_record(input, &block) }
      end
    end

    def each_record(input, &block)
      return block.call(input.read) unless record_separator

      input.each_line(record_separator, &block)
    end

    def autosplit(record)
      fields = @split_pattern ? record.split(RegexpCompiler.compile(@split_pattern)) : record.split
      @runtime.stash.glob('F').array.cells.replace(fields.map { |field| Scalar.new(field) })
    end

    def record_separator
      defined?(@separator) ? @separator : "\n"
    end

    def separator(octal)
      value = octal || '0'
      return nil if value == '777'

      value.to_i(8).chr
    end
  end
end
