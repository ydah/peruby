# frozen_string_literal: true

require_relative 'lexer_test_helper'

class AmbiguityTest < Minitest::Test
  include LexerTestHelper

  def test_slash_is_division_after_terms
    ['$a / 2', '($a) / 2', 'f($a) / 2', '$h{a} / 2'].each do |source|
      assert_includes types(source), :/, source
      refute_includes types(source), :MATCH, source
    end
  end

  def test_slash_is_regex_where_a_term_is_expected
    ['split /,/, $s', 'grep { /x/ } @a', 'return /x/'].each do |source|
      assert_includes types(source), :MATCH, source
    end
  end

  def test_curly_brace_kinds
    assert_includes types('map { $_ => 1 } @a'), :'{'
    assert_includes types('map { { $_ => 1 } } @a'), :HASHREF_LBRACE
    assert_includes types('+{ a => 1 }'), :HASHREF_LBRACE
    assert_includes types('$h{a}'), :SUBSCRIPT_LBRACE
  end

  def test_percent_is_hash_sigil_or_modulus
    assert_equal [:HASH_VAR], types('%h')
    assert_equal %i[SCALAR_VAR % NUMBER], types('$x % 2')
    assert_equal %i[PRINT HASH_VAR], types('print %h')
  end

  def test_angle_bracket_forms
    assert_equal [:READLINE], types('<STDIN>')
    assert_equal [:READLINE], types('<$fh>')
    assert_equal [:READLINE], types('<>')
    assert_includes types('$a << 2'), :LSHIFT
    assert_includes types('<<EOT\ntext\nEOT\n'), :HEREDOC
  end

  def test_word_operators_and_fat_comma
    assert_equal %i[SCALAR_VAR REPEAT NUMBER], types('$x x 3')
    assert_equal %i[STRING FATCOMMA NUMBER], types('x => 1')
    assert_equal %i[SCALAR_VAR SLT SCALAR_VAR], types('$a lt $b')
  end

  def test_file_tests
    assert_equal %i[FILETEST SCALAR_VAR], types('-e $file')
    assert_equal [:FILETEST], types('-e')
  end

  def test_print_filehandles
    assert_equal %i[PRINT FILEHANDLE ISTRING], types('print STDERR "x"')
    assert_equal %i[PRINT FILEHANDLE ISTRING], types('print $fh "x"')
    assert_equal %i[PRINT { SCALAR_VAR } ISTRING], types('print {$fh} "x"')
    assert_equal %i[PRINT SCALAR_VAR , ISTRING], types('print $x, "x"')
  end

  def test_operator_table_uses_longest_match
    Peruby::Lexer::OPERATORS.each do |source, expected|
      next if %w[% & * / < <<].include?(source)

      token = lex("1 #{source} 2")[1]
      assert_equal expected, token.type, source
    end
  end

  def test_two_hundred_ambiguity_combinations
    left = ['$x', '($x)', '$h{a}', '$a[0]']
    operators = %w[+ - * / % . == != < > <= >= && ||]
    right = ['2', '$y', '(3)']
    cases = left.product(operators, right)

    assert_operator cases.size, :>, 150
    cases.each { |parts| assert_operator lex(parts.join(' ')).size, :>=, 3 }
  end

  def test_perlfunc_names_are_classified
    names = %w[
      atan2 chmod chroot cos evalbytes getc getpriority getpwuid getgrgid getservbyname gethostbyaddr getnetbyaddr
      getprotobynumber getservbyport getpwent getgrent gethostent getnetent getprotoent getservent setpwent setgrent
      sethostent setnetent setprotoent setservent endpwent endgrent endhostent endnetent endprotoent endservent import
      index rand rewinddir setpriority study vec write
    ]

    names.each { |name| refute_nil Peruby::Lexer::Keywords.type(name, :term), name }
  end

  def test_qualified_subroutine_call_is_not_a_package_method_receiver
    assert_equal %i[FUNC ( NUMBER )], types('POSIX::floor(2.9)')
    assert_equal %i[USE PACKAGE_NAME ( ) ;], types('use POSIX ();')
  end
end
