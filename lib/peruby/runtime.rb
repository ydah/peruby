# frozen_string_literal: true

require_relative 'runtime/env'
require_relative 'runtime/interpolation'
require_relative 'runtime/code'

module Peruby
  # Process-wide interpreter state.
  class Runtime
    attr_reader :stash, :stdout, :stderr

    def initialize(stdout: $stdout, stderr: $stderr)
      @stash = Stash.new
      @stdout = stdout
      @stderr = stderr
      @stash.glob('"').scalar.set(' ')
      @stash.glob(',').scalar.set(nil)
      @stash.glob('\\').scalar.set(nil)
    end

    def env
      Env.new(self)
    end

    def output(handle)
      handle == 'STDERR' ? @stderr : @stdout
    end

    def call(code, arguments, context)
      env = code.environment.fork(want: context)
      env.bind(:array, '_', PerlArray.new(arguments))
      result = catch(:peruby_return) { code.body.run(env, context) }
      context == :list ? Array(result).map(&:copy) : result
    end
  end
end
