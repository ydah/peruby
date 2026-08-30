# frozen_string_literal: true

module Peruby
  # Mutable Perl scalar cell. Sharing a cell represents Perl aliasing.
  class Scalar
    attr_accessor :value, :pos

    def initialize(value = nil)
      @value = value
    end

    alias get value

    def set(value)
      @value = value
      self
    end

    def copy
      self.class.new(@value)
    end
  end

  Dualvar = Data.define(:num, :str)
end
