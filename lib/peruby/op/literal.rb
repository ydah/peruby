# frozen_string_literal: true

module Peruby
  module Op
    # Constant scalar or quote-like value.
    class Literal < Base
      def initialize(value)
        @value = value
      end

      def run(env, context)
        value = if @value.is_a?(Lexer::Heredoc)
                  quote = Lexer::Quote.new(operator: :heredoc, parts: [@value.body], modifiers: '',
                                           interpolate: @value.interpolate)
                  Interpolation.expand(quote, env)
                elsif @value.is_a?(Lexer::Quote)
                  Interpolation.expand(@value, env)
                else
                  @value
                end
        context == :list ? [Scalar.new(value)] : value
      end
    end
  end
end
