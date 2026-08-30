# frozen_string_literal: true

module Peruby
  # One parse/compile/run unit.
  class CompileUnit
    attr_reader :runtime, :file

    def initialize(runtime: Runtime.new, file: '-e', interpreter: :compiled)
      @runtime = runtime
      @file = file
      @interpreter = interpreter
    end

    def compile(source, env: nil)
      @runtime.with_file(@file) do
        previous_env = @compile_env
        @compile_env = env || @runtime.env
        strict = @compile_env.strict_categories
        warnings = @runtime.warning_categories
        tree = Parser.parse(source, file: @file, known_subs: known_subs(@compile_env.package), unit: self,
                                    package: @compile_env.package)
        Validator.validate(tree, runtime: @runtime, strict:, warnings:)
        operation = Compiler.new.compile(tree)
        @runtime.run_phase(:check)
        @interpreter == :tree ? operation : Op::Compiled.new(operation.to_callable, operation.to_subroutine_callable)
      ensure
        @compile_env = previous_env
      end
    end

    def run(source, context: :void)
      @runtime.with_file(@file) do
        operation = compile(source)
        @runtime.run_phase(:init)
        @runtime.local_stack.within { operation.run(@runtime.env, context) }
      end
    end

    def register_phase(kind, block, _token, package)
      Validator.validate(block, runtime: @runtime, strict: @compile_env&.strict_categories || Set.new,
                                warnings: @runtime.warning_categories)
      operation = Op::PackageBlock.new(package, Compiler.new.compile(block))
      return operation.run(@compile_env || @runtime.env, :void) if kind == :begin

      @runtime.register_phase(kind, operation)
    end

    def run_at_compile_time(node)
      Compiler.new.compile(node).run(@compile_env || @runtime.env, :void)
    end

    private

    def known_subs(package)
      @runtime.stash.symbols(package).filter_map do |name, glob|
        next unless glob.code

        prototype = glob.code.prototype
        [name, prototype&.start_with?('&') ? :listop : prototype]
      end.to_h
    end
  end
end
