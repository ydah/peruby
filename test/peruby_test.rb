# frozen_string_literal: true

require 'test_helper'
require 'peruby/cli'

class PerubyTest < Minitest::Test
  def test_has_a_version
    refute_empty Peruby::VERSION
  end

  def test_cli_prints_version
    output = StringIO.new

    assert_equal 0, Peruby::CLI.run(['--version'], out: output)
    assert_equal "peruby #{Peruby::VERSION}\n", output.string
  end
end
