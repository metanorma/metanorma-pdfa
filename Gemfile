source "https://rubygems.org"

# Build the PDF Association documentation site (scripts/build-site.rb):
# compile the PDF Association documents and the PDF Reference spine under the
# pdfa taste, then render the collection with `metanorma-document to-site`.
gem "metanorma", "~> 3.0.7"
gem "metanorma-ribose", "~> 2.9.5"

# The pdfa taste. Pinned to the head of metanorma/metanorma-taste#420 (PDFA
# theme fonts and collapsible examples); switch back to the released gem once
# that is released.
gem "metanorma-taste", git: "https://github.com/metanorma/metanorma-taste.git", ref: "00d36db4f098cb1ff4f8b989dee869b48f719608"

# The site chrome (`to-site --site`) is metanorma/metanorma-document#407,
# pinned to its branch head; switch back to the released gem once that is
# released.
gem "metanorma-document", git: "https://github.com/metanorma/metanorma-document.git", ref: "4bc8ebd94f42a332198cf1b6f6f712226018cf82"

# metanorma constrains leptris to ~> 1.9.440 (< 1.10), while moxml 0.6.56
# requires leptris >= 1.10.1; 0.6.55 is the last moxml that works with the
# constrained leptris. Remove when metanorma and moxml align.
gem "moxml", "= 0.6.55"
