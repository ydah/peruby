# frozen_string_literal: true

module Peruby
  # Executable operation tree.
  module Op
    # Base evaluation protocol. Context is one of :scalar, :list, or :void.
    class Base
      def run(_env, _context)
        raise NotImplementedError
      end

      def lvalue(_env, _context)
        raise PerlError, "Can't modify #{self.class} in assignment"
      end

      def local_slot(_env)
        raise PerlError, "Can't localize #{self.class}"
      end

      def argument_cells(env)
        run(env, :list)
      end

      def to_callable
        ->(env, context) { run(env, context) }
      end

      def run_subroutine(env, context)
        catch(:peruby_return) { run(env, context) }
      end

      def warning_directive? = false
    end

    # Lambda-composed executable with the original tree retained for fallback.
    class Compiled < Base
      def initialize(callable, subroutine = nil)
        super()
        @callable = callable
        @subroutine = subroutine || ->(env, context) { catch(:peruby_return) { @callable.call(env, context) } }
      end

      def run(env, context) = @callable.call(env, context)
      def run_subroutine(env, context) = @subroutine.call(env, context)
    end
  end
end
