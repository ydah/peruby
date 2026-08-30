# frozen_string_literal: true

module Peruby
  # Perl reference with an optional blessed package.
  class Ref
    attr_reader :target
    attr_accessor :blessed

    def initialize(target, blessed = nil)
      @target = target
      @blessed = blessed
    end

    def kind
      return 'REF' if @target.is_a?(Scalar) && @target.get.is_a?(Ref)

      { Scalar => 'SCALAR', PerlArray => 'ARRAY', PerlHash => 'HASH', Glob => 'GLOB', Regexp => 'Regexp' }
        .fetch(@target.class, @target.respond_to?(:call) ? 'CODE' : nil)
    end

    def ref_string
      @blessed || kind
    end
  end
end
