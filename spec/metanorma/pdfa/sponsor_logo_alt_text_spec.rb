# frozen_string_literal: true

require "tmpdir"
require "fileutils"
require "metanorma"
require "metanorma-pdfa"
require "metanorma/pdfa/document"

RSpec.describe "PDFA sponsor logo document attributes" do
  HEADER = <<~ADOC
    = PDFA logo test
    :docnumber: 7
    :language: en
    :mn-document-class: pdfa
    :mn-output-extensions: xml
    :local-cache-only:
    :doctype: standard
    :publisher: PDF Association
    :sponsor: Adobe
  ADOC

  def compile_model(adoc)
    Dir.mktmpdir("pdfa-logo-spec") do |dir|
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

  it "parses the alt text of a quoted sponsor logo document attribute" do
    xml = compile_model(HEADER + <<~ADOC)
      :sponsor_logo: images/adobe_logo.png["Adobe logo alt-text"]

      == Scope

      Text.
    ADOC

    expect(xml).to include(
      'src="images/adobe_logo.png" mimetype="image/png" ' \
      'alt="Adobe logo alt-text"',
    )
    expect(xml).not_to include("adobe_logo.png[")
  end

  it "keeps a bare logo path without alt text" do
    xml = compile_model(HEADER + <<~ADOC)
      :sponsor_logo: images/adobe_logo.png

      == Scope

      Text.
    ADOC

    expect(xml).to include('src="images/adobe_logo.png" mimetype="image/png"')
    expect(xml).not_to include("alt=")
  end
end
