# frozen_string_literal: true

module Onebox
  module Engine
    class QobuzAlbumOnebox
      include Engine

      # Public widget app_id from widget.qobuz.com's JS bundle — unofficial, no user account needed, may break if Qobuz changes it.
      WIDGET_APP_ID = "735532640"

      ALBUM_PATH = %r{\A/album/(?<id>[A-Za-z0-9_-]+)\z}

      matches_domain("open.qobuz.com")
      always_https

      def self.priority
        50
      end

      def self.matches_path(path)
        SiteSetting.music_onebox_enabled && path.match?(ALBUM_PATH)
      end

      def to_html
        json = fetch_album

        return "" if json.nil? || json["code"]

        Onebox::MusicPlatformLinks.render_card(
          url: url,
          cover: json.dig("image", "large") || json.dig("image", "small"),
          artist: json.dig("artist", "name").to_s,
          title: json["title"].to_s,
          year: json["release_date_original"].to_s.split("-").first,
          source_platform: :qobuz,
        )
      end

      private

      def album_id
        uri.path.match(ALBUM_PATH)[:id]
      end

      def fetch_album
        response =
          Onebox::Helpers.fetch_response(
            "https://www.qobuz.com/api.json/0.2/widget/getAlbumById?album_id=#{album_id}&widget_store=FR-fr&app_id=#{WIDGET_APP_ID}",
          )
        ::JSON.parse(response)
      rescue StandardError
        nil
      end
    end
  end
end
