# frozen_string_literal: true

require_relative 'op/literal'
require_relative 'op/variable'
require_relative 'op/expression'
require_relative 'op/assign'
require_relative 'op/control'
require_relative 'op/list'
require_relative 'op/io'
require_relative 'op/call'
require_relative 'op/loop'
require_relative 'op/element'
require_relative 'op/regexp'
require_relative 'op/builtin'

module Peruby
  # Converts immutable syntax nodes into executable operation trees.
  class Compiler
    def initialize(predeclared: nil)
      @predeclared = predeclared
    end

    def compile(node)
      name = node.class.name.split('::').last.gsub(/([A-Z]+)([A-Z][a-z])/, '\\1_\\2')
                 .gsub(/([a-z\d])([A-Z])/, '\\1_\\2').downcase
      method = "compile_#{name}"
      raise CompileError, "Unsupported syntax node #{node.class}" unless respond_to?(method, true)

      send(method, node)
    end

    private

    def compile_program(node) = Op::Sequence.new(node.statements.map { |item| compile(item) })
    def compile_block(node) = Op::Sequence.new(node.statements.map { |item| compile(item) }, scoped: true)
    def compile_bare_block(node) = Op::BareBlock.new(compile(node.body), node.label)
    def compile_nop(_node) = Op::Literal.new(nil)
    def compile_literal(node) = Op::Literal.new(node.value)
    def compile_bareword(node) = Op::Literal.new(node.value)
    def compile_variable(node) = Op::Variable.new(node.sigil, node.name)

    def compile_dereference(node)
      operation = raw_dereference(node)
      node.kind == :code ? Op::CodeCall.new(operation, Op::List.new([]), inherit: true) : operation
    end

    def compile_dereference_expr(node) = Op::DereferenceExpression.new(node.kind, compile(node.expression))
    def compile_group(node) = Op::Group.new(compile(node.expression))

    def compile_unary(node)
      expression = if node.operator == :reference && node.expression.is_a?(Node::Dereference)
                     raw_dereference(node.expression)
                   else
                     compile(node.expression)
                   end
      Op::Unary.new(node.operator, expression)
    end

    def compile_binary(node) = Op::Binary.new(node.operator, compile(node.left), compile(node.right))

    def compile_ternary(node)
      Op::Ternary.new(compile(node.condition), compile(node.true_expression), compile(node.false_expression))
    end

    def compile_assign(node) = Op::Assign.new(node.operator, compile(node.left), compile(node.right))
    def compile_list(node) = Op::List.new(node.items.map { |item| compile(item) })
    def compile_array_literal(node) = Op::ArrayLiteral.new(node.items.map { |item| compile(item) })
    def compile_hash_literal(node) = Op::HashLiteral.new(node.items.map { |item| compile(item) })
    def compile_match(node) = Op::Match.new(node.quote)
    def compile_regexp(node) = Op::RegexpLiteral.new(node.quote)
    def compile_bind(node) = Op::Bind.new(compile(node.subject), compile(node.pattern), node.negated)
    def compile_substitute(node) = Op::Substitute.new(node.quote)
    def compile_transliterate(node) = Op::Transliterate.new(node.quote)
    def compile_readline(node) = Op::Readline.new(node.handle)
    def compile_file_test(node) = Op::FileTest.new(node.operator, compile(node.expression))
    def compile_postfix(node) = Op::Postfix.new(node.operator, compile(node.expression))
    def compile_prefix(node) = Op::Prefix.new(node.operator, compile(node.expression))
    def compile_modifier_for(node) = Op::ModifierFor.new(compile(node.expression), compile(node.list))
    def compile_loop_jump(node) = Op::LoopJump.new(node.kind, node.label)
    def compile_package(node) = Op::PackageSwitch.new(node.name)
    def compile_package_block(node) = Op::PackageBlock.new(node.name, compile(node.body))

    def compile_modifier_condition(node)
      condition = compile(node.condition)
      expression = compile(node.expression)
      return Op::Conditional.new(condition, expression, nil) if node.kind == :if
      return Op::Conditional.new(Op::Unary.new(:not, condition), expression, nil) if node.kind == :unless

      Op::While.new(condition, expression, node.kind == :until, nil, nil)
    end

    def compile_map(node) = Op::Map.new(compile(node.body), compile(node.list), node.grep)

    def compile_sort(node)
      comparator = node.comparator && compile_sort_comparator(node.comparator)
      Op::Sort.new(comparator, compile(node.list), node.package)
    end

    def compile_use(node) = Op::Use.new(node.module_name, node.imports, node.disable, node.package)
    def compile_require(node) = Op::Require.new(compile(node.expression))
    def compile_eval(node) = Op::Eval.new(compile(node.body), node.string, file: node.file)
    def compile_constant(node) = Op::ConstantDef.new(node.name, compile(node.value))

    def compile_my(node)
      initializer = node.initializer && compile(node.initializer)
      values = @predeclared&.[](node)
      if node.variable.is_a?(Node::Variable)
        return Op::Declare.new(node.variable.sigil, node.variable.name, initializer, values&.first)
      end

      variables = node.variable.items.map { |item| [item.sigil, item.name] }
      Op::DeclareList.new(variables, initializer, values)
    end

    def compile_state(node)
      raise CompileError, 'state list declarations are not supported' unless node.variable.is_a?(Node::Variable)

      value = @predeclared&.[](node)&.first
      Op::State.new(node.variable.sigil, node.variable.name, node.initializer && compile(node.initializer), value)
    end

    def compile_our(node)
      initializer = node.initializer && compile(node.initializer)
      Op::GlobalDeclare.new(node.variable.sigil, node.variable.name, initializer)
    end

    def compile_local(node)
      target = compile(node.target)
      assignment = node.initializer && Op::Assign.new(:'=', target, compile(node.initializer))
      Op::Local.new(target, assignment)
    end

    def compile_if(node)
      otherwise = node.else_block && compile(node.else_block)
      Op::Conditional.new(compile(node.condition), compile(node.then_block), otherwise)
    end

    def compile_while(node)
      condition = compile(node.condition)
      condition = Op::ReadlineCondition.new(condition) if node.condition.is_a?(Node::Readline)
      continuation = node.continue_block && compile(node.continue_block)
      Op::While.new(condition, compile(node.body), node.until_loop, continuation, node.label)
    end

    def compile_c_for(node)
      Op::CFor.new(node.initializer && compile(node.initializer), node.condition && compile(node.condition),
                   node.step && compile(node.step), compile(node.body),
                   node.continue_block && compile(node.continue_block), node.label)
    end

    def compile_print(node) = Op::Print.new(node.handle, node.arguments && compile(node.arguments))
    def compile_printf(node) = Op::Printf.new(node.handle, node.arguments && compile(node.arguments))
    def compile_say(node) = Op::Say.new(node.handle, node.arguments && compile(node.arguments))
    def compile_sub_def(node) = Op::SubDef.new(node.name, node.prototype, compile_sub_body(node.body))
    def compile_anon_sub(node) = Op::AnonSub.new(node.prototype, compile_sub_body(node.body))

    def compile_sub_body(block)
      Op::Sequence.new(block.statements.map { |statement| compile(statement) })
    end

    # rubocop:disable-next Metrics/AbcSize
    def compile_call(node)
      return compile_split(node) if node.name == 'split'
      return Op::RefKind.new(compile(node.arguments.first)) if node.name == 'ref'
      if node.name == 'push'
        return Op::Push.new(compile(node.arguments.first), node.arguments.drop(1).map { |item| compile(item) })
      end
      return Op::Exists.new(compile(node.arguments.first)) if node.name == 'exists'
      return Op::Delete.new(compile(node.arguments.first)) if node.name == 'delete'
      return Op::Bless.new(node.arguments.map { |item| compile(item) }) if node.name == 'bless'
      return Op::Undef.new(compile(node.arguments.first)) if node.name == 'undef'

      builtin_name = node.name.rpartition('::').last
      builtin_module = node.name.rpartition('::').first
      core_builtin = builtin_module.empty? || ModuleLoader::INTERNAL_MODULES.include?(builtin_module)
      if core_builtin && Op::Builtin.supports?(builtin_name)
        arguments = node.arguments.map { |item| compile(item) }
        return Op::Builtin.new(builtin_name, arguments, file: node.file, line: node.line)
      end

      Op::Call.new(node.name, Op::List.new(node.arguments.map { |item| compile(item) }))
    end

    def compile_split(node)
      arguments = node.arguments.map do |item|
        item.is_a?(Node::Match) ? Op::RegexpLiteral.new(item.quote) : compile(item)
      end
      Op::Split.new(arguments)
    end

    def compile_code_call(node)
      Op::CodeCall.new(compile(node.receiver), Op::List.new(node.arguments.map { |item| compile(item) }))
    end

    def compile_method_call(node)
      name = node.name.is_a?(Node::Variable) ? compile(node.name) : node.name
      arguments = Op::List.new(node.arguments.map { |item| compile(item) })
      Op::MethodCall.new(compile(node.receiver), name, arguments)
    end

    def compile_return(node) = Op::Return.new(node.expression && compile(node.expression))
    def compile_goto(node) = Op::Goto.new(node.name)

    def compile_for_each(node)
      continuation = node.continue_block && compile(node.continue_block)
      Op::ForEach.new(node.variable.sigil, node.variable.name, compile(node.list), compile(node.body), continuation,
                      node.label)
    end

    def compile_element(node)
      slice = (node.container.respond_to?(:sigil) && node.container.sigil != :scalar) ||
              ([Node::Dereference, Node::DereferenceExpr].any? { |type| node.container.is_a?(type) } &&
                %i[array hash].include?(node.container.kind))
      key_value = node.container.respond_to?(:sigil) && node.container.sigil == :hash
      Op::Element.new(compile(node.container), compile(node.key), node.kind, node.dereference, slice:, key_value:)
    end

    def raw_dereference(node) = Op::Dereference.new(node.kind, node.name)

    def compile_sort_comparator(comparator)
      comparator.is_a?(String) ? comparator : compile(comparator)
    end
  end
end
