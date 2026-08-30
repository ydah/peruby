# frozen_string_literal: true

module Peruby
  module Op
    # Shared label-aware last/next/redo handling.
    module LoopExecution
      private

      def run_iteration?(env, body = @body)
        loop do
          body.run(env, :void)
          break
        rescue LoopControl => e
          raise unless e.label.nil? || e.label == @label

          return false if e.kind == :last
          break if e.kind == :next
        end
        @continue&.run(env, :void)
        true
      end
    end

    # Ordered statement execution, optionally in a lexical scope.
    class Sequence < Base
      def initialize(operations, scoped: false)
        @operations = operations
        @scoped = scoped
        @warning_scope = operations.any?(&:warning_directive?)
      end

      def run(env, context)
        execute = -> { execute_operations(env, context) }
        scoped = -> { @scoped ? env.with_scope(&execute) : execute.call }
        @warning_scope ? env.runtime.with_warning_scope(&scoped) : scoped.call
      end

      def run_subroutine(env, context)
        if !@scoped && @operations.last.respond_to?(:return_value)
          @operations[0...-1].each { |operation| operation.run(env, :void) }
          return @operations.last.return_value(env, context)
        end

        catch(:peruby_return) { run(env, context) }
      end

      def to_callable
        operations = @operations.map(&:to_callable)
        execute = lambda do |env, context|
          next nil if operations.empty?

          operations[0...-1].each { |operation| operation.call(env, :void) }
          operations.last.call(env, context)
        end
        callable = @scoped ? ->(env, context) { env.with_scope { execute.call(env, context) } } : execute
        warning_callable(callable)
      end

      def to_subroutine_callable
        operations = @operations.map(&:to_callable)
        if !@scoped && @operations.last.respond_to?(:return_callable)
          returning = @operations.last.return_callable
          callable = lambda do |env, context|
            operations[0...-1].each { |operation| operation.call(env, :void) }
            returning.call(env, context)
          end
          return warning_callable(callable)
        end

        callable = to_callable
        ->(env, context) { catch(:peruby_return) { callable.call(env, context) } }
      end

      def to_void_callable
        operations = @operations.map do |operation|
          next operation.to_void_callable if operation.respond_to?(:to_void_callable)

          callable = operation.to_callable
          ->(env) { callable.call(env, :void) }
        end
        execute = ->(env) { operations.each { |operation| operation.call(env) } }
        callable = @scoped ? ->(env) { env.with_scope { execute.call(env) } } : execute
        return callable unless @warning_scope

        ->(env) { env.runtime.with_warning_scope { callable.call(env) } }
      end

      private

      def warning_callable(callable)
        return callable unless @warning_scope

        ->(env, context) { env.runtime.with_warning_scope { callable.call(env, context) } }
      end

      def execute_operations(env, context)
        return nil if @operations.empty?

        @operations[0...-1].each { |operation| operation.run(env, :void) }
        @operations.last.run(env, context)
      end
    end

    # Conditional branch operation.
    class Conditional < Base
      def initialize(condition, then_branch, else_branch)
        @condition = condition
        @then_branch = then_branch
        @else_branch = else_branch
      end

      def run(env, context)
        branch = Conv.truthy?(@condition.run(env, :scalar)) ? @then_branch : @else_branch
        branch&.run(env, context)
      end

      def to_callable
        condition = @condition.to_callable
        scalar_condition = @condition.scalar_callable if @condition.respond_to?(:scalar_callable)
        then_branch = @then_branch.to_callable
        else_branch = @else_branch&.to_callable
        lambda do |env, context|
          value = scalar_condition ? scalar_condition.call(env) : condition.call(env, :scalar)
          branch = Conv.truthy?(value) ? then_branch : else_branch
          branch&.call(env, context)
        end
      end
    end

    # Changes the package used for unqualified global names.
    class PackageSwitch < Base
      def initialize(name) = @name = name
      def run(env, _context) = env.package = @name
    end

    # Temporarily changes the current package for one lexical block.
    class PackageBlock < Base
      def initialize(name, body)
        @name = name
        @body = body
      end

      def run(env, context) = env.with_package(@name) { @body.run(env, context) }

      def to_callable
        body = @body.to_callable
        ->(env, context) { env.with_package(@name) { body.call(env, context) } }
      end
    end

    # A standalone Perl block behaves as a one-iteration loop.
    class BareBlock < Base
      def initialize(body, label)
        @body = body
        @label = label
      end

      def run(env, context)
        loop do
          return @body.run(env, context)
        rescue LoopControl => e
          raise unless e.label.nil? || e.label == @label

          return nil unless e.kind == :redo
        end
      end
    end

    # While or until loop operation.
    class While < Base
      include LoopExecution

      def initialize(condition, body, until_loop, continuation = nil, label = nil)
        @condition = condition
        @body = body
        @until_loop = until_loop
        @continue = continuation
        @label = label
      end

      def run(env, _context)
        loop do
          truth = Conv.truthy?(@condition.run(env, :scalar))
          break if @until_loop ? truth : !truth

          break unless run_iteration?(env)
        end
        nil
      end

      def to_callable
        condition = @condition.to_callable
        scalar_condition = @condition.scalar_callable if @condition.respond_to?(:scalar_callable)
        body = @body.to_callable
        void_body = @body.to_void_callable if @body.respond_to?(:to_void_callable)
        continuation = @continue&.to_callable
        lambda do |env, _context|
          loop do
            value = scalar_condition ? scalar_condition.call(env) : condition.call(env, :scalar)
            truth = Conv.truthy?(value)
            break if @until_loop ? truth : !truth

            keep_going = compiled_iteration?(env, body, void_body, continuation)
            break unless keep_going
          end
          nil
        end
      end

      private

      def compiled_iteration?(env, body, void_body, continuation)
        loop do
          void_body ? void_body.call(env) : body.call(env, :void)
          break
        rescue LoopControl => e
          raise unless e.label.nil? || e.label == @label

          return false if e.kind == :last
          break if e.kind == :next
        end
        continuation&.call(env, :void)
        true
      end
    end

    # Block and string eval sharing the current lexical environment.
    class Eval < Base
      def initialize(body, string, file: '-e')
        @body = body
        @string = string
        @file = file
      end

      def run(env, context)
        env.fetch(:scalar, '@').set('')
        result = if @string
                   env.with_scope do
                     source = Conv.to_str(@body.run(env, :scalar))
                     operation = CompileUnit.new(runtime: env.runtime, file: @file).compile(source, env:)
                     operation.run_subroutine(env, context)
                   end
                 else
                   @body.run_subroutine(env, context)
                 end
        env.fetch(:scalar, '@').set('')
        result
      rescue Error => e
        value = e.is_a?(PerlError) ? e.value : e.message
        value = env.runtime.error_message(value) unless value.is_a?(Ref)
        env.fetch(:scalar, '@').set(value)
        context == :list ? [] : nil
      end
    end
  end
end
