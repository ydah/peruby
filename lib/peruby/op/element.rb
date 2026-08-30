# frozen_string_literal: true

module Peruby
  module Op
    # Array or hash element access with lvalue support.
    class Element < Base
      def initialize(sigil, name, key, kind)
        @sigil = sigil
        @name = name
        @key = key
        @kind = kind
      end

      def run(env, context)
        cell = lvalue(env, :scalar)
        context == :list ? [cell] : cell.get
      end

      def lvalue(env, _context)
        container = env.fetch(container_sigil, @name)
        key = @key.run(env, :scalar)
        @kind == :array ? container.slot(Conv.to_num(key).to_i) : container.slot(Conv.to_str(key))
      end

      private

      def container_sigil
        @kind == :array ? :array : :hash
      end
    end
  end
end
