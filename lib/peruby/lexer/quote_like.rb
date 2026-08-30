# frozen_string_literal: true

module Peruby
  class Lexer
    # Raw quote-like payload. Interpolation is compiled in P7.
    Quote = Struct.new(:operator, :parts, :modifiers, :interpolate, keyword_init: true)

    # Scans q/qq/qw/qr/m/s/tr/y delimiters without interpreting their contents.
    class QuoteLike
      PAIRS = { '(' => ')', '[' => ']', '{' => '}', '<' => '>' }.freeze
      TWO_PART = %i[s tr y].freeze

      def initialize(source, index)
        @source = source
        @index = index
      end

      def scan(operator)
        skip_space if TWO_PART.include?(operator) && paired_delimiter?
        open = take
        raise CompileError, "Missing delimiter for #{operator}" unless open

        parts = [scan_part(open)]
        parts << scan_second(open) if TWO_PART.include?(operator)
        modifiers = take_while(/[a-z]/)
        [Quote.new(operator:, parts:, modifiers:, interpolate: open != "'"), @index]
      end

      private

      def scan_second(first_open)
        skip_space if PAIRS.key?(first_open)
        open = PAIRS.key?(first_open) ? take : first_open
        scan_part(open)
      end

      def scan_part(open)
        close = PAIRS.fetch(open, open)
        depth = 1
        output = +''
        while (character = take)
          return output if character == close && (depth -= 1).zero?

          depth += 1 if character == open && open != close
          output << character
          output << take.to_s if character == '\\'
        end
        raise CompileError, "Can't find string terminator #{close.inspect} anywhere before EOF"
      end

      def paired_delimiter?
        PAIRS.key?(@source[@index])
      end

      def skip_space
        @index += 1 while @source[@index]&.match?(/\s/)
      end

      def take
        character = @source[@index]
        @index += 1 if character
        character
      end

      def take_while(pattern)
        start = @index
        @index += 1 while @source[@index]&.match?(pattern)
        @source[start...@index]
      end
    end
  end
end
