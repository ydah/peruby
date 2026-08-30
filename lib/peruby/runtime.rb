# frozen_string_literal: true

require_relative 'runtime/env'
require_relative 'runtime/interpolation'
require_relative 'runtime/code'

module Peruby
  # Process-wide interpreter state.
  class Runtime # rubocop:disable Metrics/ClassLength
    attr_reader :stash, :stdout, :stderr, :match_state, :mro, :module_loader, :test_builder, :current_file,
                :local_stack,
                :file_stat_path, :last_input_handle

    # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength
    def initialize(stdin: $stdin, stdout: $stdout, stderr: $stderr, refcount: false)
      @stash = Stash.new
      @stdout = stdout
      @stderr = stderr
      @match_state = MatchState.new
      @local_stack = LocalStack.new
      @mro = MRO.new(@stash)
      @refcount = refcount
      @objects = {}.compare_by_identity
      @destroyed = {}.compare_by_identity
      @module_loader = ModuleLoader.new(self)
      @test_builder = TestBuilder.new(stdout)
      @current_file = '-e'
      @phases = Hash.new { |phases, name| phases[name] = [] }
      @overloads = {}
      @warnings = Set.new
      @warning_switch = @stash.glob('^W').scalar
      @stash.glob('$').scalar.set(Process.pid)
      @stash.glob('SIG').hash = PerlHash.new { |name, value| install_signal(name, value) }
      env_cells = ENV.to_h { |name, value| [name, Scalar.new(value)] }
      @stash.glob('ENV').hash = PerlHash.new(env_cells) { |name, value| update_environment(name, value) }
      @stash.glob('"').scalar.set(' ')
      @stash.glob(',').scalar.set(nil)
      @stash.glob('\\').scalar.set(nil)
      @stash.glob('/').scalar.set("\n")
      @stdin_handle = IOHandle.new(stdin)
      @stash.glob('STDIN').io = @stdin_handle
      @stash.glob('STDOUT').io = IOHandle.new(stdout)
      @stash.glob('STDERR').io = IOHandle.new(stderr)
      @stash.glob('ARGVOUT').io = IOHandle.new(stdout)
      @selected_output = @stash.glob('STDOUT').io
      @stash.glob('|').scalar = Scalar.new { |value| @selected_output.io.sync = Conv.truthy?(value) }
      @stash.glob('INC').array.cells << Scalar.new('.')
    end

    def env
      Env.new(self)
    end

    def output(handle, env = nil)
      return @selected_output.io unless handle

      if env && handle
        lexical = env.fetch(:scalar, handle).get
        return lexical.io if lexical.is_a?(IOHandle)
      end
      @stash.glob(handle).io&.io || (handle == 'STDERR' ? @stderr : @stdout)
    end

    def select_output(handle = nil)
      previous = @selected_output
      @selected_output = handle if handle
      previous
    end

    def read_argv(separator)
      loop do
        open_next_argv unless @argv_handle || @argv_finished
        return nil unless @argv_handle

        value = @argv_handle.read_record(separator)
        if value
          @last_input_handle = @argv_handle
          @argv_lineno = (@argv_lineno || 0) + 1
          @stash.glob('.').scalar.set(@argv_lineno)
          return value
        end
        @argv_handle.close unless @argv_handle.equal?(@stdin_handle)
        @argv_handle = nil
      end
    end

    def note_input(handle)
      @last_input_handle = handle
      @stash.glob('.').scalar.set(handle.lineno)
    end

    def match!(match, subject)
      @match_state = MatchState.new(match, subject)
    end

    def with_match_scope
      previous = @match_state
      yield
    ensure
      @match_state = previous
    end

    def with_file(file)
      previous = @current_file
      @current_file = file
      yield
    ensure
      @current_file = previous
    end

    def error_message(message, file: @current_file, line: 1)
      message.end_with?("\n") ? message : "#{message} at #{file} line #{line}.\n"
    end

    def die(values, file: @current_file, line: 1)
      object = values.one? && values.first.is_a?(Ref) ? values.first : nil
      text = values.map { |value| Conv.to_str(value) }.join
      message = object ? Conv.to_str(object) : error_message(text, file:, line:)
      handler = @stash.glob('SIG').hash.fetch('__DIE__')
      handler = handler.target if handler.is_a?(Ref) && handler.kind == 'CODE'
      previous = @handling_die
      @handling_die = true
      call(handler, [Scalar.new(object || message)], :void) if handler.is_a?(Code) && !previous
      raise PerlError.new(message, value: object || message, formatted: true)
    ensure
      @handling_die = previous
    end

    def call(code, arguments, context)
      return call_compiled(code, arguments, context) if code.body.is_a?(Op::Compiled)

      validate_prototype(code, arguments.length)
      with_match_scope do
        @local_stack.within do
          loop do
            env = code.environment.fork(want: context, package: code.package, state_owner: code)
            env.bind(:array, '_', PerlArray.new(arguments))
            result = code.body.run_subroutine(env, context)
            if result.is_a?(GotoRequest)
              code = result.code
              next
            end
            return context == :list ? Array(result).map(&:copy) : result
          end
        end
      end
    end

    def call_compiled(code, arguments, context)
      validate_prototype(code, arguments.length) if code.prototype
      previous_match = @match_state
      @local_stack.within do
        loop do
          env = code.environment.call_frame(arguments, want: context, package: code.package, state_owner: code)
          result = code.body.run_subroutine(env, context)
          if result.is_a?(GotoRequest)
            code = result.code
            next
          end
          return context == :list ? Array(result).map(&:copy) : result
        end
      end
    ensure
      @match_state = previous_match
    end

    def validate_prototype(code, count)
      prototype = code.prototype
      return if prototype.nil?

      required, _, optional = prototype.partition(';')
      minimum = prototype_arity(required.delete_suffix('@').delete_suffix('%'))
      maximum = required.match?(/[@%]\z/) ? nil : minimum + prototype_arity(optional)
      return if count >= minimum && (maximum.nil? || count <= maximum)

      raise PerlError, "Wrong number of arguments for #{code.name || 'anonymous subroutine'}"
    end

    def prototype_arity(prototype)
      prototype.scan(/\\?[$@%&*+_]/).length
    end

    def with_warning_scope
      previous = @warnings.dup
      yield
    ensure
      @warnings = previous
    end

    def configure_warnings(categories, disable: false)
      selected = categories.empty? ? %w[uninitialized numeric once redefine] : categories
      disable ? @warnings.subtract(selected) : @warnings.merge(selected)
    end

    def warning_enabled?(category)
      @warnings.include?(category) || Conv.truthy?(@warning_switch.get)
    end

    def warnings_active?
      !@warnings.empty? || Conv.truthy?(@warning_switch.get)
    end

    def warning_categories = @warnings.dup

    def warning(category, message)
      return unless warning_enabled?(category)

      emit_warning(message)
    end

    def emit_warning(message, file: @current_file, line: 1)
      formatted = error_message(message, file:, line:)
      handler = @stash.glob('SIG').hash.fetch('__WARN__')
      handler = handler.target if handler.is_a?(Ref) && handler.kind == 'CODE'
      return call(handler, [Scalar.new(formatted)], :void) if handler.is_a?(Code)

      @stderr.print(formatted)
    end

    def number(value)
      warning('uninitialized', 'Use of uninitialized value') if value.nil?
      warning('numeric', %(Argument "#{value}" isn't numeric)) if value.is_a?(String) && !Conv::NUM_RE.match?(value)
      Conv.to_num(value)
    end

    def file_stat(path, lstat: false)
      return @file_stat if path == '_'

      @file_stat_path = path
      @file_stat = nil
      @file_stat = File.public_send(lstat ? :lstat : :stat, path)
    end

    def register_object(reference)
      @objects[reference] = true
    end

    def release(reference)
      destroy(reference) if @refcount
    end

    def shutdown
      run_phase(:end, reverse: true)
      @objects.each_key { |reference| destroy(reference) }
    end

    def install_signal(name, value)
      return if %w[__DIE__ __WARN__].include?(name)

      handler = value.is_a?(Ref) && value.kind == 'CODE' ? value.target : value
      return Signal.trap(name, handler || 'DEFAULT') unless handler.is_a?(Code)

      Signal.trap(name) { call(handler, [Scalar.new(name)], :void) }
    rescue ArgumentError => e
      raise PerlError, e.message
    end

    def update_environment(name, value)
      value.nil? ? ENV.delete(name) : ENV[name] = Conv.to_str(value)
    end

    def register_overload(package, pairs, disable: false)
      return @overloads.delete(package) if disable

      @overloads[package] = pairs
    end

    def overloads? = !@overloads.empty?

    def overloaded(reference, operator, other = nil, swapped: false)
      table = overload_table(reference)
      return [false, nil] unless table

      method = table[operator] || table['nomethod']
      return [false, nil] unless method

      entry = @mro.resolve(reference.blessed, Conv.to_str(method), autoload: false)
      return [false, nil] unless entry

      arguments = [Scalar.new(reference), Scalar.new(other), Scalar.new(swapped ? 1 : '')]
      arguments << Scalar.new(operator) if table[operator].nil?
      [true, call(entry.last, arguments, :scalar)]
    end

    def overload_table(reference)
      return unless reference.is_a?(Ref) && reference.blessed

      @mro.lineage(reference.blessed).filter_map { |package| @overloads[package] }.first
    end

    def open_next_argv
      cell = @stash.glob('ARGV').array.cells.shift
      if cell
        path = Conv.to_str(cell.get)
        @stash.glob('ARGV').scalar.set(path)
        @argv_handle = path == '-' ? @stdin_handle : IOHandle.new(File.open(path))
      elsif !defined?(@argv_started)
        @argv_started = true
        @stash.glob('ARGV').scalar.set('-')
        @argv_handle = @stdin_handle
      else
        @argv_finished = true
      end
    end

    def register_phase(kind, operation, env: self.env)
      @phases[kind] << [operation, env]
    end

    def run_phase(kind, reverse: false)
      operations = @phases.delete(kind) || []
      operations.reverse! if reverse
      operations.each { |operation, phase_env| operation.run(phase_env, :void) }
    end

    def destroy(reference)
      return unless reference.is_a?(Ref) && reference.blessed
      return if @destroyed[reference]

      @destroyed[reference] = true
      entry = @mro.resolve(reference.blessed, 'DESTROY')
      call(entry.last, [Scalar.new(reference)], :void) if entry
    end
  end
end
