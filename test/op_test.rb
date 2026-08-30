# frozen_string_literal: true

require 'test_helper'

class OpTest < Minitest::Test
  def test_base_protocol_rejects_unimplemented_operations
    op = Peruby::Op::Base.new

    assert_raises(NotImplementedError) { op.run(nil, :scalar) }
    assert_raises(Peruby::PerlError) { op.lvalue(nil, :scalar) }
    assert_raises(Peruby::PerlError) { op.local_slot(nil) }
  end
end
