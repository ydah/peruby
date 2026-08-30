# frozen_string_literal: true

module Peruby
  # Perl filehandle state over a Ruby IO object.
  class IOHandle
    attr_accessor :io, :lineno, :eof_flag, :layers

    def initialize(io, layers: [])
      @io = io
      @lineno = 0
      @eof_flag = false
      @layers = layers
    end

    def read_record(separator)
      value = if separator.nil?
                @io.read
              elsif separator == ''
                @io.gets("\n\n")
              elsif separator.is_a?(Ref) && separator.target.is_a?(Scalar)
                @io.read(Conv.to_num(separator.target.get).to_i)
              else
                @io.gets(Conv.to_str(separator))
              end
      @eof_flag = value.nil?
      @lineno += 1 if value
      value
    end

    def close
      @io.close unless @io.closed?
      1
    rescue IOError, SystemCallError
      ''
    end
  end
end
