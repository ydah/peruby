# frozen_string_literal: true

require_relative 'peruby/version'
require_relative 'peruby/errors'
require_relative 'peruby/runtime/scalar'
require_relative 'peruby/runtime/perl_array'
require_relative 'peruby/runtime/perl_hash'
require_relative 'peruby/runtime/glob'
require_relative 'peruby/runtime/ref'
require_relative 'peruby/runtime/conv'
require_relative 'peruby/runtime/stash'
require_relative 'peruby/runtime/local_stack'
require_relative 'peruby/runtime/sprintf'
require_relative 'peruby/runtime/regexp_compiler'
require_relative 'peruby/runtime/match_state'
require_relative 'peruby/runtime/mro'
require_relative 'peruby/runtime/io_handle'
require_relative 'peruby/runtime/module_loader'
require_relative 'peruby/runtime/test_builder'
require_relative 'peruby/op'
require_relative 'peruby/lexer'
require_relative 'peruby/node'
require_relative 'peruby/parser'
require_relative 'peruby/runtime'
require_relative 'peruby/compiler'
require_relative 'peruby/compile_unit'

# Pure Ruby implementation of a Perl 5 interpreter.
module Peruby; end
