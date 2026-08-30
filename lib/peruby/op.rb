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
    end
  end
end
