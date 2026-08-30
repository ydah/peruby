# frozen_string_literal: true

module Peruby
  class Lexer
    # One lexical token and its source location.
    Token = Data.define(:type, :value, :file, :line, :column) do
      def to_a
        [type, value]
      end

      def to_s
        "#{file}:#{line}:#{column} #{type} #{value.inspect}"
      end
    end
  end
end
