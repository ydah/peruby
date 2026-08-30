# frozen_string_literal: true

require_relative 'runtime/env'
require_relative 'runtime/interpolation'
require_relative 'runtime/code'

module Peruby
  # Process-wide interpreter state.
  class Runtime
    attr_reader :stash, :stdout, :stderr, :match_state, :mro, :module_loader, :test_builder, :current_file,
                :file_stat_path

    # rubocop:disable-next Metrics/AbcSize
    def initialize(stdin: $stdin, stdout: $stdout, stderr: $stderr, refcount: false)
      @stash = Stash.new
      @stdout = stdout
      @stderr = stderr
      @match_state = MatchState.new
      @mro = MRO.new(@stash)
      @refcount = refcount
      @objects = {}.compare_by_identity
      @destroyed = {}.compare_by_identity
      @module_loader = ModuleLoader.new(self)
      @test_builder = TestBuilder.new(stdout)
      @current_file = '-e'
      @phases = Hash.new { |phases, name| phases[name] = [] }
      @warnings = Set.new
      @warning_switch = @stash.glob('^W').scalar
      @stash.glob('$').scalar.set(Process.pid)
      @stash.glob('SIG').hash = PerlHash.new { |name, value| install_signal(name, value) }
      @stash.glob('"').scalar.set(' ')
      @stash.glob(',').scalar.set(nil)
      @stash.glob('\\').scalar.set(nil)
      @stash.glob('/').scalar.set("\n")
      @stash.glob('STDIN').io = IOHandle.new(stdin)
      @stash.glob('STDOUT').io = IOHandle.new(stdout)
      @stash.glob('STDERR').io = IOHandle.new(stderr)
      @stash.glob('INC').array.cells << Scalar.new('.')
    end

    def env
      Env.new(self)
    end

    def output(handle, env = nil)
      if env && handle
        lexical = env.fetch(:scalar, handle).get
        return lexical.io if lexical.is_a?(IOHandle)
      end
      @stash.glob(handle || 'STDOUT').io&.io || (handle == 'STDERR' ? @stderr : @stdout)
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
      validate_prototype(code, arguments.length)
      with_match_scope do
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

    def register_phase(kind, operation)
      @phases[kind] << operation
    end

    def run_phase(kind, reverse: false)
      operations = @phases.delete(kind) || []
      operations.reverse! if reverse
      operations.each { |operation| operation.run(env, :void) }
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
