# frozen_string_literal: true

module Peruby
  module Op
    # Print operation with Perl output separators.
    class Print < Base
      def initialize(handle, arguments)
        @handle = handle
        @arguments = arguments
      end

      def run(env, context)
        values = @arguments ? @arguments.run(env, :list) : [env.fetch(:scalar, '_')]
        separator = Conv.to_str(env.fetch(:scalar, ',').get)
        ending = Conv.to_str(env.fetch(:scalar, '\\').get)
        env.runtime.output(@handle).print(values.map { |cell| Conv.to_str(cell.get) }.join(separator), ending)
        context == :list ? [Scalar.new(1)] : 1
      end
    end
  end
end
