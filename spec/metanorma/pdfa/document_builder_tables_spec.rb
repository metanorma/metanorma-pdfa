# frozen_string_literal: true

require "tmpdir"
require "fileutils"
require "metanorma"
require "metanorma-pdfa"
require "metanorma/pdfa/document"

RSpec.describe Metanorma::Pdfa::Document::Builder do
  HEADER = <<~ADOC
    = PDFA table test
    :docnumber: 7
    :language: en
    :mn-document-class: pdfa
    :mn-output-extensions: xml
    :local-cache-only:
    :doctype: standard
    :xrefstyle: full
    :index-terms: true
  ADOC

  def compile_model(adoc, files: {})
    Dir.mktmpdir("pdfa-table-spec") do |dir|
      files.each do |name, body|
        path = File.join(dir, name)
        FileUtils.mkdir_p(File.dirname(path))
        File.write(path, body)
      end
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

  it "applies the AsciiDoc column specifications to table cells and " \
     "the document xrefstyle to cross-references" do
    adoc = HEADER + <<~ADOC

      [[scope]]
      == Scope

      See <<details>>.

      [cols="~,a",options="header"]
      |===
      | Name | Description
      | Plain | *Marked* cell
      |===

      [cols=">,^"]
      |===
      | Right | Center
      | r2 | c2
      |===

      [[details]]
      == Details

      Body.

      See term:[Abstract Syntax Notation One].

      == Terms and definitions

      === Terms and definitions

      ==== Abstract Syntax Notation One

      preferred:[ASN.1]

      alt:[ASN1]

      International Standard for representing data types.

      === Abbreviated terms

      [glossary]
      ASN.1:: Abstract Syntax Notation One
    ADOC
    xml = compile_model(adoc)

    # The document xrefstyle reaches the source cross-references.
    expect(xml).to match(
      %r{<xref [^>]*target="details"[^>]*style="full"},
    )

    # A term reference before the terms section resolves to the term's
    # designation.
    expect(xml).to match(
      %r{<concept>.*<refterm>Abstract Syntax Notation One</refterm>.*<xref target="term-Abstract-Syntax-Notation-One"}m,
    )

    # With `:index-terms: true` a term's designation is its own index term.
    expect(xml).to match(
      Regexp.new("<name>Abstract Syntax Notation One<index>\\s*" \
                 "<primary>Abstract Syntax Notation One</primary>\\s*" \
                 "</index></name>"),
    )
    # A `preferred:` designation is a further preferred designation with
    # its index term; an `alt:` designation is an admitted designation
    # without one.
    expect(xml).to match(
      Regexp.new("<preferred>\\s*<expression>\\s*<name>ASN\\.1<index>\\s*" \
                 "<primary>ASN\\.1</primary>\\s*</index></name>\\s*" \
                 "</expression>\\s*</preferred>"),
    )
    expect(xml).to match(
      Regexp.new("<admitted>\\s*<expression>\\s*<name>ASN1</name>\\s*" \
                 "</expression>\\s*</admitted>"),
    )
    # A glossary entry's term carries its index term.
    expect(xml).to match(
      %r{<dt [^>]*anchor="symbol-ASN\.1"[^>]*>.*?<index>\s*<primary>ASN\.1</primary>\s*</index>.*?</dt>}m,
    )

    # Header cells stay inline; the plain column cell stays inline; the
    # AsciiDoc column cell wraps its inline content in a paragraph.
    expect(xml).to match(%r{<th [^>]*>Name</th>})
    expect(xml).to match(%r{<td [^>]*>Plain</td>})
    expect(xml).to match(
      %r{<td [^>]*>\s*<p [^>]*><strong>Marked</strong> cell</p>\s*</td>},
    )

    # Column alignment tokens align the plain cells.
    expect(xml).to match(%r{<td [^>]*align="right"[^>]*>Right</td>})
    expect(xml).to match(%r{<td [^>]*align="center"[^>]*>Center</td>})
  end

  it "parses a multi-block AsciiDoc table cell into its blocks" do
    adoc = HEADER + <<~ADOC

      == Scope

      [cols="1a,2a"]
      |===
      | Name | Notes
      | Plain | First paragraph.

      Second paragraph.

      . one
      . two
      |===
    ADOC
    xml = compile_model(adoc)

    expect(xml).to match(
      %r{<td [^>]*>\s*<p [^>]*>First paragraph\.</p>\s*<p [^>]*>Second paragraph\.</p>}m,
    )
    expect(xml).to match(
      %r{<ol\b[^>]*>\s*<li\b[^>]*>\s*<p\b[^>]*>one</p>\s*</li>\s*<li\b[^>]*>\s*<p\b[^>]*>two</p>}m,
    )
  end

  it "resolves an inline table-cell image like a block image and omits " \
     "an empty ordered-list class" do
    adoc = HEADER.sub(":xrefstyle: full",
                      ":xrefstyle: full\n:imagesdir: images") + <<~ADOC

      == Scope

      [cols="1a"]
      |===
      | image:pic.svg["A picture"]
      |===

      [arabic]
      . One
    ADOC
    xml = compile_model(
      adoc, files: { "images/pic.svg" => "<svg/>" },
    )

    image = xml[/<image [^>]*src="images\/pic\.svg"[^>]*>/]
    expect(image).not_to be_nil
    expect(image).to match(/id="_[0-9a-f-]{36}"/)
    expect(image).to include('mimetype="image/svg+xml"')
    expect(image).to include('height="auto"')
    expect(image).to include('width="auto"')
    expect(image).to include('filename="images/pic.svg"')
    expect(image).to include('alt="A picture"')
    expect(xml).not_to include('class=""')
  end
end
