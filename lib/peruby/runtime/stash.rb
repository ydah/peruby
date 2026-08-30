# frozen_string_literal: true

module Peruby
  # Rooted Perl package symbol table.
  class Stash
    attr_reader :generation

    def initialize
      @packages = Hash.new { |packages, name| packages[name] = {} }
      @names = {}
      @generation = 0
    end

    def glob(name)
      package, symbol = split(name)
      @packages[package][symbol] ||= begin
        @generation += 1
        Glob.new("#{package}::#{symbol}")
      end
    end

    def fetch(name)
      package, symbol = split(name)
      @packages[package][symbol]
    end

    def symbols(package = 'main')
      @packages[normalize_package(package)].dup
    end

    def touch
      @generation += 1
    end

    private

    def split(name)
      value = name.to_s
      return @names[value] if @names.key?(value)

      parts = value.gsub("'", '::').split('::').reject(&:empty?)
      symbol = parts.pop
      @names[value] = [normalize_package(parts.join('::')), symbol]
    end

    def normalize_package(package)
      package.empty? || package == 'main' ? 'main' : package.delete_suffix('::')
    end
  end
end
