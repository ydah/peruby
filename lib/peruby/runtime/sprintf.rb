# frozen_string_literal: true

module Peruby
  # Perl-compatible formatting facade with version-vector support.
  module Sprintf
    CONVERSION = /%(?:(\d+)\$)?([-+ 0#]*)(\*|\d+)?(?:\.(\*|\d+))?([sdioxXbBeEfgGc%vn])/

    module_function

    def format(template, values)
      index = 0
      template.gsub(CONVERSION) do |directive|
        match = Regexp.last_match
        conversion = match[5]
        raise PerlError, '%n is not supported' if conversion == 'n'
        next '%' if conversion == '%'

        position = match[1] ? match[1].to_i - 1 : index
        index += 1 unless match[1]
        value = values.fetch(position, nil)
        conversion == 'v' ? version(value) : ruby_format(directive, value)
      end
    end

    def version(value)
      Conv.to_str(value).codepoints.join('.')
    end

    def ruby_format(directive, value)
      conversion = directive[-1]
      coerced = if conversion == 's'
                  Conv.to_str(value)
                elsif conversion.match?(/[eEfgG]/)
                  Conv.to_num(value).to_f
                else
                  Conv.to_num(value).to_i
                end
      Kernel.format(directive.sub(/%\d+\$/, '%'), coerced)
    rescue ArgumentError, TypeError
      ''
    end
  end
end
