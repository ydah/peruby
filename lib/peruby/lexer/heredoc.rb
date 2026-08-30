# frozen_string_literal: true

module Peruby
  class Lexer
    # Mutable payload filled when the lexer reaches the line after a heredoc declaration.
    Heredoc = Struct.new(:terminator, :body, :interpolate, :indent, keyword_init: true)
  end
end
