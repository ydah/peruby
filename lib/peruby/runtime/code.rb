# frozen_string_literal: true

module Peruby
  # Compiled Perl subroutine and its captured lexical environment.
  Code = Data.define(:name, :body, :environment, :package, :prototype)
  GotoRequest = Data.define(:code)
end
