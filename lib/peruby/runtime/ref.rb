# frozen_string_literal: true

require 'weakref'

module Peruby
  # Perl reference with an optional blessed package.
  class Ref
    attr_accessor :blessed, :runtime

    def initialize(target, blessed = nil)
      @target = target
      @blessed = blessed
      @weak = false
    end

    def target
      @weak ? @target.__getobj__ : @target
    rescue WeakRef::RefError
      nil
    end

    def weaken!
      @target = WeakRef.new(@target)
      @weak = true
      self
    end

    def weak? = @weak

    def kind
      value = target
      return 'REF' if value.is_a?(Scalar) && value.get.is_a?(Ref)

      kinds = { Scalar => 'SCALAR', PerlArray => 'ARRAY', PerlHash => 'HASH', Glob => 'GLOB',
                Regexp => 'Regexp', Code => 'CODE' }
      kinds.fetch(value.class, nil)
    end

    def ref_string
      @blessed || kind
    end
  end
end
