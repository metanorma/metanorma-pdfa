#!/usr/bin/env ruby
# frozen_string_literal: true

# Builds the PDF Association documentation site.
#
#   ruby scripts/build-site.rb \
#     --spec-pdf-core /path/to/spec-pdf-core \
#     --samples /path/to/mn-samples-pdfa \
#     --output _site
#
# 1. Reads site-collection.yaml and each repository's own Metanorma site
#    manifest (metanorma.source.files).
# 2. Compiles every document to presentation XML in one build folder:
#    documents/<member>/<member>.presentation.xml, with the local images the
#    presentation XML names copied beside it.
# 3. Writes collection-output.yaml (member order and site title) for
#    `metanorma-document to-site`, then builds the site with site.yaml.
#
# Only the build folder and the output directory are written; the source
# repositories are read, never modified. The build folder defaults to a
# temporary directory removed when the build ends.

require "fileutils"
require "optparse"
require "pathname"
require "tmpdir"
require "yaml"

SITE_ROOT = File.expand_path("..", __dir__)
Member = Struct.new(:key, :repo, :source_file, :source_rel, keyword_init: true)

def abort_with(message)
  warn "build-site: #{message}"
  exit 1
end

def parse_options
  options = {
    manifest: File.join(SITE_ROOT, "site-collection.yaml"),
    site: File.join(SITE_ROOT, "site.yaml"),
    spec_pdf_core: ENV.fetch("SPEC_PDF_CORE_DIR",
                             File.expand_path("../spec-pdf-core", SITE_ROOT)),
    samples: ENV.fetch("SAMPLES_DIR",
                       File.expand_path("../mn-samples-pdfa", SITE_ROOT)),
    output: File.join(SITE_ROOT, "_site"),
    build_dir: nil,
    jobs: 1,
  }

  OptionParser.new do |opts|
    opts.banner = "Usage: ruby scripts/build-site.rb [options]"
    opts.on("--manifest FILE", "Site collection manifest (default: site-collection.yaml)") { |v| options[:manifest] = v }
    opts.on("--site FILE", "Site configuration (default: site.yaml)") { |v| options[:site] = v }
    opts.on("--spec-pdf-core DIR", "spec-pdf-core checkout") { |v| options[:spec_pdf_core] = v }
    opts.on("--samples DIR", "mn-samples-pdfa checkout") { |v| options[:samples] = v }
    opts.on("-o", "--output DIR", "Site output directory (default: _site)") { |v| options[:output] = v }
    opts.on("--build-dir DIR", "Keep the build folder at DIR (default: a temporary directory)") { |v| options[:build_dir] = v }
    opts.on("--jobs N", Integer, "Members rendered side by side (default: 1)") { |v| options[:jobs] = v }
  end.parse!(ARGV)
  options
end

def load_yaml(path, what)
  abort_with("#{what} not found: #{path}") unless File.file?(path)
  YAML.safe_load_file(path, aliases: true) or abort_with("#{what} is empty: #{path}")
rescue Psych::Exception => e
  abort_with("cannot read #{what} #{path}: #{e.message}")
end

def manifest_sources(path)
  data = load_yaml(path, "site collection manifest")
  sources = data["sources"]
  unless sources.is_a?(Array) && sources.any?
    abort_with("#{path} has no sources list")
  end
  sources
end

def member_key(relative_file)
  key = File.basename(File.dirname(relative_file))
  abort_with("cannot derive a member key from #{relative_file}") if key.empty? || key == "."
  key
end

def collect_members(options)
  roots = {
    "spec-pdf-core" => File.expand_path(options[:spec_pdf_core]),
    "mn-samples-pdfa" => File.expand_path(options[:samples]),
  }
  members = []
  pairs = {}

  manifest_sources(options[:manifest]).each do |source|
    name = source["name"]
    repo = roots[name] or abort_with("unknown collection source: #{name.inspect}")
    abort_with("collection source not found: #{name} (#{repo})") unless File.directory?(repo)
    manifest = File.join(repo, source["manifest"].to_s)
    data = load_yaml(manifest, "#{name} manifest")
    files = Array(data.dig("metanorma", "source", "files"))
    abort_with("#{manifest} lists no source files") if files.empty?

    files.each do |relative|
      absolute = File.expand_path(relative, repo)
      abort_with("#{name}: source file not found: #{relative}") unless File.file?(absolute)
      key = member_key(relative)
      duplicate = pairs[key]
      abort_with("member key #{key.inspect} appears in both #{duplicate} and #{manifest}") if duplicate
      pairs[key] = manifest
      members << Member.new(key: key, repo: repo, source_file: absolute,
                            source_rel: relative)
    end
  end
  members
