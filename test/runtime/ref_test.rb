# frozen_string_literal: true

require 'test_helper'

class RefTest < Minitest::Test
  def test_weak_reference_uses_ruby_weakref
    target = Peruby::Scalar.new(1)
    reference = Peruby::Ref.new(target)

    assert_same reference, reference.weaken!
    assert reference.weak?
    assert_same target, reference.target
  end
end
