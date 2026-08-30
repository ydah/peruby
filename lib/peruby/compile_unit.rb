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

    def compile(source)
      @runtime.with_file(@file) do
        tree = Parser.parse(source, file: @file, unit: self)
        Validator.validate(tree, runtime: @runtime)
        operation = Compiler.new.compile(tree)
        @runtime.run_phase(:check)
        @interpreter == :tree ? operation : Op::Compiled.new(operation.to_callable, operation.to_subroutine_callable)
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
      operation = Op::PackageBlock.new(package, Compiler.new.compile(block))
      return operation.run(@runtime.env, :void) if kind == :begin

      @runtime.register_phase(kind, operation)
    end

    def run_at_compile_time(node)
      Compiler.new.compile(node).run(@runtime.env, :void)
    end
  end
end
