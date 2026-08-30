# frozen_string_literal: true

module Peruby
  module Op
    # Array/hash access over package aggregates or references, with autovivification.
    class Element < Base
      def initialize(container, key, kind, dereference, **options)
        @container = container
        @key = key
        @kind = kind
        @dereference = dereference
        @slice = options.fetch(:slice, false)
        @key_value = options.fetch(:key_value, false)
      end

      def run(env, context)
        if @key_value && context == :list
          container = aggregate(env)
          return keys(env).flat_map { |key| [Scalar.new(Conv.to_str(key)), slot(container, key)] }
        end

        cells = lvalue(env, @slice ? :list : :scalar)
        return cells if context == :list && cells.is_a?(Array)

        cell = cells.is_a?(Array) ? cells.last : cells
        context == :list ? [cell] : cell&.get
      end

      def to_callable
        return super if @slice || @key_value

        key = @key.to_callable
        lvalue = lvalue_callable
        lambda do |env, context|
          cell = lvalue.call(env, key.call(env, :scalar))
          context == :list ? [cell] : cell&.value
        end
      end

      def scalar_callable
        return unless !@slice && !@key_value

        key = @key.scalar_callable if @key.respond_to?(:scalar_callable)
        key ||= ->(env) { @key.run(env, :scalar) }
        lvalue = lvalue_callable
        ->(env) { lvalue.call(env, key.call(env))&.value }
      end

      def lvalue_callable
        return ->(env, _key = nil) { lvalue(env, :list) } if @slice

        container = aggregate_callable
        kind = @kind
        lambda do |env, supplied_key = nil|
          key = supplied_key || @key.run(env, :scalar)
          key = key.value if key.respond_to?(:value)
          aggregate = container.call(env)
          kind == :array ? aggregate.slot(Conv.to_num(key).to_i) : aggregate.slot(Conv.to_str(key))
        end
      end

      def lvalue(env, context)
        container = aggregate(env)
        unless @slice
          key = @key.run(env, :scalar)
          cell = slot(container, key.respond_to?(:get) ? key.get : key)
          return context == :list ? [cell] : cell
        end

        keys = @key.run(env, @slice ? :list : :scalar)
        keys = Array(keys).map { |key| key.respond_to?(:get) ? key.get : key }
        cells = keys.map { |key| slot(container, key) }
        context == :list ? cells : cells.last
      end

      def exists?(env)
        container = aggregate(env)
        keys(env).all? { |key| container.exists?(key) }
      end

      def delete(env)
        container = aggregate(env)
        keys(env).map { |key| container.delete(key) }
      end

      def localize(env, stack)
        raise PerlError, "Can't localize slice" if @slice

        container = aggregate(env)
        key = @key.run(env, :scalar)
        key = key.get if key.respond_to?(:get)
        if @kind == :array
          stack.localize_array(container, Conv.to_num(key).to_i)
        else
          stack.localize_hash(container, Conv.to_str(key))
        end
      end

      private

      def aggregate_callable
        return ->(env) { aggregate(env) } unless @container.respond_to?(:aggregate_callable)

        @container.aggregate_callable(@kind, dereference: @dereference)
      end

      def aggregate(env)
        return @container.aggregate(env, @kind, dereference: @dereference) if @container.respond_to?(:aggregate)

        dereference(@container.lvalue(env, :scalar))
      end

      def keys(env)
        values = @key.run(env, @slice ? :list : :scalar)
        Array(values).map { |key| key.respond_to?(:get) ? key.get : key }
      end

      def dereference(cell)
        value = cell.get
        if value.nil?
          target = @kind == :array ? PerlArray.new : PerlHash.new
          value = Ref.new(target)
          cell.set(value)
        end
        expected = @kind == :array ? PerlArray : PerlHash
        raise PerlError, "Not a #{@kind.to_s.upcase} reference" unless value.is_a?(Ref) && value.target.is_a?(expected)

        value.target
      end

      def slot(container, key)
        @kind == :array ? container.slot(Conv.to_num(key).to_i) : container.slot(Conv.to_str(key))
      end
    end
  end
end
