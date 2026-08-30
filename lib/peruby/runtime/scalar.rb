# frozen_string_literal: true

module Peruby
  # Mutable Perl scalar cell. Sharing a cell represents Perl aliasing.
  class Scalar
    attr_accessor :value, :pos

    def initialize(value = nil, &on_set)
      @value = value
      @on_set = on_set
    end

    alias get value

    def set(value)
      @value = value
      @on_set&.call(value)
      self
    end

    def copy
      self.class.new(@value)
    end
  end

  Dualvar = Data.define(:num, :str)
end
