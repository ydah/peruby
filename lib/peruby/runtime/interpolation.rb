# frozen_string_literal: true

module Peruby
  # Expands the escape and variable forms needed by interpolating strings.
  module Interpolation
    ESCAPED_DOLLAR = "\u0000DOLLAR\u0000"
    ESCAPED_ARRAY = "\u0000ARRAY\u0000"
    ESCAPES = { 'n' => "\n", 't' => "\t", 'r' => "\r", 'f' => "\f", 'b' => "\b",
                'a' => "\a", 'e' => "\e", '\\' => '\\', '"' => '"', '$' => '$', '@' => '@' }.freeze

    module_function

    def expand(quote, env)
      raw = quote.parts.first.gsub('\\$', ESCAPED_DOLLAR).gsub('\\@', ESCAPED_ARRAY)
      text = escapes(raw)
      return text unless quote.interpolate

      text = text.gsub(variable_pattern) do
        sigil = Regexp.last_match(1) == '$' ? :scalar : :array
        name = Regexp.last_match(2) || Regexp.last_match(3)
        interpolate(env.fetch(sigil, name), sigil, env)
      end
      cases(text).gsub(ESCAPED_DOLLAR, '$').gsub(ESCAPED_ARRAY, '@')
    end

    def pattern(quote, env)
      raw = quote.parts.first.gsub('\\$', ESCAPED_DOLLAR).gsub('\\@', ESCAPED_ARRAY)
      text = raw.gsub(variable_pattern) do
        sigil = Regexp.last_match(1) == '$' ? :scalar : :array
        name = Regexp.last_match(2) || Regexp.last_match(3)
        interpolate(env.fetch(sigil, name), sigil, env)
      end
      text.gsub(ESCAPED_DOLLAR, '\\$').gsub(ESCAPED_ARRAY, '\\@')
    end

    def variable_pattern
      /([$@])(?:\{([A-Za-z_]\w*)\}|([A-Za-z_]\w*|\d+|[&`'+]))/
    end

    def escapes(text)
      text.gsub(/\\(?:x\{([0-9a-fA-F]+)\}|x([0-9a-fA-F]{1,2})|0([0-7]{0,2})|c(.)|N\{U\+([0-9a-fA-F]+)\}|(.))/) do
        escape_match(Regexp.last_match)
      end
    end

    def escape_match(match)
      return match[1].to_i(16).chr(Encoding::UTF_8) if match[1]
      return match[2].to_i(16).chr(Encoding::UTF_8) if match[2]
      return match[3].to_i(8).chr if match[3]
      return (match[4].ord & 31).chr if match[4]
      return match[5].to_i(16).chr(Encoding::UTF_8) if match[5]

      return "\\#{match[6]}" if %w[U L Q u l E].include?(match[6])

      ESCAPES.fetch(match[6], match[6])
    end

    def interpolate(value, sigil, env)
      return Conv.to_str(value.get) if sigil == :scalar

      value.cells.map { |cell| Conv.to_str(cell.get) }.join(Conv.to_str(env.fetch(:scalar, '"').get))
    end

    def cases(text)
      replacements = { 'U' => lambda(&:upcase), 'L' => lambda(&:downcase),
                       'Q' => ->(value) { Regexp.escape(value) }, 'u' => ->(value) { value.sub(/./, &:upcase) },
                       'l' => ->(value) { value.sub(/./, &:downcase) } }
      text.gsub(/\\([ULQul])(.*?)\\E/m) { replacements.fetch(Regexp.last_match(1)).call(Regexp.last_match(2)) }
    end
  end
end
