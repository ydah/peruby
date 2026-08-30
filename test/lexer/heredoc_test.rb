# frozen_string_literal: true

require_relative 'lexer_test_helper'

class HeredocTest < Minitest::Test
  include LexerTestHelper

  def heredocs(source)
    lex(source).select { |token| token.type == :HEREDOC }.map(&:value)
  end

  def test_plain_quoted_and_indented_forms
    plain = heredocs("<<EOT\nhello\nEOT\n").first
    single = heredocs("<<'EOT'\n$x\nEOT\n").first
    indented = heredocs("<<~EOT\n  one\n  two\n  EOT\n").first

    assert_equal "hello\n", plain.body
    assert plain.interpolate
    refute single.interpolate
    assert_equal "$x\n", single.body
    assert_equal "one\ntwo\n", indented.body
  end

  def test_multiple_heredocs_on_one_line
    values = heredocs("print <<A, <<B;\none\nA\ntwo\nB\n")

    assert_equal %W[one\n two\n], values.map(&:body)
  end

  def test_missing_terminator_reports_file_and_line
    error = assert_raises(Peruby::CompileError) { lex("<<EOT\nmissing\n") }

    assert_match(/Can't find string terminator "EOT"/, error.message)
  end
end
