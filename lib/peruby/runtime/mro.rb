# frozen_string_literal: true

module Peruby
  # Perl package method lookup over runtime @ISA values.
  class MRO
    def initialize(stash)
      @stash = stash
      @cache = {}
      @modes = Hash.new(:dfs)
    end

    def set(package, mode)
      raise PerlError, "Invalid MRO #{mode}" unless %i[dfs c3].include?(mode.to_sym)

      @modes[package] = mode.to_sym
      @cache.clear
    end

    def resolve(package, method, super_from: nil, autoload: true)
      start = super_from ? parents(super_from) : [package]
      order = start.flat_map { |candidate| linearized(candidate) }.uniq
      order << 'UNIVERSAL' unless order.include?('UNIVERSAL')
      found = order.filter_map { |candidate| method_entry(candidate, method) }.first
      return found if found
      return nil if method == 'DESTROY' || !autoload

      autoload = order.filter_map { |candidate| method_entry(candidate, 'AUTOLOAD') }.first
      if autoload
        owner, = autoload
        @stash.glob("#{owner}::AUTOLOAD").scalar.set("#{package}::#{method}")
      end
      autoload
    end

    def isa?(package, parent)
      package == parent || linearized(package).include?(parent)
    end

    def lineage(package) = linearized(package)

    private

    def linearized(package)
      key = [package, @modes[package], signature(package)]
      @cache[key] ||= @modes[package] == :c3 ? c3(package) : linearize([package])
    end

    def signature(package, seen = {})
      return package if seen[package]

      seen[package] = true
      [package, parents(package).map { |parent| signature(parent, seen) }]
    end

    def linearize(packages, seen = {})
      packages.flat_map do |package|
        next [] if seen[package]

        seen[package] = true
        [package, *linearize(parents(package), seen)]
      end
    end

    def c3(package)
      direct = parents(package)
      [package, *merge(direct.map { |parent| c3(parent) } + [direct])]
    end

    def merge(sequences)
      result = []
      sequences = sequences.map(&:dup).reject(&:empty?)
      until sequences.empty?
        candidate = sequences.filter_map(&:first).find do |head|
          sequences.none? { |sequence| sequence.drop(1).include?(head) }
        end
        raise PerlError, 'Inconsistent hierarchy during C3 merge' unless candidate

        result << candidate
        sequences.each { |sequence| sequence.shift if sequence.first == candidate }
        sequences.reject!(&:empty?)
      end
      result
    end

    def parents(package)
      @stash.glob("#{package}::ISA").array.cells.map { |cell| Conv.to_str(cell.get) }
    end

    def method_entry(package, method)
      code = @stash.fetch("#{package}::#{method}")&.code
      code && [package, code]
    end
  end
end
