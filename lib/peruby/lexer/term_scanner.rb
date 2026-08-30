# frozen_string_literal: true

module Peruby
  class Lexer
    # Scans literals, variables, words, and quote-like terms.
    module TermScanner # rubocop:disable Metrics/ModuleLength
      private

      def scan_number
        scanned = Number.scan(remaining)
        return unless scanned

        literal, value = scanned
        advance(literal)
        @module_name_pending = false
        @state.term!
        [literal.start_with?('v') ? :VERSION : :NUMBER, value]
      end

      # rubocop:disable-next Metrics/AbcSize
      def scan_variable
        sigil = current
        return unless SIGILS.key?(sigil)
        return if @state.expect == :operator && sigil != '$'

        start = @index
        column = @column
        advance(sigil)
        return scan_braced_dereference(sigil, start) if braced_dereference?
        return scan_braced_variable(sigil, start) if current == '{'
        return finish_variable(sigil, start, advance('$') && '$') if sigil == '$' && current == '$' &&
                                                                     !@source[@index + 1].to_s.match?(/[\w$]/)

        advance('$') while current == '$'
        advance('#') if sigil == '$' && current == '#'
        name = scan_variable_name
        return rewind(start, column) unless name

        finish_variable(sigil, start, name)
      end

      def finish_variable(sigil, start, name)
        @after_arrow = false
        @state.term!
        type = variable_type(sigil, @source[start...@index])
        type = :FILEHANDLE if @indirect_print && term_starts?(remaining.lstrip[0])
        @indirect_print = false
        [type, name]
      end

      def scan_braced_variable(sigil, start)
        advance('{')
        name = take_match(/\A(?:\^[A-Z_]+|[A-Za-z_]\w*(?:::\w+)*)/)
        raise CompileError, location_message('Bad name after sigil') unless name && current == '}'

        advance('}')
        @state.term!
        [variable_type(sigil, @source[start...@index]), name]
      end

      def scan_braced_dereference(sigil, _start)
        advance('{')
        @state.push('{', :subscript, @line)
        @state.operator!
        [{ '$' => :SCALAR_DEREF_OPEN, '@' => :ARRAY_DEREF_OPEN,
           '%' => :HASH_DEREF_OPEN, '&' => :CODE_DEREF_OPEN }.fetch(sigil), sigil]
      end

      def braced_dereference?
        return false unless current == '{'

        next_character = @source[(@index + 1)..].lstrip[0]
        SIGILS.key?(@source[@index + 1]) || (next_character && '{[('.include?(next_character))
      end

      def scan_variable_name
        take_match(/\A(?:\^[A-Z_]+|\d+|[A-Za-z_]\w*(?:::\w+)*|[^\w\s])/)
      end

      def variable_type(sigil, literal)
        return :ARRAY_LAST if literal.start_with?('$#')
        return :SPECIAL_VAR if literal == '$$' || literal.match?(%r{\A\$[\d_@!/\\,";.?|^`'&+-]})
        return :SCALAR_DEREF if literal.start_with?('$$')
        return dereference_type(sigil) if literal[1] == '$'

        SIGILS.fetch(sigil)
      end

      def dereference_type(sigil)
        { '$' => :SCALAR_DEREF, '@' => :ARRAY_DEREF, '%' => :HASH_DEREF, '&' => :CODE_DEREF }.fetch(sigil)
      end

      def scan_word # rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
        word = remaining.match(/\A[A-Za-z_]\w*(?:::\w+)*(?:::)?/)&.[](0)
        return unless word
        return scan_quote_operator(word) if quote_operator?(word) && !@sub_name_pending && !@after_arrow

        advance(word)
        sub_name = @sub_name_pending
        package_name = @package_name_pending
        type = if package_name
                 @package_name_pending = false
                 :PACKAGE_NAME
               elsif @module_name_pending && word != 'constant'
                 @module_name_pending = false
                 :PACKAGE_NAME
               else
                 @module_name_pending = false if word == 'constant'
                 sub_name ? :SUB_NAME : word_type(word)
               end
        @module_name_pending = true if %i[USE NO].include?(type)
        @package_name_pending = true if type == :PACKAGE
        expression = scan_map_expression(type)
        return expression if expression

        @sub_name_pending = false
        @prototype_pending = sub_name && remaining.lstrip.start_with?('(')
        if @sort_comparator_pending
          type = :SORT_SUB if type == :FUNC
          @sort_comparator_pending = false
        end
        @after_arrow = false
        transition_word(type)
        @state.block! if package_name && remaining.lstrip.start_with?('{')
        [type, word]
      end

      def scan_map_expression(type)
        return unless %i[MAP GREP].include?(type) && !remaining.lstrip.start_with?('{')

        comma = top_level_comma(remaining)
        return unless comma

        source = remaining[0...comma].strip
        advance(remaining[0..comma])
        @indirect_print = false
        @state.operator!
        [type == :MAP ? :MAP_EXPR : :GREP_EXPR, source]
      end

      def top_level_comma(source)
        brackets = []
        quote = nil
        escaped = false
        source.each_char.with_index do |character, index|
          if escaped
            escaped = false
          elsif character == '\\'
            escaped = true
          elsif quote
            quote = nil if character == quote
          elsif %w[' "].include?(character)
            quote = character
          elsif '([{'.include?(character)
            brackets << character
          elsif ')]}'.include?(character)
            brackets.pop
          elsif character == ',' && brackets.empty?
            return index
          end
        end
        nil
      end

      def scan_prototype
        anonymous = @sub_name_pending && current == '('
        return unless @prototype_pending || anonymous

        prototype = remaining.match(/\A\(([^)]*)\)/)
        raise CompileError, location_message('Malformed prototype') unless prototype

        value = prototype[1].gsub(/\s+/, '')
        raise CompileError, location_message('Illegal character in prototype') unless value.match?(/\A[$@%&*+_;\\]*\z/)

        advance(prototype[0])
        @prototype_pending = false
        @sub_name_pending = false if anonymous
        @state.block!
        [:PROTOTYPE, value]
      end

      # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
      def word_type(word)
        return word.upcase.to_sym if %w[print printf say].include?(word)
        return :BAREWORD if @after_arrow

        callable = Keywords::NAMED_UNARY.include?(word) || Keywords::LISTOP.include?(word)
        return :FUNC if callable && remaining.lstrip.start_with?('(')

        keyword = Keywords.type(word, @state.expect)
        return keyword if keyword

        if @known_subs.key?(word)
          return :LISTOP if @known_subs[word] == :listop && !remaining.lstrip.start_with?('(')

          return :FUNC
        end
        return :PACKAGE_NAME if remaining.lstrip.start_with?('->')
        return :FILEHANDLE if @indirect_print && word.match?(/\A[A-Z][A-Z0-9_]*\z/)
        return :STRING if remaining.lstrip.start_with?('=>')
        return :FUNC if word.include?('::') && remaining.lstrip.start_with?('(')
        return :PACKAGE_NAME if word.include?('::')
        return :FUNC if remaining.lstrip.start_with?('(')

        :BAREWORD
      end

      # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
      def transition_word(type)
        @indirect_print = false if type == :FILEHANDLE
        @indirect_print = false if type == :FUNC
        @indirect_print = false if type == :LISTOP
        if type == :SUB
          @sub_name_pending = true
          return @state.block!
        end
        return @state.block! if %i[SUB_NAME ELSE DO BEGIN CHECK INIT END CONTINUE].include?(type)
        return remaining.lstrip.start_with?('{') ? @state.block! : @state.operator! if type == :EVAL

        if %i[MAP GREP SORT].include?(type)
          @indirect_print = false
          block = remaining.lstrip.start_with?('{')
          @sort_comparator_pending = true if type == :SORT && !block
          return block ? @state.block! : @state.operator!
        end

        @condition_pending = true if %i[IF ELSIF UNLESS WHILE UNTIL FOR FOREACH].include?(type)
        operators = %i[IF UNLESS WHILE UNTIL FOR FOREACH RETURN MY OUR LOCAL STATE PRINT PRINTF SAY LISTOP
                       SORT_SUB NAMED_UNARY NOT GOTO]
        if operators.include?(type) || operator_type?(type)
          @indirect_print = true if %i[PRINT PRINTF SAY].include?(type)
          @state.operator!
        else
          @state.term!
        end
      end

      def scan_quote
        return scan_simple_quote if %w[' " `].include?(current)
        return scan_regex if current == '/' && @state.expect != :operator

        nil
      end

      def scan_simple_quote
        delimiter = current
        quote, finish = QuoteLike.new(@source, @index).scan(delimiter == '`' ? :backtick : :q)
        advance(@source[@index...finish])
        quote.interpolate = delimiter != "'"
        @state.term!
        [simple_quote_type(delimiter, quote), quote]
      end

      def simple_quote_type(delimiter, quote)
        return :BACKTICK if delimiter == '`'

        quote.interpolate ? :ISTRING : :STRING
      end

      def scan_regex
        quote, finish = QuoteLike.new(@source, @index).scan(:m)
        advance(@source[@index...finish])
        @state.term!
        [:MATCH, quote]
      end

      def quote_operator?(word)
        QUOTE_OPERATORS.include?(word) && delimiter?(@source[@index + word.length])
      end

      def scan_quote_operator(word)
        advance(word)
        operator = word.to_sym
        quote, finish = QuoteLike.new(@source, @index).scan(operator)
        advance(@source[@index...finish])
        @state.term!
        types = { q: :STRING, qq: :ISTRING, qw: :QW, qr: :QR, m: :MATCH, s: :SUBST, tr: :TRANS, y: :TRANS }
        [types.fetch(operator), quote]
      end

      def scan_filetest
        return unless @state.expect != :operator && (literal = FILETEST.match(remaining)&.[](0))

        advance(literal)
        @state.operator!
        [:FILETEST, literal]
      end

      def scan_readline
        return if @state.expect == :operator

        literal = remaining.match(/\A<(?:\$?[A-Za-z_]\w*(?:::\w+)*)?>/)&.[](0)
        return unless literal

        advance(literal)
        @state.term!
        [:READLINE, literal[1...-1]]
      end
    end
  end
end
