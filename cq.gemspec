# frozen_string_literal: true

require_relative "lib/cq/version"

Gem::Specification.new do |spec|
  spec.name = "cq"
  spec.version = Cq::VERSION
  spec.authors = ["Yuya.Nishida."]
  spec.email = ["yuya@j96.org"]

  spec.summary = "Conversation query: list, show and search conversation histories of Claude Code"
  spec.description =
    "cq lists, shows and searches conversation histories of Claude Code across projects. " \
    "It shows a session in Markdown and searches utterances with a regular expression."
  spec.homepage = "https://github.com/nishidayuya/cq"
  spec.required_ruby_version = ">= 3.2.0"
  spec.metadata["allowed_push_host"] = "Set to your gem server 'https://example.com'"
  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "https://github.com/nishidayuya/cq"
  spec.metadata["rubygems_mfa_required"] = "true"

  # Specify which files should be added to the gem when it is released.
  # The `git ls-files -z` loads the files in the RubyGem that have been added into git.
  gemspec = File.basename(__FILE__)
  spec.files =
    IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) { |ls|
      ls.readlines("\x0", chomp: true).reject do |f|
        (f == gemspec) ||
          f.start_with?(*%w[bin/ Gemfile .gitignore test/ .github/ .rubocop.yml])
      end
    }
  spec.bindir = "exe"
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  # Uncomment to register a new dependency of your gem
  # spec.add_dependency "example-gem", "~> 1.0"

  # For more information and examples about making a new gem, check out our
  # guide at: https://bundler.io/guides/creating_gem.html
end
