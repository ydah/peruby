# frozen_string_literal: true

module Peruby
  # Perl AV represented as an array of mutable scalar cells.
  class PerlArray
    attr_reader :cells

    def initialize(cells = [])
      @cells = cells
    end

    def fetch(index)
      index = normalize(index)
      return nil if index.negative?

      @cells[index]&.get
    end

    def slot(index)
      index = normalize(index)
      raise PerlError, 'Modification of non-creatable array value' if index.negative?

      @cells.fill(nil, @cells.length...index)
      @cells[index] ||= Scalar.new
    end

    def exists?(index)
      index = normalize(index.to_i)
      index >= 0 && index < @cells.length && !@cells[index].nil?
    end

    def delete(index)
      index = normalize(index.to_i)
      return nil if index.negative? || index >= @cells.length

      value = @cells[index]&.get
      @cells[index] = nil
      @cells.pop while @cells.last.nil?
      value
    end

    def size
      @cells.size
    end

    def list
      @cells.each_index.map do |index|
        @cells[index] || begin
          cell = Scalar.new { @cells[index] = cell }
          cell
        end
      end
    end

    def last_index
      size - 1
    end

    def last_index=(index)
      raise PerlError, 'Modification of non-creatable array value' if index < -1

      target_size = index + 1
      target_size < size ? @cells.slice!(target_size..) : @cells.fill(nil, size...target_size)
      index
    end

    def replace_cell(index, cell)
      index = normalize(index)
      raise PerlError, 'Modification of non-creatable array value' if index.negative?

      @cells.fill(nil, size...index)
      @cells[index] = cell
    end

    private

    def normalize(index)
      index.negative? ? index + size : index
    end
  end
end
