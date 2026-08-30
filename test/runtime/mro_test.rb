# frozen_string_literal: true

require 'test_helper'

class MroTest < Minitest::Test
  def test_isa_changes_invalidate_linearization_by_signature
    runtime = Peruby::Runtime.new
    runtime.stash.glob('Child::ISA').array.cells << Peruby::Scalar.new('First')

    assert runtime.mro.isa?('Child', 'First')
    runtime.stash.glob('Child::ISA').array.cells.replace([Peruby::Scalar.new('Second')])
    refute runtime.mro.isa?('Child', 'First')
    assert runtime.mro.isa?('Child', 'Second')
  end

  def test_c3_diamond_linearization_resolves_consistently
    runtime = Peruby::Runtime.new
    runtime.stash.glob('Left::ISA').array.cells << Peruby::Scalar.new('Base')
    runtime.stash.glob('Right::ISA').array.cells << Peruby::Scalar.new('Base')
    runtime.stash.glob('Child::ISA').array.cells.push(Peruby::Scalar.new('Left'), Peruby::Scalar.new('Right'))
    runtime.mro.set('Child', :c3)

    assert runtime.mro.isa?('Child', 'Base')
  end
end
