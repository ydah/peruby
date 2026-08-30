# frozen_string_literal: true

module Peruby
  # Stateful Perl directory handle backed by Ruby's Dir.
  class DirectoryHandle
    def initialize(path)
      @directory = Dir.open(path)
    end

    def read = @directory.read
    def rewind = @directory.rewind && 1

    def close
      @directory.close
      1
    end
  end
end
