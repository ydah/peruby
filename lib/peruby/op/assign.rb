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
        return assign_aggregate(env, context) if @operator == :'=' && @left.respond_to?(:aggregate_assignment?) &&
                                                 @left.aggregate_assignment?

        target = @left.lvalue(env, :list)
        return assign_list(target, env, context) if target.is_a?(Array)

        value = @operator == :'=' ? @right.run(env, :scalar) : assigned_value(target.get, @right.run(env, :scalar))
        target.set(value)
        context == :list ? [target] : value
      end

      def to_callable
        right = @right.to_callable
        lambda do |env, context|
          if @operator == :'=' && @left.respond_to?(:aggregate_assignment?) && @left.aggregate_assignment?
            next assign_aggregate(env, context, right.call(env, :list))
          end

          target = @left.lvalue(env, :list)
          next assign_list(target, env, context) if target.is_a?(Array)

          value = if @operator == :'='
                    right.call(env, :scalar)
                  else
                    assigned_value(target.get, right.call(env, :scalar))
                  end
          target.set(value)
          context == :list ? [target] : value
        end
      end

      private

      def assign_aggregate(env, context, cells = @right.run(env, :list))
        values = cells.map(&:get)
        @left.assign_values(env, values)
        context == :list ? values.map { |value| Scalar.new(value) } : values.length
      end

      def assign_list(targets, env, context)
        raise PerlError, 'Modification of a read-only value attempted' unless @operator == :'='

        values = @right.run(env, :list).map(&:get)
        targets.each_with_index { |target, index| target.set(values[index]) }
        context == :list ? targets : values.length
      end

      def assigned_value(left, right)
        case @operator.to_s
        when '+=' then Conv.norm_int(Conv.to_num(left) + Conv.to_num(right))
        when '-=' then Conv.norm_int(Conv.to_num(left) - Conv.to_num(right))
        when '*=' then Conv.norm_int(Conv.to_num(left) * Conv.to_num(right))
        when '/=' then Conv.to_num(left).fdiv(Conv.to_num(right))
        when '%=' then Conv.to_num(left) % Conv.to_num(right)
        when '.=' then Conv.to_str(left) + Conv.to_str(right)
        when 'x=' then Conv.to_str(left) * Conv.to_num(right).to_i
        end
      end
    end
  end
end
