# frozen_string_literal: true

# name: discourse-music-onebox
# about: Displays artist / album / year for music streaming links (Deezer, Apple Music, Spotify, Bandcamp, Qobuz) instead of the platform's native embed.
# version: 0.1.0
# authors: devinfafara
# url: https://github.com/devinfafara/discourse-music-onebox

enabled_site_setting :music_onebox_enabled

register_asset "stylesheets/music-onebox.scss"

after_initialize do
  require_relative "lib/onebox/music_platform_links"
  require_relative "lib/onebox/engine/deezer_album_onebox"
  require_relative "lib/onebox/engine/apple_music_album_onebox"
  require_relative "lib/onebox/engine/spotify_album_onebox"
  require_relative "lib/onebox/engine/bandcamp_album_onebox"
  require_relative "lib/onebox/engine/qobuz_album_onebox"
end
