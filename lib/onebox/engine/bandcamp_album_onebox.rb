# frozen_string_literal: true

module Onebox
  module Engine
    class BandcampAlbumOnebox
      include Engine

      ALBUM_PATH = %r{\A/album/[^/]+\z}
      TITLE_ARTIST = /\A(?<title>.+), by (?<artist>.+)\z/
      RELEASE_YEAR = /released\s+\d{1,2}\s+\w+\s+(?<year>\d{4})/

      matches_domain("bandcamp.com", allow_subdomains: true)
      always_https

      def self.priority
        50
      end

      def self.matches_path(path)
        SiteSetting.music_onebox_enabled && path.match?(ALBUM_PATH)
      end

      def to_html
        doc = fetch_page

        return "" if doc.nil?

        og_title = doc.at_css('meta[property="og:title"]')&.[]("content")
        match = og_title&.match(TITLE_ARTIST)

        return "" if match.nil?

        description = doc.at_css('meta[name="description"]')&.[]("content")

        Onebox::MusicPlatformLinks.render_card(
          url: url,
          cover: doc.at_css('meta[property="og:image"]')&.[]("content"),
          artist: match[:artist],
          title: match[:title],
          year: description&.match(RELEASE_YEAR)&.[](:year),
          source_platform: :bandcamp,
        )
      end

      private

      def fetch_page
        response = Onebox::Helpers.fetch_response(url)
        Nokogiri.HTML(response)
      rescue StandardError
        nil
      end
    end
  end
end
