# frozen_string_literal: true

module Peruby
  module Op
    # Perl comma list with context-dependent evaluation.
    class List < Base
      def initialize(items)
        @items = items
      end

      def run(env, context)
        return @items.flat_map { |item| item.run(env, :list) } if context == :list
        return nil if @items.empty?

        @items[0...-1].each { |item| item.run(env, :void) }
        @items.last.run(env, context)
      end

      def argument_cells(env)
        return @items.first.argument_cells(env) if @items.length == 1

        @items.flat_map { |item| item.argument_cells(env) }
      end

      def argument_callable
        operations = @items.map(&:to_callable)
        return ->(_env) { [] } if operations.empty?
        return ->(env) { operations.first.call(env, :list) } if operations.length == 1

        ->(env) { operations.flat_map { |operation| operation.call(env, :list) } }
      end
    end

    # Anonymous array reference.
    class ArrayLiteral < Base
      def initialize(items)
        @items = items
      end

      def run(env, context)
        cells = @items.flat_map { |item| item.run(env, :list) }.map(&:copy)
        value = Ref.new(PerlArray.new(cells))
        context == :list ? [Scalar.new(value)] : value
      end
    end

    # Anonymous hash reference.
    class HashLiteral < Base
      def initialize(items)
        @items = items
      end

      def run(env, context)
        values = @items.flat_map { |item| item.run(env, :list) }
        hash = PerlHash.new
        values.each_slice(2) { |key, value| hash.slot(Conv.to_str(key&.get)).set(value&.get) }
        ref = Ref.new(hash)
        context == :list ? [Scalar.new(ref)] : ref
      end
    end
  end
end
