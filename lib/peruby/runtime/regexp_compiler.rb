# frozen_string_literal: true

module Peruby
  # Converts the Perl regexp differences that Ruby's Onigmo does not share.
  module RegexpCompiler
    module_function

    def compile(pattern, modifiers = '')
      @cache ||= {}
      @cache[[pattern, modifiers]] ||= Regexp.new(*transform(pattern, modifiers))
    rescue RegexpError => e
      raise CompileError, e.message
    end

    def transform(pattern, modifiers = '')
      raise CompileError, 'Regexp code execution is not supported' if pattern.match?(/\(\?\??\{/)

      pattern = pattern.gsub(/\(\?\^([isx]*):/) { "(?#{Regexp.last_match(1).tr('s', 'm')}:" }
      source = rewrite(pattern, multiline: modifiers.include?('m'))
      source = extended_character_classes(source) if modifiers.include?('xx')
      source = ascii_classes(source) if modifiers.include?('a')
      options = 0
      options |= Regexp::IGNORECASE if modifiers.include?('i')
      options |= Regexp::EXTENDED if modifiers.include?('x')
      options |= Regexp::MULTILINE if modifiers.include?('s')
      [source, options]
    end

    def rewrite(pattern, multiline:)
      output = +''
      character_class = false
      escaped = false
      pattern.each_char do |character|
        if escaped
          output << character
          escaped = false
        elsif character == '\\'
          output << character
          escaped = true
        elsif character == '['
          character_class = true
          output << character
        elsif character == ']' && character_class
          character_class = false
          output << character
        elsif !character_class && !multiline && character == '^'
          output << '\\A'
        elsif !character_class && !multiline && character == '$'
          output << '(?=\\n?\\z)'
        else
          output << character
        end
      end
      output.gsub('(?R)', '\\g<0>').gsub(/\(\?(\d+)\)/, '\\\\g<\\1>')
    end
    private_class_method :rewrite

    def extended_character_classes(pattern)
      pattern.gsub(/\[(?:\\.|[^\]])*\]/) do |character_class|
        character_class.gsub(/(?<!\\)\s+|(?<!\\)#.*?(?=\n|\])/, '')
      end
    end
    private_class_method :extended_character_classes

    def ascii_classes(pattern)
      pattern.gsub(/(?<!\\)((?:\\\\)*)\\([dDwWsS])/) do
        prefix = Regexp.last_match(1)
        replacement = { 'd' => '[0-9]', 'D' => '[^0-9]', 'w' => '[A-Za-z0-9_]', 'W' => '[^A-Za-z0-9_]',
                        's' => '[\\t\\n\\f\\r ]', 'S' => '[^\\t\\n\\f\\r ]' }.fetch(Regexp.last_match(2))
        prefix + replacement
      end
    end
    private_class_method :ascii_classes
  end
end
