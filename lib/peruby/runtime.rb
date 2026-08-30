# frozen_string_literal: true

require_relative 'runtime/env'
require_relative 'runtime/interpolation'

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
  end
end
