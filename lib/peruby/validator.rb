# frozen_string_literal: true

module Peruby
  # Compile-time lexical checks for the strict pragma.
  class Validator
    State = Data.define(:strict, :declared) do
      def nested = State.new(strict.dup, declared.dup)
    end

    SPECIAL = %w[_ a b ARGV ENV INC SIG].freeze

    def self.validate(node)
      new.validate(node)
    end

    def validate(node)
      visit(node, State.new(Set.new, Set.new))
      node
    end

    private

    def visit(node, state)
      return if node.nil?
      return node.each { |item| visit(item, state) } if node.is_a?(Array)
      return unless node.class.name.start_with?('Peruby::Node::')

      method = "visit_#{node.class.name.split('::').last.gsub(/([a-z\d])([A-Z])/, '\\1_\\2').downcase}"
      respond_to?(method, true) ? send(method, node, state) : visit_members(node, state)
    end

    def visit_program(node, state) = visit_sequence(node.statements, state)
    def visit_block(node, state) = visit_sequence(node.statements, state.nested)

    def visit_sequence(statements, state)
      statements.each do |statement|
        if statement.is_a?(Node::Use) && statement.module_name == 'strict'
          update_strict(statement, state)
        else
          visit(statement, state)
        end
      end
    end

    def visit_my(node, state) = visit_declaration(node, state)
    def visit_state(node, state) = visit_declaration(node, state)
    def visit_our(node, state) = visit_declaration(node, state)

    def visit_declaration(node, state)
      visit(node.initializer, state)
      variables = node.variable.is_a?(Node::List) ? node.variable.items : [node.variable]
      variables.each { |variable| state.declared << [variable.sigil, variable.name] }
    end

    def visit_variable(node, state)
      return unless state.strict.include?('vars')
      return if node.name.include?('::') || SPECIAL.include?(node.name)
      return if state.declared.include?([node.sigil, node.name])

      error(node, "Global symbol \"#{sigil(node.sigil)}#{node.name}\" requires explicit package name")
    end

    def visit_bareword(node, state)
      error(node, "Bareword \"#{node.value}\" not allowed while strict subs in use") if state.strict.include?('subs')
    end

    def visit_element(node, state)
      visit(node.container, state)
      visit(node.key, state) unless node.kind == :hash && node.key.is_a?(Node::Bareword)
    end

    def visit_members(node, state)
      node.members.reject { |member| %i[file line].include?(member) }.each do |member|
        visit(node.public_send(member), state)
      end
    end

    def update_strict(node, state)
      categories = node.imports.empty? ? %w[refs subs vars] : node.imports
      node.disable ? state.strict.subtract(categories) : state.strict.merge(categories)
    end

    def sigil(kind) = { scalar: '$', array: '@', hash: '%', code: '&', glob: '*' }.fetch(kind, '$')

    def error(node, message)
      raise CompileError, "#{message} at #{node.file} line #{node.line}."
    end
  end
end
