# frozen_string_literal: true

lib = File.expand_path("lib", __dir__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)
require "metanorma/pdfa/version"

Gem::Specification.new do |spec|
  spec.name          = "metanorma-pdfa"
  spec.version       = Metanorma::Pdfa::VERSION
  spec.authors       = ["Ribose Inc."]
  spec.email         = ["open.source@ribose.com"]

  spec.summary       = "Metanorma flavor for PDF Association documents"
  spec.description   = <<~DESCRIPTION
    metanorma-pdfa provides the PDF Association document class for
    Metanorma: a data-only taste configuration on the Ribose base flavor,
    with the PDFA stylesheet, theme and site profiles, templates, i18n and
    brand assets.
  DESCRIPTION

  spec.homepage      = "https://github.com/metanorma/metanorma-pdfa"
  spec.license       = "BSD-2-Clause"

  spec.files         = Dir.chdir(File.expand_path(__dir__)) do
    Dir["data/**/*", "lib/**/*", "README*", "LICENSE*"]
  end
  spec.require_paths = ["lib"]
  spec.required_ruby_version = Gem::Requirement.new(">= 3.3.0")

  spec.add_dependency "metanorma", "~> 3.5.54"
  spec.add_dependency "metanorma-document", "~> 0.5.34"
  spec.add_dependency "metanorma-ribose", "~> 2.9.8"
  spec.add_dependency "metanorma-taste", "~> 1.1.43"

  spec.add_development_dependency "kaleidl", "~> 0.1"
  spec.add_development_dependency "rake", "~> 13.0"
  spec.add_development_dependency "rspec", "~> 3.6"
end
