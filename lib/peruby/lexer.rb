# frozen_string_literal: true

require_relative 'lexer/token'
require_relative 'lexer/state'
require_relative 'lexer/keywords'
require_relative 'lexer/number'
require_relative 'lexer/quote_like'
require_relative 'lexer/heredoc'
require_relative 'lexer/term_scanner'
require_relative 'lexer/structure_scanner'
require_relative 'lexer/source_scanner'

module Peruby
  # Stateful Perl lexer. It resolves term/operator ambiguities without parser feedback.
  class Lexer
    OPERATORS = {
      '**=' => :ASSIGNOP, '//=' => :ASSIGNOP, '&&=' => :ASSIGNOP, '||=' => :ASSIGNOP,
      '<<=' => :ASSIGNOP, '>>=' => :ASSIGNOP, '...' => :DOTDOTDOT, '**' => :POW,
      '//' => :DORDOR, '&&' => :ANDAND, '||' => :OROR, '=~' => :MATCHOP,
      '!~' => :NOTMATCHOP, '==' => :EQ, '!=' => :NE, '<=' => :LE, '>=' => :GE,
      '<=>' => :CMP, '->' => :ARROW, '=>' => :FATCOMMA, '..' => :DOTDOT,
      '<<' => :LSHIFT, '>>' => :RSHIFT, '++' => :INC, '--' => :DEC,
      '+=' => :ASSIGNOP, '-=' => :ASSIGNOP, '*=' => :ASSIGNOP, '/=' => :ASSIGNOP,
      '%=' => :ASSIGNOP, '.=' => :ASSIGNOP, 'x=' => :ASSIGNOP,
      '=' => :'=', '+' => :+, '-' => :-, '*' => :*, '/' => :/, '%' => :%, '.' => :'.',
      '<' => :<, '>' => :>, '!' => :!, '~' => :~, '&' => :&, '|' => :|, '^' => :^,
      '?' => :'?', ':' => :':', ',' => :',', ';' => :';', '\\' => :REFGEN
    }.freeze
    SORTED_OPERATORS = OPERATORS.keys.sort_by(&:length).reverse.freeze
    SIGILS = { '$' => :SCALAR_VAR, '@' => :ARRAY_VAR, '%' => :HASH_VAR,
               '&' => :CODE_VAR, '*' => :GLOB_VAR }.freeze
    QUOTE_OPERATORS = %w[q qq qw qr m s tr y].freeze
    FILETEST = /\A-[erwxofdszlpSbcugktTBAMC](?!\w)/

    include TermScanner
    include StructureScanner
    include SourceScanner

    attr_reader :state, :data

    def initialize(source, file: '-e', known_subs: {})
      @source = source
      @file = file
      @known_subs = known_subs
      @index = 0
      @line = 1
      @column = 1
      @state = State.new
      @pending_heredocs = []
      @indirect_print = false
      @data = nil
    end

    def tokens
      each.to_a
    end

    def each
      return enum_for(__method__) unless block_given?

      while (token = next_token)
        yield token
      end
    end

    def next_token
      skip_ignored
      return eof if end?

      line = @line
      column = @column
      type, value = scan_token
      Token.new(type, value, @file, line, column)
    end

    private

    def scan_token
      scanners.each do |scanner|
        token = send(scanner)
        return token if token
      end
      illegal_character
    end

    def scanners
      %i[scan_end_marker scan_prototype scan_heredoc scan_readline scan_quote scan_number scan_variable scan_filetest
         scan_operator scan_word scan_bracket]
    end

    def eof
      return nil if @state.brackets.empty?

      frame = @state.brackets.last
      raise CompileError, "Unmatched #{frame.open} at #{@file} line #{frame.line}."
    end
  end
end
