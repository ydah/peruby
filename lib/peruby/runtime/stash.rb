# frozen_string_literal: true

module Peruby
  # Rooted Perl package symbol table.
  class Stash
    def initialize
      @packages = Hash.new { |packages, name| packages[name] = {} }
    end

    def glob(name)
      package, symbol = split(name)
      @packages[package][symbol] ||= Glob.new("#{package}::#{symbol}")
    end

    def fetch(name)
      package, symbol = split(name)
      @packages[package][symbol]
    end

    def symbols(package = 'main')
      @packages[normalize_package(package)].dup
    end

    private

    def split(name)
      parts = name.to_s.gsub("'", '::').split('::').reject(&:empty?)
      symbol = parts.pop
      [normalize_package(parts.join('::')), symbol]
    end

    def normalize_package(package)
      package.empty? || package == 'main' ? 'main' : package.delete_suffix('::')
    end
  end
end
