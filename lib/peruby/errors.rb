# frozen_string_literal: true

module Peruby
  class Error < StandardError; end
  class CompileError < Error; end

  # Internal non-local control transfer for loop operators.
  class LoopControl < StandardError
    attr_reader :kind, :label

    def initialize(kind, label = nil)
      @kind = kind
      @label = label
      super([kind, label].compact.join(' '))
    end
  end

  # Non-error control flow for Perl's exit builtin.
  class PerlExit < StandardError
    attr_reader :status

    def initialize(status)
      @status = status
      super("exit #{status}")
    end
  end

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
