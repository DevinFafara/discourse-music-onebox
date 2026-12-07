# frozen_string_literal: true

module Onebox
  module Engine
    class SpotifyAlbumOnebox
      include Engine

      ALBUM_PATH = %r{\A(?:/intl-[a-z]{2})?/album/(?<id>[A-Za-z0-9]+)\z}
      NEXT_DATA = %r{<script id="__NEXT_DATA__"[^>]*>(?<json>.*?)</script>}m

      matches_domain("open.spotify.com")
      always_https

      def self.priority
        50
      end

      def self.matches_path(path)
        SiteSetting.music_onebox_enabled && path.match?(ALBUM_PATH)
      end

      def to_html
        entity = fetch_entity

        return "" if entity.nil?

        artist = entity["subtitle"].to_s
        title = entity["title"].to_s

        Onebox::MusicPlatformLinks.render_card(
          url: url,
          cover: entity.dig("visualIdentity", "image")&.max_by { |i| i["maxWidth"].to_i }&.dig("url"),
          artist: artist,
          title: title,
          year: fetch_year_from_musicbrainz(artist, title),
          source_platform: :spotify,
        )
      end

      private

      def album_id
        uri.path.match(ALBUM_PATH)[:id]
      end

      def fetch_entity
        html = Onebox::Helpers.fetch_response("https://open.spotify.com/embed/album/#{album_id}")
        json = html.match(NEXT_DATA)[:json]
        ::JSON.parse(json).dig("props", "pageProps", "state", "data", "entity")
      rescue StandardError
        nil
      end

      # Spotify's embed page never exposes a release date, so we cross-reference MusicBrainz instead, only above a high confidence score.
      MUSICBRAINZ_MIN_SCORE = 90

      def fetch_year_from_musicbrainz(artist, title)
        query = "artist:#{lucene_quote(artist)} AND releasegroup:#{lucene_quote(title)}"
        response =
          Onebox::Helpers.fetch_response(
            "https://musicbrainz.org/ws/2/release-group/?query=#{CGI.escape(query)}&fmt=json&limit=1",
            headers: {
              "User-Agent" => "discourse-music-onebox/0.1 (+https://github.com/devinfafara/discourse-music-onebox)",
            },
          )
        result = ::JSON.parse(response).dig("release-groups", 0)

        return nil if result.nil? || result["score"].to_i < MUSICBRAINZ_MIN_SCORE

        result["first-release-date"].to_s.split("-").first.presence
      rescue StandardError
        nil
      end

      def lucene_quote(value)
        escaped = value.gsub("\\") { "\\\\" }.gsub('"') { '\"' }
        "\"#{escaped}\""
      end
    end
  end
end
