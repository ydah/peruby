# frozen_string_literal: true

module Peruby
  # Syntax tree node types.
  module Node
    # Recursive S-expression conversion shared by all immutable nodes.
    module SExpression
      def to_sexp
        name = self.class.name.split('::').last.gsub(/([A-Z]+)([A-Z][a-z])/, '\\1_\\2')
                   .gsub(/([a-z\d])([A-Z])/, '\\1_\\2').downcase.to_sym
        values = members.reject { |member| %i[file line].include?(member) }.map { |member| sexp(public_send(member)) }
        [name, *values]
      end

      private

      def sexp(value)
        return value.to_sexp if value.respond_to?(:to_sexp)
        return value.map { |item| sexp(item) } if value.is_a?(Array)

        value
      end
    end

    def self.define(name, *members)
      const_set(name, Data.define(*members, :file, :line) { include SExpression })
    end

    define :Program, :statements
    define :Nop
    define :Literal, :value
    define :Bareword, :value
    define :Variable, :sigil, :name
    define :Unary, :operator, :expression
    define :Binary, :operator, :left, :right
    define :Ternary, :condition, :true_expression, :false_expression
    define :Assign, :operator, :left, :right
    define :List, :items
    define :Block, :statements
    define :BareBlock, :body, :label
    define :If, :condition, :then_block, :else_block
    define :While, :condition, :body, :until_loop, :continue_block, :label
    define :CFor, :initializer, :condition, :step, :body, :continue_block, :label
    define :My, :variable, :initializer
    define :State, :variable, :initializer
    define :Return, :expression
    define :SubDef, :name, :prototype, :body
    define :AnonSub, :prototype, :body
    define :ForEach, :variable, :list, :body, :continue_block, :label, :declaration
    define :LoopJump, :kind, :label
    define :ModifierCondition, :expression, :condition, :kind
    define :Package, :name
    define :PackageBlock, :name, :body
    define :Print, :handle, :arguments
    define :Call, :name, :arguments
    define :CodeCall, :receiver, :arguments
    define :Element, :container, :key, :kind, :dereference
    define :MethodCall, :receiver, :name, :arguments
    define :ArrayLiteral, :items
    define :HashLiteral, :items
    define :Match, :quote
    define :Bind, :subject, :pattern, :negated
    define :Regexp, :quote
    define :Substitute, :quote
    define :Transliterate, :quote
    define :Dereference, :kind, :name
    define :DereferenceExpr, :kind, :expression
    define :Group, :expression
    define :Our, :variable, :initializer
    define :Local, :target, :initializer
    define :Goto, :name
    define :Readline, :handle
    define :FileTest, :operator, :expression
    define :Printf, :handle, :arguments
    define :Say, :handle, :arguments
    define :Postfix, :operator, :expression
    define :Prefix, :operator, :expression
    define :ModifierFor, :expression, :list
    define :Map, :body, :list, :grep
    define :Sort, :comparator, :list, :package
    define :Use, :module_name, :imports, :disable, :package
    define :Require, :expression
    define :Eval, :body, :string
    define :Constant, :name, :value

    Bareword.define_method(:to_sexp) { [:literal, value] }
  end
end
