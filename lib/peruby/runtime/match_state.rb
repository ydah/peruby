# frozen_string_literal: true

module Peruby
  # Dynamic values exposed by Perl's most recent successful regexp match.
  class MatchState
    attr_reader :md, :subject

    def initialize(match_data = nil, subject = '')
      @md = match_data
      @subject = subject
    end

    def fetch(sigil, name)
      return nil unless @md
      return scalar(name) if sigil == :scalar && name.match?(/\A(?:\d+|[&`'+])\z/)
      return offsets(name) if sigil == :array && %w[- +].include?(name)
      return named(name) if sigil == :hash && %w[- +].include?(name)

      nil
    end

    private

    def scalar(name)
      value = case name
              when '&' then @md&.[](0)
              when '`' then @md && @subject[0...@md.begin(0)]
              when "'" then @md && @subject[@md.end(0)..]
              when '+' then last_capture
              else @md&.[](name.to_i)
              end
      Scalar.new(value)
    end

    def last_capture
      @md && @md.captures.reverse.find { |capture| !capture.nil? }
    end

    def offsets(name)
      positions = return_positions(name == '-' ? :begin : :end)
      PerlArray.new(positions.map { |position| Scalar.new(position) })
    end

    def return_positions(method)
      return [] unless @md

      (0...@md.length).map { |index| @md.public_send(method, index) || -1 }
    end

    def named(name)
      hash = PerlHash.new
      return hash unless @md

      @md.names.each do |key|
        captures = @md.regexp.named_captures.fetch(key).map { |index| @md[index] }
        values = name == '+' ? [captures.reverse.find { |value| !value.nil? }] : captures.compact
        hash.slot(key).set(name == '+' ? values.first : PerlArray.new(values.map { |value| Scalar.new(value) }))
      end
      hash
    end
  end
end
