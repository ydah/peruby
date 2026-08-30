# frozen_string_literal: true

module Peruby
  class Lexer
    # Maintains source position and skips comments, POD, and whitespace.
    module SourceScanner
      private

      def scan_end_marker
        return unless @column == 1 && remaining.match?(/\A__(?:END|DATA)__\s*(?:\n|\z)/)

        marker = remaining.match(/\A__(?:END|DATA)__[^\n]*(?:\n|\z)/)[0]
        advance(marker)
        @data = remaining
        advance(remaining)
        [:DATA, @data]
      end

      def skip_ignored
        loop do
          skipped = skip_horizontal || skip_comment || skip_pod || skip_newline
          break unless skipped
        end
      end

      def skip_horizontal
        text = remaining.match(/\A[^\S\n]+/)&.[](0)
        advance(text) if text
      end

      def skip_comment
        return unless current == '#'

        advance(remaining.match(/\A[^\n]*/)[0])
      end

      def skip_pod
        return unless @column == 1 && @state.expect == :state && remaining.match?(/\A=\w/)

        finish = remaining.match(/^=cut\s*$\n?/)&.end(0)
        raise CompileError, location_message('POD document has no =cut') unless finish

        advance(remaining[0...finish])
      end

      def skip_newline
        return unless current == "\n"

        advance("\n")
        consume_heredocs unless @pending_heredocs.empty?
        true
      end

      def take_match(pattern)
        match = pattern.match(remaining)&.[](0)
        advance(match) if match
      end

      def rewind(index, column)
        @index = index
        @column = column
        nil
      end

      def term_starts?(character)
        character&.match?(/["'$@%*(&\d]/)
      end

      def delimiter?(character)
        character && !character.match?(/[A-Za-z0-9_]/)
      end

      def illegal_character
        raise CompileError, location_message("Unrecognized character #{current.inspect}")
      end

      def location_message(message)
        "#{message} at #{@file} line #{@line}."
      end

      def advance(text)
        return unless text

        @index += text.length
        lines = text.count("\n")
        @line += lines
        @column = lines.zero? ? @column + text.length : text.length - text.rindex("\n")
        text
      end

      def remaining
        @source[@index..]
      end

      def current
        @source[@index]
      end

      def end?
        @index >= @source.length
      end
    end
  end
end
