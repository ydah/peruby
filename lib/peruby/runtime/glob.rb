# frozen_string_literal: true

module Peruby
  # Five independent value slots associated with one Perl symbol name.
  class Glob
    SLOTS = %i[scalar array hash code io].freeze

    attr_reader :full_name
    attr_accessor(*SLOTS)

    def initialize(full_name)
      @full_name = full_name
      @scalar = Scalar.new
      @array = PerlArray.new
      @hash = PerlHash.new
    end

    def replace(slot, value)
      raise ArgumentError, "unknown glob slot: #{slot}" unless SLOTS.include?(slot)

      public_send("#{slot}=", value)
    end
  end
end
