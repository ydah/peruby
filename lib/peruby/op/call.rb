# frozen_string_literal: true

module Peruby
  module Op
    # Runtime subroutine definition.
    class SubDef < Base
      def initialize(name, body)
        @name = name
        @body = body
      end

      def run(env, _context)
        code = Code.new(@name, @body, env.capture)
        env.runtime.stash.glob(@name).code = code
        code
      end
    end

    # Anonymous closure creation.
    class AnonSub < Base
      def initialize(body)
        @body = body
      end

      def run(env, context)
        code = Code.new(nil, @body, env.capture)
        value = Ref.new(code)
        context == :list ? [Scalar.new(value)] : value
      end
    end

    # User subroutine invocation.
    class Call < Base
      def initialize(name, arguments)
        @name = name
        @arguments = arguments
      end

      def run(env, context)
        code = env.runtime.stash.glob(@name).code
        raise PerlError, "Undefined subroutine &#{@name} called" unless code

        env.runtime.call(code, @arguments.argument_cells(env), context)
      end
    end

    # Invocation through a code reference.
    class CodeCall < Base
      def initialize(receiver, arguments)
        @receiver = receiver
        @arguments = arguments
      end

      def run(env, context)
        code = @receiver.run(env, :scalar)
        code = code.target if code.is_a?(Ref) && code.kind == 'CODE'
        raise PerlError, 'Not a CODE reference' unless code.is_a?(Code)

        env.runtime.call(code, @arguments.argument_cells(env), context)
      end
    end

    # Non-local subroutine return.
    class Return < Base
      def initialize(expression)
        @expression = expression
      end

      def run(env, _context)
        throw :peruby_return, @expression&.run(env, env.want)
      end
    end

    # Perl ref() result.
    class RefKind < Base
      def initialize(expression)
        @expression = expression
      end

      def run(env, context)
        value = @expression.run(env, :scalar)
        result = value.is_a?(Ref) ? value.ref_string : ''
        context == :list ? [Scalar.new(result)] : result
      end
    end

    # Array push with autovivifying dereference support.
    class Push < Base
      def initialize(array, values)
        @array = array
        @values = values
      end

      def run(env, context)
        array = @array.lvalue(env, :scalar)
        raise PerlError, 'Type of arg 1 to push must be array' unless array.is_a?(PerlArray)

        values = @values.flat_map { |value| value.argument_cells(env) }.map(&:copy)
        array.cells.concat(values)
        result = array.size
        context == :list ? [Scalar.new(result)] : result
      end
    end

    # Perl exists() over array/hash elements and slices.
    class Exists < Base
      def initialize(expression)
        @expression = expression
      end

      def run(env, context)
        result = @expression.respond_to?(:exists?) && @expression.exists?(env) ? 1 : ''
        context == :list ? [Scalar.new(result)] : result
      end
    end

    # Perl delete() over array/hash elements and slices.
    class Delete < Base
      def initialize(expression)
        @expression = expression
      end

      def run(env, context)
        values = @expression.respond_to?(:delete) ? @expression.delete(env) : []
        return values.map { |value| Scalar.new(value) } if context == :list

        values.last
      end
    end
  end
end
