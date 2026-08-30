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
      Compiler.new.compile(Parser.parse(source, file: @file))
    end

    def run(source, context: :void)
      compile(source).run(@runtime.env, context)
    end
  end
end
