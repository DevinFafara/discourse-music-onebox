# frozen_string_literal: true

module Onebox
  module MusicPlatformLinks
    PLATFORMS = %i[qobuz spotify deezer bandcamp apple_music]

    NAMES = {
      deezer: "Deezer",
      apple_music: "Apple Music",
      spotify: "Spotify",
      bandcamp: "Bandcamp",
      qobuz: "Qobuz",
    }.freeze

    # Each platform's own official favicon — same convention Discourse's native oneboxes use for a "site icon".
    ICON_URLS = {
      deezer: "https://cdn-files.dzcdn.net/cache/images/common/favicon/favicon.5e8e3be4042b873a7358.ico",
      apple_music: "https://music.apple.com/favicon.ico",
      spotify: "https://open.spotifycdn.com/cdn/images/favicon32.b64ecc03.png",
      bandcamp:
        "https://s4.bcbits.com/client-bundle/1/PageLayout_1/favicon-e91a942bb76c26f619d5945a00cf8e60.static/favicon/favicon-32x32.png",
      qobuz: "https://www.qobuz.com/favicon.ico",
    }.freeze

    def self.render_card(url:, cover:, artist:, title:, year:, source_platform:)
      escaped_artist = CGI.escapeHTML(artist)
      escaped_title = CGI.escapeHTML(title)
      platform_links = row_html(artist, title, source_platform: source_platform, source_url: url)

      <<~HTML
        <aside class="onebox music-onebox" data-onebox-src="#{CGI.escapeHTML(url)}">
          #{cover.present? ? "<img src=\"#{CGI.escapeHTML(cover)}\" class=\"music-onebox-cover\" width=\"64\" height=\"64\">" : ""}
          <div class="music-onebox-body">
            <div class="music-onebox-info">
              <div class="music-onebox-album">#{escaped_title}</div>
              <div class="music-onebox-artist">#{escaped_artist}</div>
              #{year.present? ? "<div class=\"music-onebox-year\">#{year}</div>" : ""}
            </div>
            <div class="music-onebox-platforms">#{platform_links}</div>
          </div>
        </aside>
      HTML
    end

    # The other platforms are looked up concurrently so total latency stays close to the slowest single lookup, not their sum.
    def self.row_html(artist, title, source_platform:, source_url:)
      other_platforms = PLATFORMS - [source_platform]
      threads = other_platforms.map { |platform| Thread.new { url_for(platform, artist, title) } }
      urls_by_platform = other_platforms.zip(threads.map(&:value)).to_h
      urls_by_platform[source_platform] = source_url

      PLATFORMS
        .map do |platform|
          url = urls_by_platform[platform]
          "<a href=\"#{CGI.escapeHTML(url)}\" class=\"music-onebox-platform-link\" title=\"#{NAMES[platform]}\" target=\"_blank\" rel=\"nofollow ugc noopener\"><img src=\"#{CGI.escapeHTML(ICON_URLS[platform])}\" class=\"music-onebox-platform-icon\" width=\"18\" height=\"18\" alt=\"#{NAMES[platform]}\"></a>"
        end
        .join
    end

    def self.url_for(platform, artist, title)
      exact =
        begin
          send("#{platform}_exact_url", artist, title)
        rescue StandardError
          nil
        end
      exact || search_url(platform, artist, title)
    end

    # CGI.escape's "+" for spaces only works in query strings — path segments (/search/a+b) need real %20 encoding.
    def self.path_escape(str)
      CGI.escape(str).gsub("+", "%20")
    end

    def self.search_url(platform, artist, title)
      query_param = CGI.escape("#{artist} #{title}")
      query_path = path_escape("#{artist} #{title}")
      case platform
      when :deezer
        "https://www.deezer.com/search/#{query_path}"
      when :apple_music
        "https://music.apple.com/us/search?term=#{query_param}"
      when :spotify
        "https://open.spotify.com/search/#{query_path}"
      when :bandcamp
        "https://bandcamp.com/search?q=#{query_param}"
      when :qobuz
        "https://www.qobuz.com/fr-fr/search/albums/#{query_path}"
      end
    end

    def self.normalize(str)
      str.to_s.downcase.gsub(/[^a-z0-9]/, "")
    end

    # Exact match only (post-normalization) — a "contains" fallback let a self-labeled Bandcamp bootleg through as a false positive.
    def self.exact_match?(known, candidate)
      a = normalize(known)
      b = normalize(candidate)
      !a.empty? && a == b
    end

    def self.matches?(artist, title, candidate_artist, candidate_title)
      exact_match?(artist, candidate_artist) && exact_match?(title, candidate_title)
    end

    # Each lookup scans a handful of results for an artist+title match rather than trusting result #1.
    def self.deezer_exact_url(artist, title)
      response =
        Onebox::Helpers.fetch_response(
          "https://api.deezer.com/search/album?q=#{CGI.escape("#{artist} #{title}")}",
        )
      results = ::JSON.parse(response)["data"] || []
      match = results.find { |r| matches?(artist, title, r.dig("artist", "name"), r["title"]) }
      match && match["link"]
    end

    # iTunes' keyword search is unreliable (can bury a famous album under unrelated singles/covers) — discography lookup by artist id is far more reliable.
    def self.apple_music_exact_url(artist, title)
      artist_response =
        Onebox::Helpers.fetch_response(
          "https://itunes.apple.com/search?term=#{CGI.escape(artist)}&entity=musicArtist&limit=1",
        )
      artist_id = ::JSON.parse(artist_response)["results"]&.first&.dig("artistId")
      return nil if artist_id.nil?

      albums_response =
        Onebox::Helpers.fetch_response(
          "https://itunes.apple.com/lookup?id=#{artist_id}&entity=album&limit=200",
        )
      albums = ::JSON.parse(albums_response)["results"] || []
      match = albums.find { |r| r["wrapperType"] == "collection" && exact_match?(title, r["collectionName"]) }
      match && match["collectionViewUrl"]&.split("?")&.first
    end

    def self.bandcamp_exact_url(artist, title)
      uri = URI("https://bandcamp.com/api/bcsearch_public_api/1/autocomplete_elastic")
      response =
        Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 5) do |http|
          http.post(
            uri.path,
            {
              search_text: "#{artist} #{title}",
              search_filter: "",
              full_page: false,
              fan_id: nil,
            }.to_json,
            "Content-Type" => "application/json",
          )
        end
      results = ::JSON.parse(response.body).dig("auto", "results") || []
      albums = results.select { |r| r["type"] == "a" }
      match = albums.find { |r| matches?(artist, title, r["band_name"], r["name"]) }
      match && match["item_url_path"]
    end

    def self.qobuz_exact_url(artist, title)
      html =
        Onebox::Helpers.fetch_response(
          "https://www.qobuz.com/fr-fr/search/albums/#{path_escape("#{artist} #{title}")}",
        )
      candidates =
        html.scan(%r{href="(/fr-fr/album/[^"]+)"\s+title="Plus de détails sur ([^"]+) par ([^".]+)\."})
      match = candidates.find { |_href, cand_title, cand_artist| matches?(artist, title, cand_artist, cand_title) }
      match && "https://www.qobuz.com#{match[0]}"
    end

    def self.spotify_exact_url(_artist, _title)
      nil
    end
  end
end
