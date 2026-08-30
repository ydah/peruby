# frozen_string_literal: true

require 'test_helper'
require_relative '../tools/cpan_report'

class CpanReportTest < Minitest::Test
  def test_requires_a_complete_nonempty_tap_run
    assert_equal :passed, CpanReport.classify("ok 1\nnot ok 2 # TODO later\n1..2\n", success: true)
    assert_equal :skipped, CpanReport.classify("1..0 # SKIP unavailable\n", success: true)
    assert_equal :failed, CpanReport.classify("1..0\n", success: true)
    assert_equal :failed, CpanReport.classify("ok 1\n1..2\n", success: true)
    assert_equal :failed, CpanReport.classify("not ok 1\n1..1\n", success: true)
    assert_equal :failed, CpanReport.classify("1..1\nok 1\n1..1\n", success: true)
    assert_equal :failed, CpanReport.classify("Bail out! broken\n1..0 # SKIP unavailable\n", success: true)
    assert_equal :failed, CpanReport.classify("ok 1\n1..1\n", success: false)
  end
end
