# frozen_string_literal: true

require_relative 'parser/grammar'

module Peruby
  # Public parser facade.
  module Parser
    module_function

    def parse(source, file: '-e', known_subs: {}, unit: nil, package: 'main')
      Grammar.new.parse(source, file:, known_subs:, unit:, package:)
    end
  end
end
