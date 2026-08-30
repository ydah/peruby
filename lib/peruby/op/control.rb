# frozen_string_literal: true

module Peruby
  module Op
    # Ordered statement execution, optionally in a lexical scope.
    class Sequence < Base
      def initialize(operations, scoped: false)
        @operations = operations
        @scoped = scoped
      end

      def run(env, context)
        execute = -> { execute_operations(env, context) }
        @scoped ? env.with_scope(&execute) : execute.call
      end

      private

      def execute_operations(env, context)
        return nil if @operations.empty?

        @operations[0...-1].each { |operation| operation.run(env, :void) }
        @operations.last.run(env, context)
      end
    end

    # Conditional branch operation.
    class Conditional < Base
      def initialize(condition, then_branch, else_branch)
        @condition = condition
        @then_branch = then_branch
        @else_branch = else_branch
      end

      def run(env, context)
        branch = Conv.truthy?(@condition.run(env, :scalar)) ? @then_branch : @else_branch
        branch&.run(env, context)
      end
    end

    # While or until loop operation.
    class While < Base
      def initialize(condition, body, until_loop)
        @condition = condition
        @body = body
        @until_loop = until_loop
      end

      def run(env, _context)
        loop do
          truth = Conv.truthy?(@condition.run(env, :scalar))
          break if @until_loop ? truth : !truth

          @body.run(env, :void)
        end
        nil
      end
    end
  end
end
