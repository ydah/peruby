# frozen_string_literal: true

module Peruby
  # Perl-compatible formatting facade with version-vector support.
  module Sprintf
    CONVERSION = /%(?:(\d+)\$)?([-+ 0#]*)(\*|\d+)?(?:\.(\*|\d+))?(v[diuoxXbB]?|[sdiuoxXbBeEfgGc%n])/

    module_function

    # rubocop:disable-next Metrics/AbcSize
    def format(template, values)
      index = 0
      template.gsub(CONVERSION) do |directive|
        match = Regexp.last_match
        conversion = match[5]
        raise PerlError, '%n is not supported' if conversion == 'n'
        next '%' if conversion == '%'

        resolved = directive.dup
        if match[3] == '*'
          resolved.sub!('*', Conv.to_num(values[index]).to_i.to_s)
          index += 1
        end
        if match[4] == '*'
          resolved.sub!('*', Conv.to_num(values[index]).to_i.to_s)
          index += 1
        end
        position = match[1] ? match[1].to_i - 1 : index
        index += 1 unless match[1]
        value = values.fetch(position, nil)
        conversion.start_with?('v') ? version(value, conversion[1] || 'd') : ruby_format(resolved, value)
      end
    end

    def version(value, conversion)
      Conv.to_str(value).codepoints.map { |point| Kernel.format("%#{conversion}", point) }.join('.')
    end

    def ruby_format(directive, value)
      conversion = directive[-1]
      coerced = if conversion == 's'
                  Conv.to_str(value)
                elsif conversion.match?(/[eEfgG]/)
                  Conv.to_num(value).to_f
                else
                  integer = Conv.to_num(value).to_i
                  conversion.match?(/[uoxXbB]/) ? integer & ((1 << 64) - 1) : integer
                end
      Kernel.format(directive.sub(/%\d+\$/, '%'), coerced)
    rescue ArgumentError, TypeError
      ''
    end
  end
end
