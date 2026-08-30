# frozen_string_literal: true

require 'test_helper'

module LexerTestHelper
  def lex(source, file: 'test.pl')
    Peruby::Lexer.new(source, file:).tokens
  end

  def types(source)
    lex(source).map(&:type)
  end

  def values(source)
    lex(source).map(&:value)
  end
end
