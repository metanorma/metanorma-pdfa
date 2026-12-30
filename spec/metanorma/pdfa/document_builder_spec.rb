# frozen_string_literal: true

require "tmpdir"
require "fileutils"
require "metanorma"
require "metanorma-pdfa"
require "metanorma/pdfa/document"

RSpec.describe Metanorma::Pdfa::Document::Builder do
  HEADER = <<~ADOC
    = PDFA inline test
    :docnumber: 7
    :language: en
    :mn-document-class: pdfa
    :mn-output-extensions: xml
    :local-cache-only:
    :doctype: standard
  ADOC

  def compile_model(adoc)
    Dir.mktmpdir("pdfa-model-spec") do |dir|
      source = File.join(dir, "document.adoc")
      File.write(source, adoc)
      out = File.join(dir, "out")
      FileUtils.mkdir_p(out)
      compiler = Metanorma::Compile.new
      compiler.compile(source, type: :pdfa, extension_keys: [:xml],
                               output_dir: out, agree_to_terms: true,
                               install_fonts: false, novalid: true,
                               base_dir: dir, frontend: :model)
      expect(compiler.errors).to eq([])
      File.read(File.join(out, "document.xml"), encoding: "UTF-8")
    end
  end

  it "carries the lang: macro as a language-tagged span" do
    xml = compile_model(HEADER + <<~ADOC)

      == Scope

      CIE is the lang:fr[Commission Internationale de l'Éclairage] in French.
    ADOC

    expect(xml).to include(
      "<span lang=\"fr\">Commission Internationale de l’Éclairage</span>",
    )
    expect(xml).not_to include("lang:fr[")
  end
end
