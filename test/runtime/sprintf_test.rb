# frozen_string_literal: true

require 'test_helper'

class SprintfTest < Minitest::Test
  def test_common_conversions
    # rubocop:disable-next Style/FormatStringToken
    actual = Peruby::Sprintf.format('name=%s count=%03d hex=%#x', ['peruby', 3, 255])
    assert_equal 'name=peruby count=003 hex=0xff', actual
    assert_equal 'b', Peruby::Sprintf.format('%2$s', %w[a b])
    assert_equal '65.66', Peruby::Sprintf.format('%v', ['AB'])
    assert_equal '41.42', Peruby::Sprintf.format('%vX', ['AB'])
    assert_equal '18446744073709551615', Peruby::Sprintf.format('%u', [-1])
    # rubocop:disable-next Style/FormatStringToken
    assert_equal '   12:1.25', Peruby::Sprintf.format('%*d:%.*f', [5, 12, 2, 1.25])
    assert_raises(Peruby::PerlError) { Peruby::Sprintf.format('%n', [1]) }
  end

  def test_more_than_one_hundred_fifty_integer_cases
    cases = (-75..75).to_a

    assert_operator cases.size, :>, 150
    cases.each { |value| assert_equal Kernel.format('%d', value), Peruby::Sprintf.format('%d', [value]) }
  end
end