end

def load_compiler
  require "metanorma"
  require "metanorma-ribose"
  require "metanorma/taste"
end

def compile_presentation(member, out_dir)
  load_compiler
  Dir.mktmpdir("pdfa-compile-#{member.key}-") do |compiled|
    compile = Metanorma::Compile.new
    Dir.chdir(member.repo) do
      compile.compile(
        member.source_rel,
        type: "pdfa",
        extension_keys: [:presentation],
        agree_to_terms: true,
        install_fonts: false,
        continue_without_fonts: true,
        output_dir: compiled,
      )
    end
    unless compile.errors.empty?
      abort_with("#{member.key} compiled with errors: #{compile.errors.join('; ')}")
    end

    found = Dir.glob(File.join(compiled, "*.presentation.xml"))
    unless found.size == 1
      abort_with("#{member.key}: expected one presentation XML, found #{found.size}")
    end

    target = File.join(out_dir, "#{member.key}.presentation.xml")
    FileUtils.cp(found.first, target)
    copy_referenced_files(member, target, out_dir, compiled)
    target
  end
end

# Copies the local files the presentation XML names (images relative to the
# document's source folder, attachments, generated plantuml images) beside
# the presentation XML, so the site build reads them from the member's folder.
# Generated files are looked for in the compiler's output folder first, then
# the document's source folder. Absolute paths and data URIs are left as
# written.
def copy_referenced_files(member, presentation_xml, out_dir, generated_dir = nil)
  doc_dir = File.dirname(member.source_file)
  roots = [generated_dir, doc_dir].compact
  xml = File.read(presentation_xml)
  references = xml.scan(/(?:src|filename)="([^"]+)"/).flatten
  references += xml.scan(/<attachment[^>]*\bname="([^"]+)"/).flatten
  references.uniq.each do |reference|
    next if reference.empty?
    next if reference.start_with?("/", "data:", "http:", "https:", "//")

    relative = Pathname.new(reference).cleanpath.to_s
    next if Pathname.new(relative).absolute? || relative == ".." ||
            relative.start_with?("../")

    source = roots.map { |root| File.expand_path(relative, root) }
                 .find { |path| File.file?(path) }
    next unless source

    destination = File.join(out_dir, relative)
    FileUtils.mkdir_p(File.dirname(destination))
    FileUtils.cp(source, destination) unless File.exist?(destination)
  end
end

def write_build_manifest(path, title, members)
  manifest = {
    "manifest" => {
      "title" => title,
      "entry" => members.map do |member|
        { "file" => "documents/#{member.key}/collection.yml" }
      end,
    },
  }
  File.write(path, YAML.dump(manifest))
end

def main
  options = parse_options
  collection = load_yaml(options[:manifest], "site collection manifest")
  title = collection["title"] || "Documents"
  members = collect_members(options)
  abort_with("no documents to build") if members.empty?

  work_root = options[:build_dir] && File.expand_path(options[:build_dir])
  temporary = work_root.nil?
  work_root ||= Dir.mktmpdir("pdfa-site-build-")
  output = File.expand_path(options[:output])

  begin
    documents = File.join(work_root, "documents")
    members.each do |member|
      member_dir = File.join(documents, member.key)
      FileUtils.mkdir_p(member_dir)
      compile_presentation(member, member_dir)
      puts "compiled #{member.key} (#{member.source_rel})"
    end

    build_manifest = File.join(work_root, "collection-output.yaml")
    write_build_manifest(build_manifest, title, members)

    require "metanorma/document/cli"
    args = ["to-site", work_root, "-o", output,
            "--site", File.expand_path(options[:site]),
            "--manifest", build_manifest]
    args += ["--jobs", options[:jobs].to_s]
    status = Metanorma::Document::CLI.run(args)
    exit(status) if status.is_a?(Integer) && status != 0
  ensure
    FileUtils.remove_entry(work_root) if temporary && File.directory?(work_root)
  end
end

main if $PROGRAM_NAME == __FILE__
