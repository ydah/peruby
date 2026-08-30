# frozen_string_literal: true

require 'test_helper'

class ConvTest < Minitest::Test
  TRUTH_CASES = {
    nil => false, '' => false, '0' => false, 0 => false, 0.0 => false,
    '0.0' => true, '00' => true, ' ' => true, '0E0' => true, 1 => true,
    Object.new => true, Peruby::Dualvar.new(0, '0') => false, Peruby::Dualvar.new(0, 'true') => true
  }.freeze

  NUMBER_CASES = {
    '3abc' => 3, '  -4.5e2xx' => -450.0, 'abc' => 0, '0x10' => 0,
    '.5' => 0.5, '1_000' => 1, '+12' => 12, '1e2' => 100.0,
    'Infinity' => Float::INFINITY, '-Inf' => -Float::INFINITY
  }.freeze

  STRING_CASES = {
    nil => '', 0.1 + 0.2 => '0.3', 1.0 / 3 => '0.333333333333333',
    1e20 => '1e+20', -0.0 => '0', Float::INFINITY => 'Inf',
    -Float::INFINITY => '-Inf', 12 => '12', 'text' => 'text'
  }.freeze

  def test_truth_conversion
    TRUTH_CASES.each { |value, expected| assert_equal expected, Peruby::Conv.truthy?(value), value.inspect }
  end

  def test_number_conversion
    NUMBER_CASES.each { |value, expected| assert_equal expected, Peruby::Conv.to_num(value), value.inspect }
    assert Peruby::Conv.to_num('NaN').nan?
    assert_equal 0, Peruby::Conv.to_num(nil)
    assert_equal 4, Peruby::Conv.to_num(4)
    assert_equal 5, Peruby::Conv.to_num(Peruby::Dualvar.new(5, 'five'))
    assert_kind_of Integer, Peruby::Conv.to_num(Peruby::Ref.new(Peruby::Scalar.new))
    assert_equal 0, Peruby::Conv.to_num(Object.new)
  end

  def test_string_conversion
    STRING_CASES.each { |value, expected| assert_equal expected, Peruby::Conv.to_str(value), value.inspect }
    assert_equal 'five', Peruby::Conv.to_str(Peruby::Dualvar.new(5, 'five'))
    assert_equal '*main::x', Peruby::Conv.to_str(Peruby::Glob.new('main::x'))
    assert_equal 'NaN', Peruby::Conv.to_str(Float::NAN)
    assert_match(/\AARRAY\(0x[0-9a-f]+\)\z/, Peruby::Conv.to_str(Peruby::Ref.new(Peruby::PerlArray.new)))
    blessed = Peruby::Ref.new(Peruby::PerlHash.new, 'Foo')
    assert_match(/\AFoo=HASH\(0x[0-9a-f]+\)\z/, Peruby::Conv.to_str(blessed))
    assert_equal 'object', Peruby::Conv.to_str(:object)
  end

  def test_integer_range_normalization
    assert_equal Peruby::Conv::IV_MAX, Peruby::Conv.norm_int(Peruby::Conv::IV_MAX)
    assert_kind_of Float, Peruby::Conv.norm_int(Peruby::Conv::IV_MAX + 1)
    assert_kind_of Float, Peruby::Conv.norm_int(Peruby::Conv::IV_MIN - 1)
    assert_equal 1.5, Peruby::Conv.norm_int(1.5)
  end

  def test_increment
    { 'aa' => 'ab', 'Az' => 'Ba', 'zz' => 'aaa', 'a9' => 'b0', '' => 1, '!' => 1 }.each do |value, expected|
      assert_equal expected, Peruby::Conv.increment(value)
    end
  end

  def test_classic_string_and_numeric_bitwise_operations
    assert_equal 'a', Peruby::Conv.bitwise(:|, 'A', ' ')
    assert_equal "\x03", Peruby::Conv.bitwise(:^, '1', '2')
    assert_equal 1, Peruby::Conv.bitwise(:|, 'A', 1)
    assert_equal "\xBE".b, Peruby::Conv.bit_not('A')
    assert_equal(-124, Peruby::Conv.bit_not(123))
  end

  def test_arithmetic_error_and_repeat_edges
    assert_equal 2.5, Peruby::Conv.divide(5, 2)
    assert_equal 1, Peruby::Conv.modulo(5, 2)
    assert_equal '', Peruby::Conv.repeat('x', -1)
    assert_raises(Peruby::PerlError) { Peruby::Conv.divide(1, 0) }
    assert_raises(Peruby::PerlError) { Peruby::Conv.modulo(1, 0) }
  end

  def test_reference_overloads_and_regexp_flags_cover_conversion_branches
    runtime = Object.new
    responses = { 'bool' => [true, 0], '0+' => [true, '4'], '""' => [true, 'shown'] }
    runtime.define_singleton_method(:overloaded) { |_value, operator| responses.fetch(operator, [false, nil]) }
    reference = Peruby::Ref.new(Peruby::Scalar.new(1))
    reference.runtime = runtime

    refute Peruby::Conv.truthy?(reference)
    assert_equal 4, Peruby::Conv.to_num(reference)
    assert_equal 'shown', Peruby::Conv.to_str(reference)

    responses.clear
    assert Peruby::Conv.truthy?(reference)
    assert_kind_of Integer, Peruby::Conv.to_num(reference)
    assert_match(/SCALAR\(0x/, Peruby::Conv.to_str(reference))

    assert_equal '(?^:x)', Peruby::Conv.to_str(Peruby::Ref.new(/x/))
    flags = Regexp::IGNORECASE | Regexp::MULTILINE | Regexp::EXTENDED
    assert_equal '(?^isx:x)', Peruby::Conv.to_str(Peruby::Ref.new(Regexp.new('x', flags)))
  end

  def test_more_than_two_hundred_conversion_cases
    cases = (-100..100).to_a

    assert_operator cases.size, :>, 200
    cases.each do |number|
      assert_equal number, Peruby::Conv.to_num(number)
      assert_equal number.to_s, Peruby::Conv.to_str(number)
      assert_equal !number.zero?, Peruby::Conv.truthy?(number)
    end
  end
end
