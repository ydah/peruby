# frozen_string_literal: true

module Peruby
  # Compile-time lexical checks for the strict pragma.
  class Validator
    State = Data.define(:strict, :warnings, :declared) do
      def nested = State.new(strict.dup, warnings.dup, declared.dup)
    end

    SPECIAL = %w[_ a b ARGV ENV INC SIG].freeze

    def self.validate(node, runtime: nil, strict: Set.new, warnings: Set.new)
      new(runtime, strict, warnings).validate(node)
    end

    def initialize(runtime = nil, strict = Set.new, warnings = Set.new)
      @runtime = runtime
      @strict = strict
      @warnings = warnings
      @package_uses = Hash.new { |uses, key| uses[key] = [] }
      @loop_labels = []
    end

    def validate(node)
      visit(node, State.new(@strict.dup, @warnings.dup, {}))
      warn_once
      node
    end

    private

    def visit(node, state)
      return if node.nil?
      return node.each { |item| visit(item, state) } if node.is_a?(Array)
      return unless node.class.name.start_with?('Peruby::Node::')

      name = node.class.name.split('::').last.gsub(/([A-Z]+)([A-Z][a-z])/, '\\1_\\2')
                 .gsub(/([a-z\d])([A-Z])/, '\\1_\\2').downcase
      method = "visit_#{name}"
      respond_to?(method, true) ? send(method, node, state) : visit_members(node, state)
    end

    def visit_program(node, state) = visit_sequence(node.statements, state)
    def visit_block(node, state) = visit_sequence(node.statements, state.nested)

    def visit_sequence(statements, state)
      statements.each do |statement|
        if statement.is_a?(Node::Use) && statement.module_name == 'strict'
          update_strict(statement, state)
        elsif statement.is_a?(Node::Use) && statement.module_name == 'warnings'
          update_warnings(statement, state)
        elsif statement.is_a?(Node::Use) && statement.module_name == 'vars'
          update_vars(statement, state)
        else
          visit(statement, state)
        end
      end
    end

    def update_vars(node, state)
      return if node.disable

      sigils = { '$' => :scalar, '@' => :array, '%' => :hash }
      node.imports.each do |name|
        text = name.to_s
        sigil = sigils[text[0]]
        state.declared[[sigil, text[1..]]] = :package if sigil && text.length > 1
      end
    end

    def visit_my(node, state) = visit_declaration(node, state, :lexical)
    def visit_state(node, state) = visit_declaration(node, state, :lexical)
    def visit_our(node, state) = visit_declaration(node, state, :package)

    def visit_declaration(node, state, kind)
      visit(node.initializer, state)
      variables = node.variable.is_a?(Node::List) ? node.variable.items : [node.variable]
      variables.each do |variable|
        name = kind == :package ? variable.name.rpartition('::').last : variable.name
        state.declared[[variable.sigil, name]] = kind
        record_package_use(variable, state) if kind == :package
      end
    end

    def visit_variable(node, state)
      declaration = state.declared[[node.sigil, node.name]]
      record_package_use(node, state) if declaration == :package || (declaration.nil? && package_variable?(node))
      return unless state.strict.include?('vars')
      return if node.name.include?('::') || SPECIAL.include?(node.name) || special_variable?(node)
      return if declaration

      error(node, "Global symbol \"#{sigil(node.sigil)}#{node.name}\" requires explicit package name")
    end

    def visit_bareword(node, state)
      error(node, "Bareword \"#{node.value}\" not allowed while strict subs in use") if state.strict.include?('subs')
    end

    def visit_literal(node, state)
      value = node.value
      source = value.body if value.is_a?(Lexer::Heredoc) && value.interpolate
      source = value.parts.first if value.is_a?(Lexer::Quote) && value.interpolate
      return unless source

      name = Interpolation::NAME.source
      source.scan(/(?<!\\)([$@])(?:\{(#{name})\}|(#{name}))/) do |sigil, braced, plain|
        kind = sigil == '$' ? :scalar : :array
        visit_variable(Node::Variable.new(kind, braced || plain, node.file, node.line), state)
      end
      source.scan(/(?<!\\)\$#(#{name})/) do |match|
        visit_variable(Node::Variable.new(:array, match.first, node.file, node.line), state)
      end
    end

    def visit_while(node, state)
      visit(node.condition, state)
      visit_loop(node.label) do
        visit(node.body, state)
        visit(node.continue_block, state)
      end
    end

    def visit_bare_block(node, state)
      visit_loop(node.label) { visit(node.body, state) }
    end

    def visit_c_for(node, state)
      loop_state = state.nested
      visit(node.initializer, loop_state)
      visit(node.condition, loop_state)
      visit_loop(node.label) do
        visit(node.body, loop_state)
        visit(node.continue_block, loop_state)
        visit(node.step, loop_state)
      end
    end

    def visit_for_each(node, state)
      visit(node.list, state)
      loop_state = state.nested
      if node.declaration
        loop_state.declared[[node.variable.sigil, node.variable.name]] = :lexical
      else
        visit(node.variable, state)
      end
      visit_loop(node.label) do
        visit(node.body, loop_state)
        visit(node.continue_block, loop_state)
      end
    end

    def visit_modifier_condition(node, state)
      visit(node.condition, state)
      if %i[while until].include?(node.kind)
        visit_loop(nil) { visit(node.expression, state) }
      else
        visit(node.expression, state)
      end
    end

    def visit_modifier_for(node, state)
      visit(node.list, state)
      visit_loop(nil) { visit(node.expression, state) }
    end

    def visit_loop_jump(node, _state)
      valid = node.label ? @loop_labels.include?(node.label) : !@loop_labels.empty?
      return if valid

      message = if node.label
                  %(Label not found for "#{node.kind} #{node.label}")
                else
                  %(Can't "#{node.kind}" outside a loop block)
                end
      error(node, message)
    end

    def visit_element(node, state)
      container = node.container
      if container.is_a?(Node::Variable) && container.sigil != node.kind
        container = Node::Variable.new(node.kind, container.name, container.file, container.line)
      end
      visit(container, state)
      visit(node.key, state) unless node.kind == :hash && node.key.is_a?(Node::Bareword)
    end

    def visit_members(node, state)
      node.members.reject { |member| %i[file line].include?(member) }.each do |member|
        visit(node.public_send(member), state)
      end
    end

    def visit_loop(label)
      @loop_labels << label
      yield
    ensure
      @loop_labels.pop
    end

    def update_strict(node, state)
      categories = node.imports.empty? ? %w[refs subs vars] : node.imports
      node.disable ? state.strict.subtract(categories) : state.strict.merge(categories)
    end

    def update_warnings(node, state)
      categories = node.imports.empty? ? %w[uninitialized numeric once redefine] : node.imports
      node.disable ? state.warnings.subtract(categories) : state.warnings.merge(categories)
    end

    def package_variable?(node)
      !SPECIAL.include?(node.name) && !special_variable?(node)
    end

    def special_variable?(node) = node.name.match?(/\A(?:\d+|\W|\^.)\z/)

    def record_package_use(node, state)
      @package_uses[[node.sigil, node.name]] << [node, state.warnings.include?('once')]
    end

    def warn_once
      @package_uses.each do |(_sigil, name), uses|
        next unless uses.one? && uses.first.last && @runtime

        node = uses.first.first
        symbol = name.include?('::') ? name : "main::#{name}"
        @runtime.emit_warning(%(Name "#{symbol}" used only once: possible typo), file: node.file, line: node.line)
      end
    end

    def sigil(kind) = { scalar: '$', array: '@', hash: '%', code: '&', glob: '*' }.fetch(kind, '$')

    def error(node, message)
      raise CompileError, "#{message} at #{node.file} line #{node.line}."
    end
  end
end
