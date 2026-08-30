# frozen_string_literal: true

module Peruby
  # Expands the escape and variable forms needed by interpolating strings.
  module Interpolation
    ESCAPES = { 'n' => "\n", 't' => "\t", 'r' => "\r", 'f' => "\f", 'b' => "\b",
                'a' => "\a", 'e' => "\e", '\\' => '\\', '"' => '"', '$' => '$', '@' => '@' }.freeze

    module_function

    def expand(quote, env)
      text = escapes(quote.parts.first)
      return text unless quote.interpolate

      text.gsub(/([$@])(?:\{([A-Za-z_]\w*)\}|([A-Za-z_]\w*))/) do
        sigil = Regexp.last_match(1) == '$' ? :scalar : :array
        name = Regexp.last_match(2) || Regexp.last_match(3)
        interpolate(env.fetch(sigil, name), sigil, env)
      end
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

      ESCAPES.fetch(match[6], match[6])
    end

    def interpolate(value, sigil, env)
      return Conv.to_str(value.get) if sigil == :scalar

      value.cells.map { |cell| Conv.to_str(cell.get) }.join(Conv.to_str(env.fetch(:scalar, '"').get))
    end
  end
end
