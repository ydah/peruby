# frozen_string_literal: true

module Peruby
  module Op
    # Stable Perl sort with optional block or named comparator.
    class Sort < Base
      def initialize(comparator, list, package)
        @comparator = comparator
        @list = list
        @package = package
      end

      def run(env, context)
        values = @list.run(env, :list)
        sorted = values.each_with_index.sort do |(left, left_index), (right, right_index)|
          comparison = compare(left, right, env)
          comparison.zero? ? left_index <=> right_index : comparison
        end.map(&:first)
        context == :list ? sorted : nil
      end

      private

      # rubocop:disable-next Metrics/AbcSize
      def compare(left, right, env)
        return Conv.to_str(left.get) <=> Conv.to_str(right.get) unless @comparator

        a = env.runtime.stash.glob("#{@package}::a").scalar
        b = env.runtime.stash.glob("#{@package}::b").scalar
        previous = [a.get, b.get]
        a.set(left.get)
        b.set(right.get)
        result = if @comparator.is_a?(String)
                   code = env.runtime.stash.glob(@comparator).code
                   raise PerlError, "Undefined sort subroutine #{@comparator}" unless code

                   env.runtime.call(code, [], :scalar)
                 else
                   @comparator.run(env, :scalar)
                 end
        Conv.to_num(result).to_i
      ensure
        a&.set(previous&.first)
        b&.set(previous&.last)
      end
    end

    # Foreach loop with a fresh aliased lexical scalar each iteration.
    class ForEach < Base
      def initialize(sigil, name, list, body)
        @sigil = sigil
        @name = name
        @list = list
        @body = body
      end

      def run(env, _context)
        @list.run(env, :list).each do |cell|
          env.with_scope do
            env.bind(@sigil, @name, cell)
            @body.run(env, :void)
          end
        end
        nil
      end
    end

    # Statement modifier: EXPR for LIST, with $_ aliased to each source cell.
    class ModifierFor < Base
      def initialize(expression, list)
        @expression = expression
        @list = list
      end

      def run(env, _context)
        @list.run(env, :list).each do |cell|
          env.with_scope do
            env.bind(:scalar, '_', cell)
            @expression.run(env, :void)
          end
        end
        nil
      end
    end

    # map/grep block with $_ aliasing.
    class Map < Base
      def initialize(body, list, grep)
        @body = body
        @list = list
        @grep = grep
      end

      def run(env, context)
        values = @list.run(env, :list).flat_map do |cell|
          result = env.with_scope do
            env.bind(:scalar, '_', cell)
            @body.run(env, @grep ? :scalar : :list)
          end
          if @grep
            Conv.truthy?(result) ? [cell] : []
          else
            Array(result)
          end
        end
        context == :list ? values : values.length
      end
    end
  end
end
