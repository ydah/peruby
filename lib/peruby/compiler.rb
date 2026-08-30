# frozen_string_literal: true

require_relative 'op/literal'
require_relative 'op/variable'
require_relative 'op/expression'
require_relative 'op/assign'
require_relative 'op/control'
require_relative 'op/list'
require_relative 'op/io'

module Peruby
  # Converts immutable syntax nodes into executable operation trees.
  class Compiler
    def compile(node)
      method = "compile_#{node.class.name.split('::').last.gsub(/([a-z\d])([A-Z])/, '\\1_\\2').downcase}"
      raise CompileError, "Unsupported syntax node #{node.class}" unless respond_to?(method, true)

      send(method, node)
    end

    private

    def compile_program(node) = Op::Sequence.new(node.statements.map { |item| compile(item) })
    def compile_block(node) = Op::Sequence.new(node.statements.map { |item| compile(item) }, scoped: true)
    def compile_nop(_node) = Op::Literal.new(nil)
    def compile_literal(node) = Op::Literal.new(node.value)
    def compile_variable(node) = Op::Variable.new(node.sigil, node.name)
    def compile_unary(node) = Op::Unary.new(node.operator, compile(node.expression))
    def compile_binary(node) = Op::Binary.new(node.operator, compile(node.left), compile(node.right))

    def compile_ternary(node)
      Op::Ternary.new(compile(node.condition), compile(node.true_expression), compile(node.false_expression))
    end

    def compile_assign(node) = Op::Assign.new(node.operator, compile(node.left), compile(node.right))
    def compile_list(node) = Op::List.new(node.items.map { |item| compile(item) })
    def compile_array_literal(node) = Op::ArrayLiteral.new(node.items.map { |item| compile(item) })
    def compile_hash_literal(node) = Op::HashLiteral.new(node.items.map { |item| compile(item) })

    def compile_my(node)
      Op::Declare.new(node.variable.sigil, node.variable.name, node.initializer && compile(node.initializer))
    end

    def compile_if(node)
      otherwise = node.else_block && compile(node.else_block)
      Op::Conditional.new(compile(node.condition), compile(node.then_block), otherwise)
    end

    def compile_while(node) = Op::While.new(compile(node.condition), compile(node.body), node.until_loop)
    def compile_print(node) = Op::Print.new(node.handle, node.arguments && compile(node.arguments))
  end
end
