# frozen_string_literal: true

module Peruby
  class Error < StandardError; end
  class CompileError < Error; end

  # Runtime exception retaining Perl's scalar error value.
  class PerlError < Error
    attr_reader :value

    def initialize(message = nil, value: nil, formatted: false)
      @value = value.nil? ? message : value
      @formatted = formatted
      super(message)
    end

    def formatted? = @formatted
  end
end
