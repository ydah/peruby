# frozen_string_literal: true

module Peruby
  # Perl HV represented as string keys and mutable scalar cells.
  class PerlHash
    attr_reader :cells

    def initialize(cells = {})
      @cells = cells
    end

    def fetch(key)
      @cells[key.to_s]&.get
    end

    def slot(key)
      @cells[key.to_s] ||= Scalar.new
    end

    def exists?(key)
      @cells.key?(key.to_s)
    end

    def delete(key)
      @cells.delete(key.to_s)&.get
    end

    def keys
      @cells.keys
    end

    def list
      @cells.flat_map { |key, cell| [Scalar.new(key), cell] }
    end

    def replace_cell(key, cell)
      key = key.to_s
      cell ? @cells[key] = cell : @cells.delete(key)
    end
  end
end
