# frozen_string_literal: true

module Peruby
  module Op
    # Unary scalar expression.
    class Unary < Base
      def initialize(operator, expression)
        @operator = operator
        @expression = expression
      end

      def run(env, context)
        return reference(env, context) if @operator == :reference

        value = @expression.run(env, :scalar)
        operations = { negate: -> { -Conv.to_num(value) }, positive: -> { Conv.to_num(value) },
                       not: -> { Conv.truthy?(value) ? '' : 1 }, bit_not: -> { ~Conv.to_num(value).to_i } }
        result = operations.fetch(@operator).call
        context == :list ? [Scalar.new(result)] : result
      end

      def reference(env, context)
        return @expression.references(env, context) if @expression.respond_to?(:references)

        target = begin
          @expression.lvalue(env, :scalar)
        rescue PerlError
          Scalar.new(@expression.run(env, :scalar))
        end
        value = Ref.new(target)
        context == :list ? [Scalar.new(value)] : value
      end
    end

    # Parenthesized expression, retained for Perl's \(LIST) reference semantics.
    class Group < Base
      def initialize(expression)
        @expression = expression
      end

      def run(env, context) = @expression.run(env, context)
      def lvalue(env, context) = @expression.lvalue(env, context)
      def argument_cells(env) = @expression.argument_cells(env)
      def aggregate(env, kind) = @expression.aggregate(env, kind)

      def references(env, context)
        values = @expression.argument_cells(env).map { |cell| Scalar.new(Ref.new(cell)) }
        context == :list ? values : values.last&.get
      end
    end

    # Post-increment/decrement preserving the old expression value.
    class Postfix < Base
      def initialize(operator, expression)
        @operator = operator
        @expression = expression
      end

      def run(env, context)
        cell = @expression.lvalue(env, :scalar)
        old = cell.get
        value = @operator == :increment ? Conv.increment(old) : Conv.to_num(old) - 1
        cell.set(value)
        context == :list ? [Scalar.new(old)] : old
      end
    end

    # Arithmetic, comparison, and short-circuit binary expression.
    class Binary < Base
      OPERATIONS = {
        :+ => ->(left, right) { Conv.norm_int(Conv.to_num(left) + Conv.to_num(right)) },
        :- => ->(left, right) { Conv.norm_int(Conv.to_num(left) - Conv.to_num(right)) },
        :* => ->(left, right) { Conv.norm_int(Conv.to_num(left) * Conv.to_num(right)) },
        divide: ->(left, right) { Conv.to_num(left).fdiv(Conv.to_num(right)) },
        modulo: ->(left, right) { Conv.to_num(left) % Conv.to_num(right) },
        pow: ->(left, right) { Conv.norm_int(Conv.to_num(left)**Conv.to_num(right)) },
        concat: ->(left, right) { Conv.to_str(left) + Conv.to_str(right) },
        repeat: ->(left, right) { Conv.to_str(left) * Conv.to_num(right).to_i }
      }.freeze

      def initialize(operator, left, right)
        @operator = operator
        @left = left
        @right = right
      end

      def run(env, context)
        result = if %i[and or defined_or].include?(@operator)
                   short_circuit(env)
                 else
                   calculate(@left.run(env, :scalar), @right.run(env, :scalar), env)
                 end
        context == :list ? Array(result).map { |value| Scalar.new(value) } : result
      end

      def to_callable
        left = @left.to_callable
        right = @right.to_callable
        lambda do |env, context|
          result = if %i[and or defined_or].include?(@operator)
                     compiled_short_circuit(env, left, right)
                   else
                     calculate(left.call(env, :scalar), right.call(env, :scalar), env)
                   end
          context == :list ? Array(result).map { |value| Scalar.new(value) } : result
        end
      end

      private

      def short_circuit(env)
        left = @left.run(env, :scalar)
        return Conv.truthy?(left) ? @right.run(env, :scalar) : left if @operator == :and
        return Conv.truthy?(left) ? left : @right.run(env, :scalar) if @operator == :or

        left.nil? ? @right.run(env, :scalar) : left
      end

      def compiled_short_circuit(env, left_operation, right_operation)
        left = left_operation.call(env, :scalar)
        return Conv.truthy?(left) ? right_operation.call(env, :scalar) : left if @operator == :and
        return Conv.truthy?(left) ? left : right_operation.call(env, :scalar) if @operator == :or

        left.nil? ? right_operation.call(env, :scalar) : left
      end

      def calculate(left, right, env = nil)
        if OPERATIONS.key?(@operator)
          operation = OPERATIONS.fetch(@operator)
          warnable = !left.is_a?(Numeric) || !right.is_a?(Numeric)
          if numeric_operator? && warnable && env&.runtime&.warnings_active?
            return operation.call(env.runtime.number(left), env.runtime.number(right))
          end

          return operation.call(left, right)
        end
        return compare(left, right, env) if @operator.to_s.start_with?('num_', 'str_')
        return range(left, right) if @operator == :range

        raise PerlError, "Unsupported binary operator #{@operator}"
      end

      def compare(left, right, env)
        string = @operator.to_s.start_with?('str_')
        comparison = string ? Conv.to_str(left) <=> Conv.to_str(right) : number(left, env) <=> number(right, env)
        relation = @operator.to_s.delete_prefix('num_').delete_prefix('str_')
        relations = { eq: comparison.zero?, ne: !comparison.zero?, lt: comparison.negative?, gt: comparison.positive?,
                      le: comparison <= 0, ge: comparison >= 0, cmp: comparison }
        perl_boolean(relations.fetch(relation.to_sym))
      end

      def numeric_operator?
        !%i[concat repeat].include?(@operator)
      end

      def number(value, env)
        env&.runtime&.warnings_active? ? env.runtime.number(value) : Conv.to_num(value)
      end

      def perl_boolean(value)
        return 1 if value == true
        return '' if value == false

        value
      end

      def range(left, right)
        (Conv.to_num(left).to_i..Conv.to_num(right).to_i).to_a
      end
    end

    # Lazy conditional expression.
    class Ternary < Base
      def initialize(condition, true_expression, false_expression)
        @condition = condition
        @true_expression = true_expression
        @false_expression = false_expression
      end

      def run(env, context)
        branch = Conv.truthy?(@condition.run(env, :scalar)) ? @true_expression : @false_expression
        branch.run(env, context)
      end

      def to_callable
        condition = @condition.to_callable
        true_expression = @true_expression.to_callable
        false_expression = @false_expression.to_callable
        lambda do |env, context|
          branch = Conv.truthy?(condition.call(env, :scalar)) ? true_expression : false_expression
          branch.call(env, context)
        end
      end
    end
  end
end
