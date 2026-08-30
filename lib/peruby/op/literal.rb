# frozen_string_literal: true

module Peruby
  module Op
    # Constant scalar or quote-like value.
    class Literal < Base
      def initialize(value)
        @value = value
      end

      def run(env, context)
        value = @value.is_a?(Lexer::Quote) ? Interpolation.expand(@value, env) : @value
        context == :list ? [Scalar.new(value)] : value
      end
    end
  end
end
