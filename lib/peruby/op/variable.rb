# frozen_string_literal: true

module Peruby
  module Op
    # Variable read and lvalue lookup.
    class Variable < Base
      def initialize(sigil, name)
        @sigil = sigil
        @name = name
      end

      def run(env, context)
        value = env.fetch(@sigil, @name)
        return value.cells.dup if context == :list && value.respond_to?(:cells)
        return [value] if context == :list
        return value.size if @sigil == :array
        return value.cells.size if @sigil == :hash

        value.get
      end

      def lvalue(env, context)
        value = env.fetch(@sigil, @name)
        context == :list && value.respond_to?(:cells) ? value.cells : value
      end
    end

    # Lexical variable declaration.
    class Declare < Base
      def initialize(sigil, name, initializer)
        @sigil = sigil
        @name = name
        @initializer = initializer
      end

      def run(env, context)
        target = env.declare(@sigil, @name)
        value = @initializer&.run(env, :scalar)
        target.set(value) if @initializer && target.is_a?(Scalar)
        context == :list ? [target] : value
      end
    end
  end
end
