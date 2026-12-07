# frozen_string_literal: true

module Onebox
  module Engine
    class DeezerAlbumOnebox
      include Engine

      ALBUM_PATH = %r{\A(?:/[a-z]{2})?/album/(?<id>\d+)\z}

      matches_domain("deezer.com", allow_subdomains: true)
      always_https

      def self.priority
        50
      end

      def self.matches_path(path)
        SiteSetting.music_onebox_enabled && path.match?(ALBUM_PATH)
      end

      def to_html
        json = fetch_album

        return "" if json.nil? || json["error"]

        Onebox::MusicPlatformLinks.render_card(
          url: url,
          cover: json["cover_medium"] || json["cover"],
          artist: json.dig("artist", "name").to_s,
          title: json["title"].to_s,
          year: json["release_date"].to_s.split("-").first,
          source_platform: :deezer,
        )
      end

      private

      def album_id
        uri.path.match(ALBUM_PATH)[:id]
      end

      def fetch_album
        response = Onebox::Helpers.fetch_response("https://api.deezer.com/album/#{album_id}")
        ::JSON.parse(response)
      rescue StandardError
        nil
      end
    end
  end
end
