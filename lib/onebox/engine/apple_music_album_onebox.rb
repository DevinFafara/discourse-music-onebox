# frozen_string_literal: true

module Onebox
  module Engine
    class AppleMusicAlbumOnebox
      include Engine

      ALBUM_PATH = %r{\A/[a-z]{2}/album/(?:[^/]+/)?(?<id>\d+)\z}

      matches_domain("music.apple.com", allow_subdomains: true)
      always_https

      def self.priority
        50
      end

      def self.matches_path(path)
        SiteSetting.music_onebox_enabled && path.match?(ALBUM_PATH)
      end

      def to_html
        json = fetch_album

        return "" if json.nil? || json["resultCount"].to_i.zero?

        result = json["results"].first

        Onebox::MusicPlatformLinks.render_card(
          url: url,
          cover: result["artworkUrl100"]&.sub("100x100bb", "300x300bb"),
          artist: result["artistName"].to_s,
          title: result["collectionName"].to_s,
          year: result["releaseDate"].to_s.split("-").first,
          source_platform: :apple_music,
        )
      end

      private

      def album_id
        uri.path.match(ALBUM_PATH)[:id]
      end

      def fetch_album
        response =
          Onebox::Helpers.fetch_response(
            "https://itunes.apple.com/lookup?id=#{album_id}&entity=album",
          )
        ::JSON.parse(response)
      rescue StandardError
        nil
      end
    end
  end
end
