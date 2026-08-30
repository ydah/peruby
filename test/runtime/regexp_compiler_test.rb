# frozen_string_literal: true

require 'test_helper'

class RegexpCompilerTest < Minitest::Test
  def test_anchor_conversion
    assert_equal ['\\Afoo(?=\\n?\\z)', 0], Peruby::RegexpCompiler.transform('^foo$')
    assert_equal ['^foo$', 0], Peruby::RegexpCompiler.transform('^foo$', 'm')
    assert_equal ['[^$^]\\^\\$', 0], Peruby::RegexpCompiler.transform('[^$^]\\^\\$')
  end

  def test_modifier_conversion
    source, options = Peruby::RegexpCompiler.transform('.', 'isx')

    assert_equal '.', source
    assert_equal Regexp::IGNORECASE | Regexp::MULTILINE | Regexp::EXTENDED, options
    assert Peruby::RegexpCompiler.compile('.', 's').match?("\n")
  end

  def test_recursive_and_ascii_conversion
    assert_equal ['(a)\\g<1>\\g<0>', 0], Peruby::RegexpCompiler.transform('(a)(?1)(?R)')
    assert_equal ['[0-9][^A-Za-z0-9_]', 0], Peruby::RegexpCompiler.transform('\\d\\W', 'a')
    assert_equal ['[ab]', Regexp::EXTENDED], Peruby::RegexpCompiler.transform("[ a # note\n b ]", 'xx')
    assert Peruby::RegexpCompiler.compile('(?^i:foo)').match?('FOO')
  end

  def test_rejects_regexp_code_execution
    assert_raises(Peruby::CompileError) { Peruby::RegexpCompiler.compile('(?{ dangerous() })') }
    assert_raises(Peruby::CompileError) { Peruby::RegexpCompiler.compile('(??{ dynamic() })') }
  end

  def test_more_than_one_hundred_anchor_cases
    101.times do |index|
      pattern = "^item#{index}$"
      regexp = Peruby::RegexpCompiler.compile(pattern)

      assert regexp.match?("item#{index}")
      refute regexp.match?("x\nitem#{index}")
      assert Peruby::RegexpCompiler.compile(pattern, 'm').match?("x\nitem#{index}")
    end
  end
end
