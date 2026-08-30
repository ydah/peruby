# frozen_string_literal: true

module Peruby
  module Op
    # Regexp match, using $_ when no explicit binding subject exists.
    class Match < Base
      def initialize(quote)
        @quote = quote
        return unless quote

        source = quote.parts.first
        @regexp = RegexpCompiler.compile(source, quote.modifiers) unless source.match?(Interpolation.variable_pattern)
      end

      def run(env, context)
        match_on(env.fetch(:scalar, '_'), env, context)
      end

      def match_on(cell, env, context)
        regexp = @regexp || RegexpCompiler.compile(Interpolation.pattern(@quote, env), @quote.modifiers)
        match_regexp(regexp, cell, env, context, global: @quote.modifiers.include?('g'))
      end

      def match_regexp(regexp, cell, env, context, global: false)
        return global(regexp, cell, env, context) if global

        match = regexp.match(Conv.to_str(cell.get))
        env.runtime.match!(match, Conv.to_str(cell.get)) if match
        result(match, context)
      end

      def match_callable
        return if !@regexp || @quote.modifiers.include?('g')

        regexp = @regexp
        lambda do |value, env, context|
          subject = value
          subject = Conv.to_str(subject) unless subject.is_a?(String)
          match = regexp.match(subject)
          env.runtime.match!(match, subject) if match
          next match ? 1 : '' unless context == :list

          values = if match
                     match.captures.empty? ? [1] : match.captures
                   else
                     []
                   end
          values.map { |value| Scalar.new(value) }
        end
      end

      private

      def global(regexp, cell, env, context)
        return global_list(regexp, cell, env) if context == :list

        subject = Conv.to_str(cell.get)
        match = regexp.match(subject, cell.pos || 0)
        unless match
          cell.pos = nil
          return ''
        end
        env.runtime.match!(match, subject)
        cell.pos = next_position(match, subject)
        1
      end

      def global_list(regexp, cell, env)
        subject = Conv.to_str(cell.get)
        matches = []
        position = 0
        while (match = regexp.match(subject, position))
          env.runtime.match!(match, subject)
          values = match.captures.empty? ? [match[0]] : match.captures
          matches.concat(values.map { |value| Scalar.new(value) })
          position = next_position(match, subject)
        end
        matches
      end

      def next_position(match, subject)
        return match.end(0) unless match.begin(0) == match.end(0)

        [match.end(0) + 1, subject.length + 1].min
      end

      def result(match, context)
        return match ? 1 : '' unless context == :list
        return [] unless match

        values = match.captures.empty? ? [1] : match.captures
        values.map { |value| Scalar.new(value) }
      end
    end

    # Explicit =~ or !~ binding.
    class Bind < Base
      def initialize(subject, pattern, negated)
        @subject = subject
        @pattern = pattern
        @negated = negated
      end

      def run(env, context)
        bind(env, context) { @subject.run(env, :scalar) }
      end

      def to_callable
        subject = @subject.to_callable
        scalar_subject = @subject.scalar_callable if @subject.respond_to?(:scalar_callable)
        lvalue = @subject.lvalue_callable if @subject.respond_to?(:lvalue_callable)
        match = @pattern.match_callable if !@negated && @pattern.respond_to?(:match_callable)
        lambda do |env, context|
          value = scalar_subject ? scalar_subject.call(env) : subject.call(env, :scalar)
          cell = lvalue&.call(env)
          next match.call(cell ? cell.value : value, env, context) if match

          apply_bound(cell || Scalar.new(value), env, context)
        end
      end

      private

      def apply_bound(cell, env, context)
        result = apply(cell, env, @negated ? :scalar : context)
        return result unless @negated

        value = Conv.truthy?(result) ? '' : 1
        context == :list ? [Scalar.new(value)] : value
      end

      def bind(env, context)
        cell = begin
          @subject.lvalue(env, :scalar)
        rescue PerlError
          raise if @pattern.respond_to?(:lvalue_required?) && @pattern.lvalue_required?

          Scalar.new(yield)
        end
        result = apply(cell, env, @negated ? :scalar : context)
        return result unless @negated

        value = Conv.truthy?(result) ? '' : 1
        context == :list ? [Scalar.new(value)] : value
      end

      def apply(cell, env, context)
        return @pattern.apply_to(cell, env, context) if @pattern.respond_to?(:apply_to)
        return @pattern.match_on(cell, env, context) if @pattern.respond_to?(:match_on)

        value = @pattern.run(env, :scalar)
        regexp = value.is_a?(Ref) ? value.target : value
        raise PerlError, 'Not a Regexp reference' unless regexp.is_a?(::Regexp)

        Match.new(nil).match_regexp(regexp, cell, env, context)
      end
    end

    # Compiled qr// value.
    class RegexpLiteral < Base
      def initialize(quote)
        @quote = quote
      end

      def run(env, context)
        value = Ref.new(RegexpCompiler.compile(Interpolation.pattern(@quote, env), @quote.modifiers))
        context == :list ? [Scalar.new(value)] : value
      end

      def match_on(cell, env, context)
        Match.new(@quote).match_on(cell, env, context)
      end
    end

    # Perl s/// substitution, destructive unless /r is present.
    class Substitute < Base
      def initialize(quote)
        @quote = quote
      end

      def run(env, context)
        apply_to(env.fetch(:scalar, '_'), env, context)
      end

      def lvalue_required? = !@quote.modifiers.include?('r')

      def apply_to(cell, env, context)
        subject = Conv.to_str(cell.get)
        regexp = RegexpCompiler.compile(Interpolation.pattern(@quote, env), @quote.modifiers)
        count = 0
        replace = @quote.modifiers.include?('g') ? :gsub : :sub
        result = subject.public_send(replace, regexp) do
          count += 1
          env.runtime.match!(Regexp.last_match, subject)
          replacement(env)
        end
        value = if @quote.modifiers.include?('r')
                  result
                else
                  cell.set(result)
                  count.zero? ? '' : count
                end
        context == :list ? [Scalar.new(value)] : value
      end

      private

      def replacement(env)
        source = @quote.parts[1]
        return evaluate(source, env) if @quote.modifiers.include?('e')

        quote = Lexer::Quote.new(operator: :qq, parts: [source], modifiers: '', interpolate: true)
        Interpolation.expand(quote, env)
      end

      def evaluate(source, env)
        value = Compiler.new.compile(Parser.parse("#{source};", package: env.package)).run(env, :scalar)
        return Conv.to_str(value) unless @quote.modifiers.scan('e').length > 1

        tree = Parser.parse("#{Conv.to_str(value)};", package: env.package)
        Conv.to_str(Compiler.new.compile(tree).run(env, :scalar))
      end
    end

    # Perl tr/// and y/// character translation.
    class Transliterate < Base
      def initialize(quote)
        @quote = quote
      end

      def run(env, context)
        apply_to(env.fetch(:scalar, '_'), env, context)
      end

      def lvalue_required? = !@quote.modifiers.include?('r')

      def apply_to(cell, _env, context)
        source, replacement = @quote.parts
        subject = Conv.to_str(cell.get)
        search = @quote.modifiers.include?('c') ? "^#{source}" : source
        count = subject.count(search)
        result = translate(subject, search, replacement)
        value = @quote.modifiers.include?('r') ? result : (cell.set(result) && count)
        context == :list ? [Scalar.new(value)] : value
      end

      private

      def translate(subject, search, replacement)
        return subject if replacement.empty? && !@quote.modifiers.include?('d')
        return subject.delete(search) if replacement.empty?

        @quote.modifiers.include?('s') ? subject.tr_s(search, replacement) : subject.tr(search, replacement)
      end
    end

    # Perl split, including its special single-space pattern.
    class Split < Base
      def initialize(arguments)
        @arguments = arguments
      end

      def run(env, context)
        pattern = @arguments[0]&.run(env, :scalar) || ' '
        subject = @arguments[1]&.run(env, :scalar) || env.fetch(:scalar, '_').get
        limit = @arguments[2]&.run(env, :scalar)
        values = split(Conv.to_str(subject), pattern, limit)
        return values.length unless context == :list

        values.map { |value| Scalar.new(value) }
      end

      private

      def split(subject, pattern, limit)
        pattern = pattern.target if pattern.is_a?(Ref)
        return subject.strip.split(/\s+/, split_limit(limit)) if pattern == ' '
        return subject.split('', split_limit(limit)) if pattern == ''

        subject.split(pattern, split_limit(limit))
      end

      def split_limit(limit)
        limit.nil? ? 0 : Conv.to_num(limit).to_i
      end
    end
  end
end
