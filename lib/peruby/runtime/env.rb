# frozen_string_literal: true

module Peruby
  # Runtime lexical environment and package fallback.
  class Env
    attr_reader :runtime

    def initialize(runtime)
      @runtime = runtime
      @scopes = [{}]
    end

    def with_scope
      @scopes << {}
      yield
    ensure
      @scopes.pop
    end

    def declare(sigil, name)
      @scopes.last[[sigil, name]] = empty_value(sigil)
    end

    def fetch(sigil, name)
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
