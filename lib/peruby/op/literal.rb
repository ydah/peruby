# frozen_string_literal: true

module Peruby
  module Op
    # Constant scalar or quote-like value.
    class Literal < Base
      def initialize(value)
        @value = value
      end

      def run(env, context)
        value = if @value.is_a?(Lexer::Quote) && @value.operator == :backtick
                  command = Interpolation.expand(@value, env)
                  output = IO.popen(command, &:read)
                  env.fetch(:scalar, '?').set($?.to_i) # rubocop:disable Style/SpecialGlobalVars
                  output
                elsif @value.is_a?(Lexer::Heredoc)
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

      def to_callable
        return super if @value.is_a?(Lexer::Quote) && @value.operator == :backtick
        return super if @value.is_a?(Lexer::Heredoc)
        return interpolated_callable if @value.is_a?(Lexer::Quote) && simple_interpolation?
        return super if @value.is_a?(Lexer::Quote)

        value = @value
        ->(_env, context) { context == :list ? [Scalar.new(value)] : value }
      end

      def scalar_callable
        return ->(_env) { @value } unless @value.is_a?(Lexer::Quote) || @value.is_a?(Lexer::Heredoc)
        return if @value.is_a?(Lexer::Heredoc) || @value.operator == :backtick
        return unless @value.is_a?(Lexer::Quote) && simple_interpolation?

        callable = interpolated_callable
        ->(env) { callable.call(env, :scalar) }
      end

      private

      def simple_interpolation?
        source = @value.parts.first
        complex = source.include?('$$') || source.include?('$#') || source.match?(/[$@](?:\{|\w+(?:->)?[\[{])/)
        @value.interpolate && !source.include?('\\') && !complex
      end

      def interpolated_callable
        parts = interpolation_parts(@value.parts.first)
        lambda do |env, context|
          value = parts.each_with_object(+'') do |part, output|
            if part.is_a?(String)
              output << part
            else
              sigil, name = part
              output << Interpolation.interpolate(env.fetch(sigil, name), sigil, env)
            end
          end
          context == :list ? [Scalar.new(value)] : value
        end
      end

      def interpolation_parts(source)
        parts = []
        offset = 0
        while (match = Interpolation.variable_pattern.match(source, offset))
          parts << source[offset...match.begin(0)] unless match.begin(0) == offset
          parts << [match[1] == '$' ? :scalar : :array, match[2] || match[3]]
          offset = match.end(0)
        end
        parts << source[offset..] if offset < source.length
        parts
      end
    end
  end
end
