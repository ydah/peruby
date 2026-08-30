# frozen_string_literal: true

module Peruby
  # Restores dynamically localized values in reverse order.
  class LocalStack
    def initialize
      @restorers = []
    end

    def mark
      @restorers.size
    end

    def localize_glob(glob, slot, replacement = nil)
      old = glob.public_send(slot)
      @restorers << -> { glob.replace(slot, old) }
      glob.replace(slot, replacement || default_for(slot))
    end

    def localize_hash(hash, key)
      key = key.to_s
      old = hash.cells[key]
      @restorers << -> { hash.replace_cell(key, old) }
      hash.replace_cell(key, Scalar.new)
    end

    def localize_array(array, index)
      index += array.size if index.negative?
      old = array.cells[index]
      @restorers << -> { array.replace_cell(index, old) }
      array.replace_cell(index, Scalar.new)
    end

    def unwind_to(mark)
      @restorers.pop.call while @restorers.size > mark
    end

    def within
      saved = mark
      yield
    ensure
      unwind_to(saved)
    end

    private

    def default_for(slot)
      { scalar: Scalar.new, array: PerlArray.new, hash: PerlHash.new }[slot]
    end
  end
end
