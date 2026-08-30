# frozen_string_literal: true

class Peruby::Parser::Grammar
  token EOF

  rule
    program: /* empty */ { result = nil }
  end

---- header
require "racc/parser"

module Peruby
  module Parser
  end
end
