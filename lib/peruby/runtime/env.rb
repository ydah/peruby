# frozen_string_literal: true

module Peruby
  # Runtime lexical environment and package fallback.
  class Env
    attr_reader :runtime, :want

    def initialize(runtime, scopes: nil, want: :void)
      @runtime = runtime
      @scopes = scopes || [{}]
      @want = want
    end

    def with_scope(&)
      @scopes << {}
      @runtime.with_match_scope(&)
    ensure
      @scopes.pop
    end

    def declare(sigil, name)
      @scopes.last[[sigil, name]] = empty_value(sigil)
    end

    def bind(sigil, name, value)
      @scopes.last[[sigil, name]] = value
    end

    def fork(want: :void)
      self.class.new(@runtime, scopes: @scopes.map(&:dup) << {}, want:)
    end

    def capture
      self.class.new(@runtime, scopes: @scopes.map(&:dup), want: @want)
    end

    def fetch(sigil, name)
      match_value = @runtime.match_state.fetch(sigil, name)
      return match_value if match_value

      scope = @scopes.reverse_each.find { |candidate| candidate.key?([sigil, name]) }
      return scope[[sigil, name]] if scope

      glob_value(sigil, name)
    end

    private

    def empty_value(sigil)
      { scalar: Scalar.new, array: PerlArray.new, hash: PerlHash.new }.fetch(sigil)
    end

    def glob_value(sigil, name)
      glob = @runtime.stash.glob(name)
      { scalar: glob.scalar, array: glob.array, hash: glob.hash, code: glob.code, glob: glob }.fetch(sigil)
    end
  end
end
