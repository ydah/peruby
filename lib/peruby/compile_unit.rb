# frozen_string_literal: true

module Peruby
  # One parse/compile/run unit.
  class CompileUnit
    attr_reader :runtime, :file

    def initialize(runtime: Runtime.new, file: '-e')
      @runtime = runtime
      @file = file
    end

    def compile(source)
      operation = Compiler.new.compile(Parser.parse(source, file: @file, unit: self))
      @runtime.run_phase(:check)
      operation
    end

    def run(source, context: :void)
      operation = compile(source)
      @runtime.run_phase(:init)
      operation.run(@runtime.env, context)
    end

    def register_phase(kind, block, _token)
      operation = Compiler.new.compile(block)
      return operation.run(@runtime.env, :void) if kind == :begin

      @runtime.register_phase(kind, operation)
    end
  end
end
