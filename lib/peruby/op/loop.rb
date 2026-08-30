# frozen_string_literal: true

module Peruby
  module Op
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
