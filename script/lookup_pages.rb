#!/usr/bin/env ruby
# frozen_string_literal: true

# Looks up page counts for books that have an ISBN but no `pages:` yet, and prints what it finds.
#
#   ruby script/lookup_pages.rb                       # report only, changes nothing
#   ruby script/lookup_pages.rb --write the-double-shift on-divas
#                                                     # write the found page count for these books
#   ruby script/lookup_pages.rb --all                 # also re-check books that already have `pages:`
#
# Sources: Open Library and Google Books, both by ISBN. They often disagree (a different edition, or
# front matter counted or not), so the report marks each book "agree" when both give the same number
# and "check" when they differ or only one answers. Look at the "check" ones against the publisher's
# page before writing them. Nothing is ever written without naming the book on the command line.
# Publisher links are not looked up: publisher sites block automated requests and have no API.

require "json"
require "net/http"
require "uri"
require "yaml"
require "date"

ROOT = File.expand_path("..", __dir__)

def get_json(url)
  uri = URI(url)
  res = Net::HTTP.start(uri.host, uri.port, use_ssl: true, read_timeout: 20, open_timeout: 10) do |http|
    http.get(uri.request_uri, "User-Agent" => "brooklyn-coffee-shop-books/1.0")
  end
  res.is_a?(Net::HTTPSuccess) ? JSON.parse(res.body) : nil
rescue StandardError
  nil
end

def open_library(isbn)
  data = get_json("https://openlibrary.org/api/books?bibkeys=ISBN:#{isbn}&format=json&jscmd=data")&.values&.first
  return nil unless data

  { pages: data["number_of_pages"], publisher: Array(data["publishers"]).map { |p| p["name"] }.first, date: data["publish_date"] }
end

def google_books(isbn)
  item = get_json("https://www.googleapis.com/books/v1/volumes?q=isbn:#{isbn}")&.dig("items", 0, "volumeInfo")
  return nil unless item

  { pages: item["pageCount"]&.then { |n| n.positive? ? n : nil }, publisher: item["publisher"], date: item["publishedDate"] }
end

args = ARGV.dup
all = args.delete("--all")
write_at = args.index("--write")
write_slugs = write_at ? args.slice!(write_at..).drop(1) : []

rows = []
Dir[File.join(ROOT, "_books", "*.md")].sort.each do |path|
  text = File.read(path, encoding: "UTF-8")
  fm = YAML.safe_load(text[/\A---\n(.*?)\n---/m, 1], permitted_classes: [Date]) || {}
  slug = File.basename(path, ".md")
  next if fm["pages"] && !all
  next if write_slugs.any? && !write_slugs.include?(slug)

  isbn = fm["isbn"].to_s
  rows << { slug: slug, path: path, title: fm["title"], isbn: isbn, have: fm["pages"], publisher: fm["publisher"] }
end

missing_isbn = rows.select { |r| r[:isbn].empty? }
rows -= missing_isbn

rows.each do |r|
  ol = open_library(r[:isbn])
  sleep 0.3
  gb = google_books(r[:isbn])
  sleep 0.3
  r[:ol] = ol
  r[:gb] = gb
  counts = [ol&.dig(:pages), gb&.dig(:pages)].compact
  r[:pages] = counts.first
  r[:status] = if counts.empty? then "none"
               elsif counts.size == 2 && counts.uniq.size == 1 then "agree"
               else "check"
               end
end

if write_slugs.any?
  rows.each do |r|
    unless r[:pages]
      puts "#{r[:slug]}: no page count found, skipped"
      next
    end
    text = File.read(r[:path], encoding: "UTF-8")
    if text =~ /^pages:/
      text = text.sub(/^pages: .*$/, "pages: #{r[:pages]}")
    else
      text = text.sub(/^(isbn: .*\n)/) { "#{Regexp.last_match(1)}pages: #{r[:pages]}\n" }
    end
    File.write(r[:path], text)
    puts "#{r[:slug]}: pages: #{r[:pages]} (#{r[:status]})"
  end
  exit
end

puts format("%-8s %-58s %-14s %-12s %s", "status", "book", "isbn", "pages (OL/GB)", "publisher on record")
rows.sort_by { |r| [r[:status], r[:slug]] }.each do |r|
  pg = "#{r[:ol]&.dig(:pages) || '-'}/#{r[:gb]&.dig(:pages) || '-'}"
  pub = r[:ol]&.dig(:publisher) || r[:gb]&.dig(:publisher)
  puts format("%-8s %-58s %-14s %-12s %s", r[:status], r[:title].to_s[0, 58], r[:isbn], pg, pub)
end
puts "\nNo ISBN, look these up by hand: #{missing_isbn.map { |r| r[:slug] }.join(', ')}" unless missing_isbn.empty?
puts "\n#{rows.count { |r| r[:status] == 'agree' }} agree, #{rows.count { |r| r[:status] == 'check' }} to check, " \
     "#{rows.count { |r| r[:status] == 'none' }} not found."
