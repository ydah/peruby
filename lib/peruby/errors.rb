# frozen_string_literal: true

module Peruby
  class Error < StandardError; end
  class CompileError < Error; end
  class PerlError < Error; end
end
