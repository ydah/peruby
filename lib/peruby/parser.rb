# frozen_string_literal: true

require_relative 'parser/grammar'

module Peruby
  # Public parser facade.
  module Parser
    module_function

    def parse(source, file: '-e', known_subs: {})
      Grammar.new.parse(source, file:, known_subs:)
    end
  end
end
