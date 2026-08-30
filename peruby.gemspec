# frozen_string_literal: true

require_relative 'lib/peruby/version'

Gem::Specification.new do |spec|
  spec.name = 'peruby'
  spec.version = Peruby::VERSION
  spec.authors = ['Yudai Takada']
  spec.email = ['t.yudai92@gmail.com']

  spec.summary = 'A Perl 5 interpreter written in pure Ruby'
  spec.description = 'Peruby runs a practical subset of Perl 5 without native extensions.'
  spec.homepage = 'https://github.com/ydah/peruby'
  spec.license = 'MIT'
  spec.required_ruby_version = '>= 3.2.0'
  spec.metadata['homepage_uri'] = spec.homepage
  spec.metadata['source_code_uri'] = spec.homepage
  spec.metadata['rubygems_mfa_required'] = 'true'

  gemspec = File.basename(__FILE__)
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |f|
      (f == gemspec) ||
        f.start_with?(*%w[Gemfile .gitignore .rspec spec/ test/ bench/ tools/ .github/])
    end
  end
  spec.bindir = 'bin'
  spec.executables = ['peruby']
  spec.require_paths = ['lib']

  spec.add_dependency 'racc', '>= 1.7'
end
