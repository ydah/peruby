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

      def argument_cells(env, prototype = nil)
        return prototype_cells(env, prototype) unless prototype.nil?
        return @items.first.argument_cells(env) if @items.length == 1

        @items.flat_map { |item| item.argument_cells(env) }
      end

      def argument_callable
        return ->(_env, _prototype = nil) { [] } if @items.empty?

        operations = @items.map(&:to_callable)
        lambda do |env, prototype = nil|
          next prototype_cells(env, prototype) if prototype

          operations.flat_map { |operation| operation.call(env, :list) }
        end
      end

      def empty? = @items.empty?

      def lvalue(env, _context)
        @items.flat_map do |item|
          value = item.lvalue(env, :scalar)
          value.is_a?(Array) ? value : [value]
        end
      end

      private

      def prototype_cells(env, prototype)
        specs = prototype.delete(';').scan(/\\?[$@%&*+_]/)
        cells = []
        @items.each_with_index do |item, index|
          spec = specs[index]
          if %w[@ %].include?(spec)
            cells.concat(@items[index..].flat_map { |rest| rest.argument_cells(env) })
            break
          end

          cells << prototype_cell(env, item, spec)
        end
        cells
      end

      def prototype_cell(env, item, spec)
        return Scalar.new(Ref.new(item.aggregate(env, spec == '\\@' ? :array : :hash))) if %w[\@ \%].include?(spec)
        return item.argument_cells(env).first if %w[& *].include?(spec)

        cell = item.lvalue(env, :scalar)
        cell.is_a?(Scalar) ? cell : Scalar.new(item.run(env, :scalar))
      rescue PerlError
        Scalar.new(item.run(env, :scalar))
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
