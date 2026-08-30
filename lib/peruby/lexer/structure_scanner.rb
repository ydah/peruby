# frozen_string_literal: true

module Peruby
  class Lexer
    # Scans operators, brackets, and heredoc declarations and bodies.
    module StructureScanner
      private

      def scan_bracket
        character = current
        return open_bracket(character) if '({['.include?(character)
        return close_bracket(character) if ')}]'.include?(character)

        nil
      end

      def open_bracket(character)
        @sort_comparator_pending = false if @sort_comparator_pending && character == '{'
        kind, type = bracket_kind(character)
        advance(character)
        @state.push(character, kind, @line)
        kind == :block ? @state.statement! : @state.operator!
        [type, character]
      end

      def bracket_kind(character)
        return anonymous_sub_block if @sub_name_pending && character == '{'

        return arrow_bracket(character) if @after_arrow

        return [@state.expect == :operator ? :subscript : :anon_array, :'['] if character == '['

        if character == '('
          kind = @condition_pending ? :condition : :paren
          @condition_pending = false
          return [kind, :'(']
        end
        return %i[deref_block {] if @indirect_print
        return %i[subscript SUBSCRIPT_LBRACE] if @state.expect == :operator
        return %i[block {] if @state.expect == :block

        hash = intuit_hash?
        [hash ? :anon_hash : :block, hash ? :HASHREF_LBRACE : :'{']
      end

      def anonymous_sub_block
        @sub_name_pending = false
        %i[anon_sub {]
      end

      def arrow_bracket(character)
        @after_arrow = false
        return [:subscript, :'['] if character == '['
        return %i[subscript SUBSCRIPT_LBRACE] if character == '{'

        [:paren, :'(']
      end

      def close_bracket(character)
        frame = @state.pop(character)
        advance(character)
        if frame.kind == :block
          @state.statement!
        elsif frame.kind == :condition
          @state.block!
        else
          @state.term!
        end
        [character.to_sym, character]
      end

      def intuit_hash?
        body = remaining[1..]
        body.match?(/\A\s*}/) || body.match?(/\A\s*(?:[\w$]+|'[^']*'|"[^"]*"|\d+)\s*(?:=>|,|})/)
      end

      def scan_operator
        operator = SORTED_OPERATORS.find { |candidate| remaining.start_with?(candidate) }
        return unless operator
        return if operator == '/' && @state.expect != :operator

        advance(operator)
        type = OPERATORS.fetch(operator)
        @after_arrow = true if type == :ARROW
        @indirect_print = false if type == :';'
        type == :';' ? @state.statement! : operator_term_transition(type)
        [type, operator]
      end

      def operator_term_transition(type)
        %i[INC DEC].include?(type) ? @state.term! : @state.operator!
      end

      def operator_type?(type)
        %i[REPEAT SLT SGT SLE SGE SEQ SNE SCMP AND OR XOR].include?(type)
      end

      def scan_heredoc
        return unless @state.expect != :operator && remaining.start_with?('<<')

        match = remaining.match(/\A<<(~?)(?:(["'])([^"']+)\2|\\?([A-Za-z_]\w*))/)
        return unless match

        advance(match[0])
        heredoc = Heredoc.new(terminator: match[3] || match[4], interpolate: heredoc_interpolates?(match),
                              indent: !match[1].empty?)
        @pending_heredocs << heredoc
        @state.term!
        [:HEREDOC, heredoc]
      end

      def heredoc_interpolates?(match)
        match[2] != "'" && !match[0].start_with?('<<\\')
      end

      def consume_heredocs
        @pending_heredocs.each { |heredoc| consume_heredoc(heredoc) }
        @pending_heredocs.clear
      end

      def consume_heredoc(heredoc)
        lines = []
        loop do
          missing_heredoc!(heredoc) if end?
          line = remaining.match(/\A.*(?:\n|\z)/)[0]
          advance(line)
          break if heredoc_end?(line.chomp, heredoc)

          lines << line
        end
        heredoc.body = heredoc.indent ? dedent(lines) : lines.join
      end

      def missing_heredoc!(heredoc)
        message = "Can't find string terminator #{heredoc.terminator.inspect} anywhere before EOF"
        raise CompileError, location_message(message)
      end

      def heredoc_end?(line, heredoc)
        heredoc.indent ? line.lstrip == heredoc.terminator : line == heredoc.terminator
      end

      def dedent(lines)
        width = lines.reject { |line| line.strip.empty? }.map { |line| line[/\A\s*/].length }.min || 0
        lines.map { |line| line.sub(/\A[ \t]{0,#{width}}/, '') }.join
      end
    end
  end
end
