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

      def argument_cells(env)
        value = env.fetch(@sigil, @name)
        value.respond_to?(:cells) ? value.cells.dup : [value]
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
        values = @initializer&.run(env, @sigil == :scalar ? :scalar : :list)
        target = env.declare(@sigil, @name)
        assign(target, values) if @initializer
        return Array(target.respond_to?(:cells) ? target.cells : target) if context == :list

        declaration_value(target)
      end

      private

      def assign(target, values)
        return target.set(values) if target.is_a?(Scalar)
        return target.cells.concat(values.map(&:copy)) if target.is_a?(PerlArray)

        values.each_slice(2) { |key, value| target.slot(Conv.to_str(key&.get)).set(value&.get) }
      end

      def declaration_value(target)
        target.is_a?(Scalar) ? target.get : target.cells.size
      end
    end

    # Destructuring lexical declaration.
    class DeclareList < Base
      def initialize(variables, initializer)
        @variables = variables
        @initializer = initializer
      end

      def run(env, context)
        values = @initializer&.run(env, :list) || []
        targets = @variables.map { |sigil, name| env.declare(sigil, name) }
        targets.each_with_index { |target, index| target.set(values[index]&.get) }
        context == :list ? targets : values.size
      end
    end
  end
end
