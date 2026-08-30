# frozen_string_literal: true

module Peruby
  module Op
    # Scalar plain or compound assignment.
    class Assign < Base
      def initialize(operator, left, right)
        @operator = operator
        @left = left
        @right = right
      end

      def run(env, context)
        target = @left.lvalue(env, :scalar)
        value = @operator == :'=' ? @right.run(env, :scalar) : assigned_value(target.get, @right.run(env, :scalar))
        target.set(value)
        context == :list ? [target] : value
      end

      private

      def assigned_value(left, right)
        operator = { '+=' => :+, '-=' => :-, '*=' => :*, '/=' => :divide, '%=' => :modulo,
                     '.=' => :concat, 'x=' => :repeat }.fetch(@operator.to_s)
        Binary.new(operator, Literal.new(left), Literal.new(right)).run(nil, :scalar)
      end
    end
  end
end
