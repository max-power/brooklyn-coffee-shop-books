# Brooklyn Coffee Shop Books

A small Jekyll site cataloguing every book in the Brooklyn Coffee Shop shorts, organized by episode: cover, short description, and where to buy, borrow, or read it free.

## Run it locally

```bash
bundle install
bundle exec jekyll serve
```

Then open http://localhost:4000/brooklyn-coffee-shop-books/

## How the site is organized

Two collections, one file per item:

| What | Where | Page |
|---|---|---|
| Episodes | `_episodes/<number>.md` | `/episodes/100/` |
| Books | `_books/<title-slug>.md` | `/books/on-the-clock/` |

- `/books.csv` is generated from `books.csv` in the project root: one row per book with its episode and reader, in episode order; `slug` gives the book page (`/books/<slug>/`) and cover (`/assets/covers/<slug>.jpg`), `episode_number` the episode page. It is linked from the books page.
- The home page is a grid of episodes, newest first, plus a list of episodes without a book. `/episodes/` lists every episode (ads included) newest first, one row each with its number, title and the covers of its books. `/books/` lists every book A to Z.
- On an episode page, ← and → (the arrow keys, or the links at the bottom) move to the previous and next episode.
- Episodes are ordered by their `date` (air date). The `number` is only a label.
- An episode lists its books by slug, so a book can appear in more than one episode, and an episode can have several books.

### Episode numbers

Episodes are numbered the way Instagram numbers them, which also matches IMDb. That differs from the numbers in the YouTube titles from episode 49 on. Sponsored episodes that Instagram leaves unnumbered have no `number`. Their file is named `ad-<name>.md` and they show an "Ad" label.

Air dates come from IMDb through episode 92 and from YouTube upload dates after that. A date that is only a guess is marked `date_estimated: true` and left off the page. The time of day is only used to break ties.

A book episode can have a `title` too (e.g. 106, "Straight Couple"); it then leads the episode page instead of "Episode N".

## Add an episode

Create `_episodes/108.md`:

```yaml
---
number: 108
date: 2026-11-20 01:48:00 +0000   # air date; the time just breaks ties
youtube: "https://www.youtube.com/shorts/…"     # optional
instagram: "https://www.instagram.com/p/…/"  # optional
imdb: "https://www.imdb.com/title/tt…/"      # optional
sponsor: "Some Brand"                          # optional: sponsored episode
books:
  - book: some-book-slug                       # the file name in _books/, without .md
  - book: another-book-slug
    role: "Cale reads"                         # optional: who reads it; without a role it is "Thyme reads"
---
Optional notes about the episode, in a <span class="note"> if you like.
```

For an episode with no book, leave out `books:` and add a `title`:

```yaml
---
number: 109
date: 2026-11-27 01:49:00 +0000
title: "Name of the episode"
---
There is no book in this episode.
```

## Add a book

Create `_books/some-book-slug.md`:

```yaml
---
title: "Some Title"
subtitle: "Optional subtitle"
authors: ["First Author", "Second Author"]
publisher: "Optional"
year: 2024
isbn: "9781234567890"        # used for buy links; optional
pages: 320                    # optional: page count, shown with the publisher and year
search: "title author"        # optional: search text for buy links when there is no ISBN
language: "French"            # optional
blurb: "One sentence shown on the episode card."
goodreads: "https://…"        # optional
links:                        # optional extra links
  - label: "Publisher page"
    url: "https://…"
free:                         # optional: legally free to read or download
  - label: "Read the free PDF"
    url: "https://…"
borrow:                       # optional: e.g. Internet Archive lending
  - label: "Borrow on Internet Archive"
    url: "https://…"
note: "Optional small print, for example which edition the ISBN is for."   # shown on episode pages only
cover_fit: whole              # optional: odd-shaped cover; show it uncropped on the home grid
---
A few sentences about the book, in your own words.
```

Buy links for Bookshop.org and Amazon are generated automatically from the ISBN (or from `search`, or from the title and author). If the edition is out of print, set `buy_isbn` to the ISBN of one that can still be bought; the buttons use it, the rest of the entry keeps describing the edition on the cover.

The same ISBN search also gives plain links to genialokal, Thalia, Blackwell’s and Dussmann (no affiliate IDs). All shops sit behind one “Buying Options” button.

Every book page has an Open Library button. It uses `openlibrary:` (the URL of the book's Open Library page) when that is set, and otherwise searches Open Library for the title and author.

## Covers

Covers are files named after the book: `assets/covers/<book-slug>.jpg`.

```bash
ruby script/fetch_covers.rb                       # fetch covers for books that have none
ruby script/fetch_covers.rb the-complacent-class  # only this book
```

Check what it downloads, because a title search can return another edition or language. Books without a cover get a generated typographic placeholder. To set one by hand, drop the file in place under the book's name.

## Page counts

```bash
ruby script/lookup_pages.rb                          # suggest page counts for books that have an ISBN but no pages
ruby script/lookup_pages.rb --write the-double-shift # write the found count for the named books
```

The lookup asks Open Library and Google Books by ISBN. The numbers are only hints: they are often missing or are for another edition (it gave 48 pages for *On the Clock*, whose paperback has 352), so compare them with the publisher's page before writing one. Nothing is written unless the book is named.

## Affiliate links

Fill in `affiliates:` in `_config.yml` (`bookshop_id` and/or `amazon_tag`). Links pick the IDs up automatically and a disclosure line appears in the footer.

## Deploy

Push to `main` of a repo named `brooklyn-coffee-shop-books`, and in the repo settings set **Pages → Source: GitHub Actions**. The workflow in `.github/workflows/pages.yml` builds and publishes it. With the user site's custom domain it is served at `https://kevin.melchert.xyz/brooklyn-coffee-shop-books/`.
