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
        context == :list ? [Scalar.new(code)] : code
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
  end
end
