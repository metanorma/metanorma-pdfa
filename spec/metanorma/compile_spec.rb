# frozen_string_literal: true

require "spec_helper"
require "fileutils"
require "metanorma"
require "tmpdir"

RSpec.describe "PDFA compilation" do
  let(:fixture) do
    File.expand_path("../fixtures/pdfa-document.adoc", __dir__)
  end

  it "compiles a pdfa document through the standalone package" do
    Dir.mktmpdir("pdfa-compile") do |dir|
      source = File.join(dir, "document.adoc")
      FileUtils.cp(fixture, source)
      compile = Metanorma::Compile.new
      compile.compile(
        source,
        type: "pdfa",
        extension_keys: [:presentation],
        agree_to_terms: true,
        install_fonts: false,
        continue_without_fonts: true,
        output_dir: dir,
      )

      expect(compile.errors).to be_empty
      output = Dir.glob(File.join(dir, "*.presentation.xml")).first
      expect(output).not_to be_nil
      expect(File.size(output)).to be > 0
      expect(File.read(output)).to include("PDF Association")
    end
  end
end
