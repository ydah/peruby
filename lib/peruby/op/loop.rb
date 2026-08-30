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
  end
end
