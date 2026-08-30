# frozen_string_literal: true

module Peruby
  # Compiled Perl subroutine and its captured lexical environment.
  Code = Data.define(:name, :body, :environment, :package, :prototype)
  GotoRequest = Data.define(:code)

  # Adapter for core-module functions implemented in Ruby.
  class NativeBody
    def initialize(&block)
      @block = block
    end

    def run_subroutine(env, context)
      result = @block.call(env, env.fetch(:array, '_').cells, context)
      return Array(result).map { |value| value.is_a?(Scalar) ? value : Scalar.new(value) } if context == :list

      result.is_a?(Scalar) ? result.get : result
    end
  end
end
