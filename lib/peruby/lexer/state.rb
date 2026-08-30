# frozen_string_literal: true

module Peruby
  class Lexer
    # Tracks whether the lexer expects a term, operator, statement, block, or reference.
    class State
      STATES = %i[state term operator block ref].freeze
      Frame = Data.define(:open, :kind, :line)

      attr_reader :brackets
      attr_accessor :expect

      def initialize
        @expect = :state
        @brackets = []
      end

      def push(open, kind, line)
        @brackets << Frame.new(open, kind, line)
      end

      def pop(close)
        frame = @brackets.pop
        raise CompileError, "Unmatched #{close}" unless frame

        frame
      end

      def term!
        @expect = :operator
      end

      def operator!
        @expect = :term
      end

      def statement!
        @expect = :state
      end

      def block!
        @expect = :block
      end
    end
  end
end
