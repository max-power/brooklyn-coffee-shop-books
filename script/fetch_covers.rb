#!/usr/bin/env ruby
# frozen_string_literal: true

# Downloads a cover for every book in _books/ into assets/covers/<book-slug>.jpg
# (the slug is the book's file name without .md).
#
#   ruby script/fetch_covers.rb                       # only books that have no cover yet
#   ruby script/fetch_covers.rb --force               # re-download everything
#   ruby script/fetch_covers.rb the-complacent-class  # only these books
#
# Sources, tried in order: `cover_url` in the book's front matter, Open Library by ISBN,
# Google Books by ISBN (or by title + author when there is no ISBN), Open Library by title.
# Anything that can't be found is reported, so you can drop a file in by hand
# (assets/covers/<book-slug>.jpg) or set `cover_url:` in the book's front matter.
# Check what it downloads: a title search can return a different edition or language.

require "json"
require "net/http"
require "uri"
require "yaml"
require "date"
require "fileutils"

ROOT = File.expand_path("..", __dir__)
OUT = File.join(ROOT, "assets", "covers")
MIN_BYTES = 4_000 # smaller than this is almost always a "no cover" placeholder

def get(url, limit = 5)
  raise "too many redirects" if limit.zero?

  uri = URI(url)
  res = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", read_timeout: 20, open_timeout: 10) do |http|
    http.get(uri.request_uri, "User-Agent" => "brooklyn-coffee-shop-books/1.0")
  end
  case res
  when Net::HTTPRedirection then get(URI.join(url, res["location"]).to_s, limit - 1)
  when Net::HTTPSuccess then res.body
  end
rescue StandardError => e
  warn "    #{e.class}: #{e.message}"
  nil
end

def jpeg?(data)
  data && data.bytesize >= MIN_BYTES && data.byteslice(0, 2).bytes == [0xFF, 0xD8]
end

def json(url)
  body = get(url)
  body && JSON.parse(body)
rescue JSON::ParserError
  nil
end

def google_cover(query)
  data = json("https://www.googleapis.com/books/v1/volumes?maxResults=3&q=#{URI.encode_www_form_component(query)}")
  (data&.fetch("items", nil) || []).each do |item|
    thumb = item.dig("volumeInfo", "imageLinks", "thumbnail")
    next unless thumb

    url = thumb.sub("http://", "https://").sub("&edge=curl", "").sub(/zoom=\d/, "zoom=2")
    img = get(url)
    return img if jpeg?(img)
  end
  nil
end

def open_library_title_cover(title, author)
  q = URI.encode_www_form(title: title, author: author, limit: 3, fields: "cover_i")
  data = json("https://openlibrary.org/search.json?#{q}")
  id = data&.fetch("docs", [])&.map { |d| d["cover_i"] }&.compact&.first
  id && get("https://covers.openlibrary.org/b/id/#{id}-L.jpg?default=false")
end

args = ARGV.dup
force = args.delete("--force")
only = args

FileUtils.mkdir_p(OUT)
missing = []

Dir[File.join(ROOT, "_books", "*.md")].sort.each do |path|
  fm = YAML.safe_load(File.read(path, encoding: "UTF-8")[/\A---\n(.*?)\n---/m, 1], permitted_classes: [Date]) || {}
  slug = File.basename(path, ".md")
  next if only.any? && !only.include?(slug)

  dest = File.join(OUT, "#{slug}.jpg")
  next puts("#{slug}: already has a cover (use --force to replace)") if File.exist?(dest) && !force

  puts "#{slug}: #{fm['title']}"
  isbn = fm["isbn"].to_s
  author = Array(fm["authors"]).first.to_s

  attempts = []
  attempts << -> { get(fm["cover_url"]) } if fm["cover_url"]
  unless isbn.empty?
    attempts << -> { get("https://covers.openlibrary.org/b/isbn/#{isbn}-L.jpg?default=false") }
    attempts << -> { google_cover("isbn:#{isbn}") }
  end
  attempts << -> { google_cover("intitle:#{fm['title']} inauthor:#{author}") }
  attempts << -> { open_library_title_cover(fm["title"], author) }

  img = attempts.lazy.map(&:call).find { |data| jpeg?(data) }
  if img
    File.binwrite(dest, img)
    puts "    saved #{File.basename(dest)} (#{img.bytesize / 1024} KB)"
  else
    puts "    no cover found"
    missing << slug
  end
end

puts "\nNo cover found for: #{missing.join(', ')}" unless missing.empty?
