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
        @compile_env = (env || @runtime.env).fork
        @compile_scopes = [{}]
        @predeclared = {}.compare_by_identity
        strict = @compile_env.strict_categories
        warnings = @runtime.warning_categories
        tree = Parser.parse(source, file: @file, known_subs: known_subs(@compile_env.package), unit: self,
                                    package: @compile_env.package)
        Validator.validate(tree, runtime: @runtime, strict:, warnings:)
        operation = compiler.compile(tree)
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
      operation = Op::PackageBlock.new(package, compiler.compile(block))
      env = phase_env
      return operation.run(env, :void) if kind == :begin

      @runtime.register_phase(kind, operation, env:)
    end

    def run_at_compile_time(node)
      env = node.is_a?(Node::Use) ? @compile_env : phase_env
      compiler.compile(node).run(env, :void)
    end

    def enter_compile_scope
      @compile_scopes << {}
    end

    def leave_compile_scope
      @compile_scopes.pop
    end

    def predeclare(node)
      # perlmod: BEGIN runs immediately and can see lexicals declared before it.
      variables = node.variable.is_a?(Node::Variable) ? [node.variable] : node.variable.items
      values = variables.map { |variable| empty_value(variable.sigil) }
      variables.zip(values) do |variable, value|
        @compile_scopes.last[[variable.sigil, variable.name]] = value if value
      end
      @predeclared[node] = values
    end

    def predeclare_variable(variable)
      @compile_scopes.last[[variable.sigil, variable.name]] = empty_value(variable.sigil)
    end

    private

    def compiler = Compiler.new(predeclared: @predeclared)

    def phase_env
      @compile_env.fork.tap do |env|
        @compile_scopes.each do |scope|
          scope.each { |(sigil, name), value| env.bind(sigil, name, value) }
        end
      end
    end

    def empty_value(sigil)
      { scalar: Scalar, array: PerlArray, hash: PerlHash }[sigil]&.new
    end

    def known_subs(package)
      @runtime.stash.symbols(package).filter_map do |name, glob|
        next unless glob.code

        prototype = glob.code.prototype
        [name, prototype&.start_with?('&') ? :listop : prototype]
      end.to_h
    end
  end
end
