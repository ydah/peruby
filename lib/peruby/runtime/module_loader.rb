# frozen_string_literal: true

# Interpreter namespace.
module Peruby
  # Definition collected by Peruby.define_module's small Ruby DSL.
  class ModuleDefinition
    attr_reader :exports, :functions

    def initialize
      @exports = []
      @functions = {}
    end

    def export_ok(*names) = @exports.concat(names.map(&:to_s))

    def sub(name, proto: nil, &implementation)
      @functions[name.to_s] = [proto, implementation]
    end

    def install(name, runtime)
      @functions.each do |sub_name, (prototype, implementation)|
        code = Code.new("#{name}::#{sub_name}", NativeBody.new(&implementation), runtime.env, name, prototype)
        runtime.stash.glob(code.name).code = code
      end
      runtime.stash.touch
    end
  end

  # Reentrant require/use loader with user @INC taking precedence.
  class ModuleLoader
    INTERNAL_MODULES = %w[
      strict warnings utf8 feature integer bytes vars lib parent base Exporter constant Carp Scalar::Util List::Util
      POSIX Data::Dumper Test::Builder Test::More Test::Simple File::Basename File::Spec File::Path File::Temp Cwd
      Getopt::Long JSON::PP Encode Time::HiRes Digest::MD5 Digest::SHA Storable Fcntl Errno overload mro
    ].freeze

    @modules = {}
    class << self
      attr_reader :modules

      def define(name, &block)
        return @modules[name] = block unless block.arity.zero?

        definition = ModuleDefinition.new
        definition.instance_eval(&block)
        @modules[name] = definition
      end

      def prototype(module_name, sub_name)
        implementation = @modules[module_name]
        implementation.functions.dig(sub_name, 0) if implementation.is_a?(ModuleDefinition)
      end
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
      kind, content = find(key)
      source = if kind == :path
                 load_file(content, key)
               elsif kind == :source
                 load_source(content, key)
               else
                 load_internal(name, key)
               end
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
      @runtime.stash.glob('INC').array.cells.each do |cell|
        value = cell.get
        if value.is_a?(String)
          path = File.expand_path(filename, value)
          return [:path, path] if File.file?(path)
        elsif value.is_a?(Ref) && value.kind == 'CODE'
          source = @runtime.call(value.target, [cell, Scalar.new(filename)], :scalar)
          source = source.target.get if source.is_a?(Ref) && source.target.is_a?(Scalar)
          return [:source, Conv.to_str(source)] if source
        end
      end
      nil
    end

    def load_file(path, key)
      value = CompileUnit.new(runtime: @runtime, file: path).run(File.read(path), context: :scalar)
      raise PerlError, "#{key} did not return a true value" unless Conv.truthy?(value)

      path
    end

    def load_source(source, key)
      value = CompileUnit.new(runtime: @runtime, file: key).run(source, context: :scalar)
      raise PerlError, "#{key} did not return a true value" unless Conv.truthy?(value)

      '(INC hook)'
    end

    def load_internal(name, key)
      implementation = self.class.modules[Conv.to_str(name)]
      return '(peruby internal)' if !implementation && INTERNAL_MODULES.include?(Conv.to_str(name))
      raise PerlError, "Can't locate #{key} in @INC" unless implementation

      if implementation.is_a?(ModuleDefinition)
        implementation.install(Conv.to_str(name), @runtime)
      else
        implementation.call(@runtime)
      end
      '(peruby internal)'
    end
  end

  def self.define_module(name, &)
    ModuleLoader.define(name, &)
  end
end
