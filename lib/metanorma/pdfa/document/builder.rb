# frozen_string_literal: true

require "metanorma/ribose/document"

module Metanorma
  module Pdfa
    module Document
      # The PDFA document builder: Ribose's builder, with the `lang:code[text]`
      # inline macro carried as a language-tagged span and the AsciiDoc
      # column specifications applied to the table cells.
      class Builder < ::Metanorma::Ribose::Document::Builder
        CORE = ::Ceradoc::CoreModel

        # The cell style an AsciiDoc column specification names: a column
        # of AsciiDoc cells (`a`), literal, verse, or header cells.
        COLUMN_CELL_STYLES = {
          "a" => "asciidoc", "l" => "literal", "v" => "verse", "h" => "h",
        }.freeze

        COLUMN_ALIGNMENTS = {
          "<" => "left", "^" => "center", ">" => "right",
        }.freeze

        COLUMN_VERTICAL_ALIGNMENTS = {
          "<" => "top", "^" => "middle", ">" => "bottom",
        }.freeze

        # A `<span>` carrying the language of a `lang:code[text]` macro; the
        # shared span model has no lang attribute.
        class LangSpan < ::Metanorma::Document::Components::Inline::SpanElement
          attribute :lang, :string

          xml do
            element "span"
            mixed_content
            map_attribute "class", to: :class_attr
            map_attribute "style", to: :style
            map_attribute "custom-charset", to: :custom_charset
            map_attribute "anchor", to: :anchor
            map_attribute "lang", to: :lang
            map_content to: :text
            ::Metanorma::Document::Components::Inline::Vocabulary::VocabularyXmlMapping
              .apply_inline_mappings(self)
          end
        end

        private

        # Term designations resolve document-wide: a term reference before
        # the terms section (the introduction cites terms defined later)
        # must find the term's designation, so the terms are registered
        # before the body builds.
        def build_body(root, body)
          logical_tree(body).each do |entry|
            next unless entry.is_a?(Logical)

            style = attribute_value(entry.node, "style")
            type = clause_type(entry.node)
            register_terms(entry) if type&.type == "terms" || style == "glossary"
          end
          super
        end

        # The AsciiDoc column specifications (`[cols="~,a"]`, `^`, `.>`)
        # give the column's cells their style and alignments when the cells
        # carry no specifier of their own.
        def table(node, path)
          apply_column_specs(node)
          super
        end

        def apply_column_specs(node)
          specs = Array(node.cols).map(&:to_s)
          Array(node.rows).each do |row|
            column = 0
            Array(row.cells).each do |cell|
              apply_column_spec(cell, specs[column].to_s)
              column += cell.colspan.to_i.positive? ? cell.colspan.to_i : 1
            end
          end
        end

        def apply_column_spec(cell, spec)
          return if spec.empty?

          style = COLUMN_CELL_STYLES[spec[/([a-z])\z/, 1]]
          cell.style = style if style && cell.style.to_s.empty?
          alignment = COLUMN_ALIGNMENTS[
            spec.sub(/\A\.[<^>]/, "")[/[<>^]/]
          ]
          cell.alignment ||= alignment if alignment
          vertical = COLUMN_VERTICAL_ALIGNMENTS[spec[/\A\.([<^>])/, 1]]
          cell.vertical_alignment ||= vertical if vertical
        end

        # An AsciiDoc cell's content is a paragraph (blocks when it holds
        # any); the other cells carry their inline content directly, as the
        # legacy front end renders them.
        def table_cell_content(td, cell, path, header: false)
          style = cell.style.to_s
          children = Array(cell.children)
          unless CELL_BLOCK_STYLES.include?(style)
            return inline_content(td, cell, path)
          end
          if !header && (blocks = parsed_cell_blocks(cell))
            blocks.each_with_index do |child, index|
              block(td, child, "#{path}/blocks/#{index}")
            end
            return
          end
          if header || children.any? { |child| !inline_child?(child) }
            return super
          end

          append(td, "p",
                 paragraph(cell, "#{path}/p", authored: false,
                                 children: children))
        end

        # The source front end carries a multi-block AsciiDoc cell as one
        # text run (with its blank lines and block markup); the run is
        # parsed into the cell's blocks, as the legacy parser builds them.
        def parsed_cell_blocks(cell)
          children = Array(cell.children)
          return nil unless children.size == 1 &&
            children.first.is_a?(CORE::TextContent)

          text = children.first.text.to_s
          return nil unless block_structured_cell_text?(text)

          core = ::Metanorma::Document::Builder::Source.parse(
            text, format: :asciidoc
          )
          blocks = Array(core.children).reject do |child|
            child.is_a?(CORE::HeaderElement) || comment?(child)
          end
          blocks.empty? ? nil : blocks
        end

        def block_structured_cell_text?(text)
          text.include?("\n\n") ||
            text.match?(/(?:\A|\n)(?:\[[^\]\n]+\]|\.\s+\S|\*+\s+\S|NOTE:)/)
        end

        # The document's `:xrefstyle:` attribute adds the cross-reference
        # style attribute to the source cross-references.
        # With `:index-terms: true` every term is entered in the index
        # under its own designation.
        def preferred_designation(name)
          return super unless @node&.attr("index-terms").to_s == "true"

          term_designation(name, index: true)
        end

        def term_designation(name, index:)
          element = T::TermNameElement.new
          append(element, "#text", smart_text(name))
          append(element, "index", designation_index(name)) if index
          T::Designation.new(
            expression: T::TermExpression.new(name: [element]),
          )
        end

        # A term entry: the title is the preferred designation and the
        # designation macros on lone paragraphs (`preferred:[...]`,
        # `alt:[...]`, `admitted:[...]`, `deprecated:[...]`) are the term's
        # further designations, in source order before its definition.
        def build_term(logical, path)
          node = logical.node
          name = section_title(node)
          term = T::Term.new(
            id: "_#{Metanorma::Utils.random_uuid}",
            anchor: term_anchor(node, name),
          )
          append(term, "preferred", preferred_designation(name))
          add_term_designation_paragraphs(term, logical)
          definition_blocks = verbal_blocks(logical, path)
          unless definition_blocks.empty?
            term.definition = [build_term_definition(definition_blocks, path)]
          end
          add_term_examples(term, logical, path)
          add_term_notes(term, logical, path)
          term
        end

        TERM_DESIGNATION_ELEMENTS = {
          "preferred" => "preferred",
          "alt" => "admitted",
          "admitted" => "admitted",
          "deprecated" => "deprecates",
        }.freeze

        def add_term_designation_paragraphs(term, logical)
          Array(logical.children).each do |child|
            next unless designation_paragraph?(child)

            node = Array(child.children).first
            element = TERM_DESIGNATION_ELEMENTS[node.format_type.to_s]
            next unless element

            append(term, element,
                   term_designation(
                     node.content.to_s,
                     index: element == "preferred" &&
                       @node&.attr("index-terms").to_s == "true",
                   ))
          end
        end

        # A glossary entry's term is also an index term when the document
        # requests term indexing.
        def definition_list_block(parent, node, path)
          unless @in_definitions &&
              @node&.attr("index-terms").to_s == "true"
            return super
          end

          list = block_identity(C::Lists::DefinitionList.new, node, path)
          Array(node.items).each_with_index do |item, i|
            terms = Array(item.terms)
            terms = [item.term] if terms.empty?
            terms.each do |term|
              dt = C::Lists::DtElement.new
              dt.id = "_#{Metanorma::Utils.random_uuid}"
              dt.anchor = unique_anchor("symbol", term)
              append(dt, "#text", smart_text(term.to_s))
              append(dt, "index", designation_index(term.to_s))
              append(list, "dt", dt)
            end
            dd = C::Lists::DdElement.new(
              id: id(item, "#{path}/#{i}/dd"),
            )
            definitions = Array(item.definitions)
            if definitions.empty? && !Array(item.definition_children).empty?
              definitions = [""]
            end
            definitions.each_with_index do |text, j|
              append(dd, "p",
                     paragraph(definition_paragraph(item, text, j),
                               "#{path}/#{i}/#{j}", authored: false))
            end
            block(dd, item.nested, "#{path}/#{i}/nested") if item.nested
            Array(item.attached_children).each_with_index do |child, j|
              block(dd, child, "#{path}/#{i}/attached/#{j}")
            end
            append(list, "dd", dd)
          end
          append(parent, "dl", list)
        end

        def designation_index(name)
          index = ::Metanorma::Document::Components::EmptyElements::IndexElement.new
          primary =
            ::Metanorma::Document::Components::EmptyElements::IndexTermText.new
          append(primary, "#text", smart_text(name))
          index.primary = primary
          index
        end

        def inline_xref(node)
          element = super
          style = @node&.attr("xrefstyle").to_s
          if !style.empty? &&
              element.is_a?(
                ::Metanorma::Document::Components::Inline::XrefElement,
              )
            element.style = style
          end
          element
        end

        def inline(parent, node, path)
          if node.is_a?(CORE::Image)
            inline_image(parent, node, path)
          elsif node.is_a?(CORE::InlineElement) &&
              node.resolve_format_type == "lang"
            span = LangSpan.new(lang: node.target.to_s)
            inline_content(span, node, path)
            append(parent, "span", span)
          else
            super
          end
        end

        # An inline image (a table cell's `image:` macro) carries the same
        # resolved source, media type and geometry as a block image.
        def inline_image(parent, node, path)
          if node.link || node.caption
            return super(parent, node, path)
          end

          source = image_source(node)
          media_type = image_type(source)
          inline = SvgImages.inline_content(
            source, @node&.attr("docdir") || Dir.pwd,
          )
          append(parent, "image",
                 C::IdElements::Image.new(
                   id: "_#{Metanorma::Utils.random_uuid}",
                   source: image_uri(source, media_type),
                   type: media_type, filename: source, alt: image_alt(node),
                   width: node.width || "auto", height: node.height || "auto",
                   inline_svg: inline,
                 ))
        end

        # The legacy ordered list omits an empty class attribute when the
        # source carries no role.
        def apply_list_attributes(list, node)
          super
          if list.is_a?(C::Lists::OrderedList) &&
             list.class_attr.to_s.empty?
            list.class_attr = nil
          end
          list
        end
      end
    end
  end
end
