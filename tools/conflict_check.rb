# frozen_string_literal: true

path = ARGV.fetch(0)
text = File.read(path)
conflicts = text.scan(%r{\b(?:shift/reduce|reduce/reduce) conflicts?\b})
abort "grammar has #{conflicts.size} undocumented conflicts" unless conflicts.empty?

puts 'grammar: no conflicts'
