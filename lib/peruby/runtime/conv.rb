# frozen_string_literal: true

module Peruby
  # Perl scalar coercion rules used by all operators and built-ins.
  module Conv
    IV_MAX = (2**63) - 1
    IV_MIN = -(2**63)
    NUM_RE = /\A\s*([+-]?(?:(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?|Inf(?:inity)?|NaN))/i
    MAGICAL_INCREMENT = /\A[a-zA-Z]*[0-9]*\z/

    module_function

    def truthy?(value)
      if value.is_a?(Ref) && value.runtime
        found, overloaded = value.runtime.overloaded(value, 'bool')
        return truthy?(overloaded) if found
      end
      case value
      when nil then false
      when String then !value.empty? && value != '0'
      when Numeric then !value.zero?
      when Dualvar then truthy?(value.str)
      else true
      end
    end

    def to_num(value)
      case value
      when Integer, Float then value
      when Dualvar then value.num
      when Ref
        found, overloaded = value.runtime&.overloaded(value, '0+')
        found ? to_num(overloaded) : value.target.object_id
      when String then parse_num(value)
      else 0
      end
    end

    def to_str(value)
      case value
      when nil then ''
      when Float then format_float(value)
      when Dualvar then value.str
      when Ref
        found, overloaded = value.runtime&.overloaded(value, '""')
        found ? to_str(overloaded) : ref_to_str(value)
      when Glob then "*#{value.full_name}"
      else value.to_s
      end
    end

    def norm_int(number)
      return number.to_f if number.is_a?(Integer) && !number.between?(IV_MIN, IV_MAX)

      number
    end

    def increment(value)
      string = to_str(value)
      return string.succ if MAGICAL_INCREMENT.match?(string) && string.match?(/[a-zA-Z0-9]/)

      norm_int(to_num(value) + 1)
    end

    # perlop: classic bitwise operators use byte strings only when both operands are strings.
    def bitwise(operator, left, right)
      unless left.is_a?(String) && right.is_a?(String)
        return to_num(left).to_i.public_send(operator, to_num(right).to_i)
      end

      left_bytes = left.bytes
      right_bytes = right.bytes
      lengths = [left_bytes.length, right_bytes.length]
      length = operator == :& ? lengths.min : lengths.max
      Array.new(length) { |index| (left_bytes[index] || 0).public_send(operator, right_bytes[index] || 0) }.pack('C*')
    end

    def bit_not(value)
      return ~to_num(value).to_i unless value.is_a?(String)

      value.bytes.map { |byte| byte ^ 0xff }.pack('C*')
    end

    def divide(left, right)
      divisor = to_num(right)
      raise PerlError, 'Illegal division by zero' if divisor.zero?

      to_num(left).fdiv(divisor)
    end

    def modulo(left, right)
      divisor = to_num(right)
      raise PerlError, 'Illegal modulus zero' if divisor.zero?

      to_num(left) % divisor
    end

    def repeat(value, count)
      to_str(value) * [to_num(count).to_i, 0].max
    end

    def parse_num(value)
      match = NUM_RE.match(value)
      return 0 unless match

      number = match[1]
      return Float::NAN if number.casecmp('nan').zero?
      return number.start_with?('-') ? -Float::INFINITY : Float::INFINITY if number.match?(/inf/i)

      number.match?(/[.e]/i) ? number.to_f : number.to_i
    end
    private_class_method :parse_num

    def format_float(value)
      return '0' if value.zero?
      return 'NaN' if value.nan?
      return value.negative? ? '-Inf' : 'Inf' if value.infinite?

      format('%.15g', value)
    end
    private_class_method :format_float

    def ref_to_str(ref)
      return regexp_to_str(ref.target) if ref.target.is_a?(Regexp)

      prefix = ref.blessed ? "#{ref.blessed}=" : ''
      "#{prefix}#{ref.kind}(0x#{ref.target.object_id.to_s(16)})"
    end
    private_class_method :ref_to_str

    def regexp_to_str(regexp)
      flags = +''
      flags << 'i' if regexp.options.anybits?(Regexp::IGNORECASE)
      flags << 's' if regexp.options.anybits?(Regexp::MULTILINE)
      flags << 'x' if regexp.options.anybits?(Regexp::EXTENDED)
      "(?^#{flags}:#{regexp.source})"
    end
    private_class_method :regexp_to_str
  end
end
