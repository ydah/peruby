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

        return logical_assignment(target, env, context) if logical_assignment?

        value = @operator == :'=' ? @right.run(env, :scalar) : assigned_value(target.get, @right.run(env, :scalar))
        target.set(value)
        context == :list ? [target] : value
      end

      def to_callable
        return super if logical_assignment?

        right = @right.to_callable
        scalar_right = @right.scalar_callable if @right.respond_to?(:scalar_callable)
        left = @left.respond_to?(:lvalue_callable) ? @left.lvalue_callable : ->(env) { @left.lvalue(env, :list) }
        lambda do |env, context|
          if @operator == :'=' && @left.respond_to?(:aggregate_assignment?) && @left.aggregate_assignment?
            next assign_aggregate(env, context, right.call(env, :list))
          end

          target = left.call(env)
          next assign_list(target, env, context) if target.is_a?(Array)

          value = if @operator == :'='
                    scalar_right ? scalar_right.call(env) : right.call(env, :scalar)
                  else
                    compiled_value(target.value, scalar_right ? scalar_right.call(env) : right.call(env, :scalar))
                  end
          target.set(value)
          context == :list ? [target] : value
        end
      end

      def to_void_callable
        return ->(env) { run(env, :void) } if logical_assignment?

        right = @right.to_callable
        scalar_right = @right.scalar_callable if @right.respond_to?(:scalar_callable)
        left = @left.respond_to?(:lvalue_callable) ? @left.lvalue_callable : ->(env) { @left.lvalue(env, :list) }
        lambda do |env|
          if @operator == :'=' && @left.respond_to?(:aggregate_assignment?) && @left.aggregate_assignment?
            next assign_aggregate(env, :void, right.call(env, :list))
          end

          target = left.call(env)
          next assign_list(target, env, :void) if target.is_a?(Array)

          right_value = scalar_right ? scalar_right.call(env) : right.call(env, :scalar)
          value = @operator == :'=' ? right_value : compiled_value(target.value, right_value)
          target.set(value)
          value
        end
      end

      private

      def compiled_value(left, right)
        if left.is_a?(Numeric) && right.is_a?(Numeric)
          return Conv.norm_int(left + right) if @operator == :'+='
          return Conv.norm_int(left - right) if @operator == :'-='
          return Conv.norm_int(left * right) if @operator == :'*='
          return left.fdiv(right) if @operator == :'/='
          return left % right if @operator == :'%='
        end
        assigned_value(left, right)
      end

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

      def assigned_value(left, right) # rubocop:disable Metrics/AbcSize
        case @operator.to_s
        when '+=' then Conv.norm_int(Conv.to_num(left) + Conv.to_num(right))
        when '-=' then Conv.norm_int(Conv.to_num(left) - Conv.to_num(right))
        when '*=' then Conv.norm_int(Conv.to_num(left) * Conv.to_num(right))
        when '/=' then Conv.to_num(left).fdiv(Conv.to_num(right))
        when '%=' then Conv.to_num(left) % Conv.to_num(right)
        when '.=' then Conv.to_str(left) + Conv.to_str(right)
        when 'x=' then Conv.to_str(left) * Conv.to_num(right).to_i
        when '**=' then Conv.norm_int(Conv.to_num(left)**Conv.to_num(right))
        when '<<=' then Conv.to_num(left).to_i << Conv.to_num(right).to_i
        when '>>=' then Conv.to_num(left).to_i >> Conv.to_num(right).to_i
        when '&=' then Conv.to_num(left).to_i & Conv.to_num(right).to_i
        when '|=' then Conv.to_num(left).to_i | Conv.to_num(right).to_i
        when '^=' then Conv.to_num(left).to_i ^ Conv.to_num(right).to_i
        end
      end

      def logical_assignment?(operator = @operator) = %i[&&= ||= //=].include?(operator)

      def logical_assignment(target, env, context)
        current = target.get
        assign = (@operator == :'&&=' && Conv.truthy?(current)) || (@operator == :'||=' && !Conv.truthy?(current)) ||
                 (@operator == :'//=' && current.nil?)
        target.set(@right.run(env, :scalar)) if assign
        context == :list ? [target] : target.get
      end
    end
  end
end
