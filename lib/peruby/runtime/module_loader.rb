# frozen_string_literal: true

# Interpreter namespace.
module Peruby
  # Reentrant require/use loader with user @INC taking precedence.
  class ModuleLoader
    @modules = {}
    class << self
      attr_reader :modules

      def define(name, &block) = @modules[name] = block
    end

    def initialize(runtime)
      @runtime = runtime
      @loading = []
    end

    def require_module(name)
      key = filename(name)
      return 1 if @runtime.stash.glob('INC').hash.exists?(key)
      raise PerlError, "Recursive require of #{key}" if @loading.include?(key)

      @loading << key
      path = find(key)
      source = path ? load_file(path, key) : load_internal(name, key)
      @runtime.stash.glob('INC').hash.slot(key).set(source)
      1
    ensure
      @loading.delete(key) if key
    end

    private

    def filename(name)
      value = Conv.to_str(name)
      value.end_with?('.pl', '.pm') ? value : "#{value.gsub('::', '/')}.pm"
    end

    def find(filename)
      @runtime.stash.glob('INC').array.cells.filter_map do |cell|
        next unless cell.get.is_a?(String)

        path = File.expand_path(filename, cell.get)
        path if File.file?(path)
      end.first
    end

    def load_file(path, key)
      value = CompileUnit.new(runtime: @runtime, file: path).run(File.read(path), context: :scalar)
      raise PerlError, "#{key} did not return a true value" unless Conv.truthy?(value)

      path
    end

    def load_internal(name, key)
      implementation = self.class.modules[Conv.to_str(name)]
      raise PerlError, "Can't locate #{key} in @INC" unless implementation

      implementation.call(@runtime)
      '(peruby internal)'
    end
  end

  def self.define_module(name, &)
    ModuleLoader.define(name, &)
  end
end
