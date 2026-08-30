# frozen_string_literal: true

module Peruby
  # Runtime lexical environment and package fallback.
  class Env
    attr_reader :runtime, :want, :package, :generation, :state_owner

    def initialize(runtime, scopes: nil, want: :void, package: 'main', state_owner: nil)
      @runtime = runtime
      @scopes = scopes || [{}]
      @want = want
      @package = package
      @state_owner = state_owner
      @generation = 0
      @lookup_cache = {}
    end

    def with_scope(&)
      @scopes << {}
      @runtime.with_match_scope(&)
    ensure
      invalidate unless @scopes.pop.empty?
    end

    def declare(sigil, name)
      invalidate
      @scopes.last[[sigil, name]] = empty_value(sigil)
    end

    def bind(sigil, name, value)
      invalidate
      @scopes.last[[sigil, name]] = value
    end

    def fork(want: :void, package: @package, state_owner: nil)
      self.class.new(@runtime, scopes: @scopes.dup << {}, want:, package:, state_owner:)
    end

    def call_frame(arguments, want:, package:, state_owner:)
      arguments_scope = { [:array, '_'].freeze => PerlArray.new(arguments) }
      self.class.new(@runtime, scopes: @scopes.dup << arguments_scope, want:, package:, state_owner:)
    end

    def capture
      self.class.new(@runtime, scopes: @scopes.map(&:dup), want: @want, package: @package, state_owner: @state_owner)
    end

    def fetch(sigil, name)
      fetch_key([sigil, name])
    end

    def fetch_key(key)
      sigil, name = key
      match_value = @runtime.match_state.fetch(sigil, name)
      return match_value if match_value

      cached = @lookup_cache[key]
      return cached if cached

      scope = @scopes.reverse_each.find { |candidate| candidate.key?(key) }
      return @lookup_cache[key] = scope[key] if scope

      @lookup_cache[key] = glob_value(sigil, name)
    end

    private

    def invalidate
      @generation += 1
      @lookup_cache.clear
    end

    def empty_value(sigil)
      case sigil
      when :scalar then Scalar.new
      when :array then PerlArray.new
      when :hash then PerlHash.new
      else raise ArgumentError, "unknown sigil: #{sigil}"
      end
    end

    def glob_value(sigil, name)
      glob = @runtime.stash.glob(name)
      case sigil
      when :scalar then glob.scalar
      when :array then glob.array
      when :hash then glob.hash
      when :code then glob.code
      when :glob then glob
      else raise ArgumentError, "unknown sigil: #{sigil}"
      end
    end
  end
end
