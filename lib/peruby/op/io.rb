# frozen_string_literal: true

module Peruby
  module Op
    # Print operation with Perl output separators.
    class Print < Base
      def initialize(handle, arguments)
        @handle = handle
        @arguments = arguments
      end

      def run(env, context)
        values = @arguments ? @arguments.run(env, :list) : [env.fetch(:scalar, '_')]
        values.each { |cell| env.runtime.warning('uninitialized', 'Use of uninitialized value') if cell.get.nil? }
        separator = Conv.to_str(env.fetch(:scalar, ',').get)
        ending = Conv.to_str(env.fetch(:scalar, '\\').get)
        env.runtime.output(@handle, env).print(values.map { |cell| Conv.to_str(cell.get) }.join(separator), ending)
        context == :list ? [Scalar.new(1)] : 1
      end
    end

    # Formatted output using the Perl sprintf compatibility layer.
    class Printf < Base
      def initialize(handle, arguments)
        @handle = handle
        @arguments = arguments
      end

      def run(env, context)
        values = @arguments&.run(env, :list) || []
        format = Conv.to_str(values.shift&.get)
        env.runtime.output(@handle, env).print(Sprintf.format(format, values.map(&:get)))
        context == :list ? [Scalar.new(1)] : 1
      end
    end

    # print with an implicit trailing newline.
    class Say < Base
      def initialize(handle, arguments)
        @handle = handle
        @arguments = arguments
      end

      def run(env, context)
        values = @arguments ? @arguments.run(env, :list) : [env.fetch(:scalar, '_')]
        env.runtime.output(@handle, env).puts(values.map { |cell| Conv.to_str(cell.get) }.join)
        context == :list ? [Scalar.new(1)] : 1
      end
    end

    # Diamond/readline operation in scalar or list context.
    class Readline < Base
      def initialize(handle)
        @handle = handle
      end

      def run(env, context)
        separator = env.fetch(:scalar, '/').get
        if context == :list
          values = []
          loop do
            record = read(env, separator)
            break unless record

            values << Scalar.new(record)
          end
          return values
        end

        read(env, separator)
      end

      private

      def read(env, separator)
        return env.runtime.read_argv(separator) if @handle.empty?

        handle = resolve(env)
        value = handle.read_record(separator)
        env.runtime.note_input(handle) if value
        value
      end

      def resolve(env)
        return env.runtime.stash.glob('STDIN').io if @handle.nil? || @handle.empty?

        if @handle.start_with?('$')
          value = env.fetch(:scalar, @handle.delete_prefix('$')).get
          return value if value.is_a?(IOHandle)
          return value.target.io if value.is_a?(Ref) && value.target.is_a?(Glob)
        end
        lexical = env.fetch(:scalar, @handle).get
        return lexical if lexical.is_a?(IOHandle)

        env.runtime.stash.glob(@handle).io || raise(PerlError, "readline() on closed filehandle #{@handle}")
      end
    end

    # Perl's readline-in-while shorthand assigns $_ and tests definedness.
    class ReadlineCondition < Base
      def initialize(readline)
        @readline = readline
      end

      def run(env, context)
        value = @readline.run(env, :scalar)
        env.fetch(:scalar, '_').set(value)
        result = value.nil? ? '' : 1
        context == :list ? [Scalar.new(result)] : result
      end
    end
  end
end
