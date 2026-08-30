# frozen_string_literal: true

module Peruby
  # Perl HV represented as string keys and mutable scalar cells.
  class PerlHash
    attr_reader :cells

    def initialize(cells = {}, &on_set)
      @cells = cells
      @iterator = 0
      @on_set = on_set
    end

    def fetch(key)
      @cells[key.to_s]&.get
    end

    def slot(key)
      key = key.to_s
      unless @cells.key?(key)
        @iterator = 0
        @cells[key] = Scalar.new { |value| @on_set&.call(key, value) }
      end
      @cells[key]
    end

    def exists?(key)
      @cells.key?(key.to_s)
    end

    def delete(key)
      @iterator = 0
      @cells.delete(key.to_s)&.get
    end

    def keys
      @iterator = 0
      @cells.keys
    end

    def each_pair
      pair = @cells.to_a[@iterator]
      @iterator = pair ? @iterator + 1 : 0
      pair
    end

    def list
      @cells.flat_map { |key, cell| [Scalar.new(key), cell] }
    end

    def replace_cell(key, cell)
      @iterator = 0
      key = key.to_s
      cell ? @cells[key] = cell : @cells.delete(key)
    end
  end
end
