use crate::runtime::{AppRuntime, TrackDto};
use rustify_core::catalog::{self, Card, EntityKind};
use rustify_core::spclient::{self, AudioQuality};
use rustify_core::{actions, lyrics, Pathfinder, SpClient};
use rustify_player::{PlayerCommand, RepeatMode, EQ_BANDS};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};

#[derive(Deserialize)]
#[serde(tag = "cmd", rename_all = "snake_case")]
pub enum Command {
    GetHome {
        #[serde(default)]
        facet: String,
    },
    Search {
        query: String,
    },
    GetLibrary,
    GetLikedSongs,
    GetPlaylist {
        uri: String,
    },
    GetAlbum {
        uri: String,
    },
    GetArtist {
        uri: String,
    },
    GetLyrics {
        track_uri: String,
    },
    ToggleLike {
        uri: String,
        liked: bool,
    },
    PlayContext {
        context_uri: String,
        context_label: String,
        tracks: Vec<TrackDto>,
        #[serde(default)]
        start_index: usize,
    },
    TogglePlayPause,
    Pause,
    Resume,
    Next,
    Previous,
    Seek {
        position_ms: u64,
    },
    SetVolume {
        volume: f32,
    },
    SetShuffle {
        enabled: bool,
    },
    SetRepeat {
        mode: String,
    },
    AddToQueue {
        track: TrackDto,
    },
    SetEq {
        enabled: bool,
        bands_db: Vec<f32>,
    },
    GetCacheStats,
    ClearAudioCache,
    SetAudioQuality {
        quality: String,
    },
}

#[derive(Serialize)]
struct CardDto {
    uri: String,
    kind: &'static str,
    title: String,
    subtitle: String,
    artwork_url: Option<String>,
    round: bool,
    track: Option<TrackDto>,
}

impl CardDto {
    fn from_card(c: &Card) -> Self {
        let kind = match c.kind {
            EntityKind::Track => "track",
            EntityKind::Album => "album",
            EntityKind::Artist => "artist",
            EntityKind::Playlist => "playlist",
            _ => "other",
        };
        Self {
            uri: c.uri.clone(),
            kind,
            title: c.title.clone(),
            subtitle: c.subtitle.clone(),
            artwork_url: c.art.pick(300).map(|s| s.to_owned()),
            round: c.round,
            track: c.track.as_ref().map(TrackDto::from_track),
        }
    }
}

pub fn expand_basic_eq_bands(bands: &[f32]) -> [f32; EQ_BANDS] {
    let mut gains = [0.0_f32; EQ_BANDS];
    for (i, slot) in gains.iter_mut().enumerate() {
        if let Some(&v) = bands.get(i) {
            *slot = v.clamp(-rustify_player::EQ_MAX_DB, rustify_player::EQ_MAX_DB);
        }
    }
    gains
}

fn dir_stats(dir: &std::path::Path) -> (u64, u64) {
    let mut bytes = 0u64;
    let mut files = 0u64;
    if let Ok(entries) = std::fs::read_dir(dir) {
        for entry in entries.flatten() {
            let path = entry.path();
            if path.is_dir() {
                let (b, f) = dir_stats(&path);
                bytes = bytes.saturating_add(b);
                files = files.saturating_add(f);
            } else if let Ok(meta) = entry.metadata() {
                bytes = bytes.saturating_add(meta.len());
                files = files.saturating_add(1);
            }
        }
    }
    (bytes, files)
}

pub fn dispatch(app: &AppRuntime, raw_json: &str) -> Result<Value, String> {
    let cmd: Command =
        serde_json::from_str(raw_json).map_err(|e| format!("invalid command json: {e}"))?;

    match cmd {
        Command::GetCacheStats => {
            let cache = rustify_core::AudioCache::default_dir();
            let (bytes, files) = dir_stats(cache.dir());
            Ok(json!({ "bytes": bytes, "files": files, "max_bytes": cache.max_bytes() }))
        }
        Command::ClearAudioCache => {
            let cache = rustify_core::AudioCache::default_dir();
            let dir = cache.dir();
            if dir.exists() {
                if let Ok(entries) = std::fs::read_dir(dir) {
                    for entry in entries.flatten() {
                        let p = entry.path();
                        if p.is_dir() {
                            let _ = std::fs::remove_dir_all(p);
                        } else {
                            let _ = std::fs::remove_file(p);
                        }
                    }
                }
            }
            Ok(json!({ "cleared": true }))
        }
        Command::SetAudioQuality { quality } => {
            let (q, norm) = match quality.to_ascii_lowercase().as_str() {
                "low" => (AudioQuality::Low, "low"),
                "normal" => (AudioQuality::Normal, "normal"),
                "high" => (AudioQuality::High, "high"),
                "very_high" | "veryhigh" => (AudioQuality::VeryHigh, "very_high"),
                "lossless" | "flac" => (AudioQuality::Lossless, "lossless"),
                _ => (AudioQuality::Auto, "auto"),
            };
            spclient::set_audio_quality(q);
            if let Ok(player) = app.require_player() {
                player.send(PlayerCommand::ReloadAudio);
            }
            Ok(json!({ "quality": norm }))
        }
        Command::GetHome { facet } => {
            let api = app.require_client()?;
            let pf = Pathfinder::new(api);
            let home = app
                .rt
                .block_on(catalog::load_home(&pf, &facet))
                .map_err(|e| e.to_string())?;
            let sections: Vec<Value> = home
                .sections
                .iter()
                .map(|s| {
                    json!({
                        "title": s.title,
                        "subtitle": s.subtitle,
                        "uri": s.uri,
                        "cards": s.cards.iter().map(CardDto::from_card).collect::<Vec<_>>(),
                    })
                })
                .collect();
            Ok(json!({ "greeting": home.greeting, "sections": sections }))
        }
        Command::Search { query } => {
            let api = app.require_client()?;
            let pf = Pathfinder::new(api);
            let data = app
                .rt
                .block_on(catalog::load_search(&pf, &query))
                .map_err(|e| e.to_string())?;
            Ok(json!({
                "query": data.query,
                "tracks": data.tracks.iter().map(TrackDto::from_track).collect::<Vec<_>>(),
                "albums": data.albums.iter().map(CardDto::from_card).collect::<Vec<_>>(),
                "artists": data.artists.iter().map(CardDto::from_card).collect::<Vec<_>>(),
                "playlists": data.playlists.iter().map(CardDto::from_card).collect::<Vec<_>>(),
            }))
        }
        Command::GetLibrary => {
            let api = app.require_client()?;
            let username = app.auth_status()?.username;
            let playlists_raw = app
                .rt
                .block_on(catalog::load_library(&api, username))
                .map_err(|e| e.to_string())?;
            let playlists: Vec<Value> = playlists_raw
                .iter()
                .map(|p| {
                    json!({
                        "uri": p.uri,
                        "title": p.title,
                        "subtitle": p.owner,
                        "artwork_url": p.art.pick(300),
                        "track_count": p.length,
                    })
                })
                .collect();
            Ok(json!({
                "playlists": playlists,
                "albums": [],
                "artists": [],
            }))
        }
        Command::GetLikedSongs => {
            let api = app.require_client()?;
            let sp = SpClient::new(api.clone());
            let page = app
                .rt
                .block_on(catalog::load_liked_songs_for(&sp, &api, None))
                .map_err(|e| e.to_string())?;
            Ok(json!({
                "uri": page.uri,
                "title": page.title,
                "tracks": page.tracks.iter().map(TrackDto::from_track).collect::<Vec<_>>(),
            }))
        }
        Command::GetPlaylist { uri } => {
            let api = app.require_client()?;
            let sp = SpClient::new(api.clone());
            let page = app
                .rt
                .block_on(catalog::load_playlist(&sp, &api, &uri))
                .map_err(|e| e.to_string())?;
            Ok(json!({
                "uri": page.uri,
                "title": page.title,
                "description": page.description,
                "owner": page.owner,
                "artwork_url": page.art.pick(300),
                "tracks": page.tracks.iter().map(TrackDto::from_track).collect::<Vec<_>>(),
            }))
        }
        Command::GetAlbum { uri } => {
            let api = app.require_client()?;
            let pf = Pathfinder::new(api);
            let page = app
                .rt
                .block_on(catalog::load_album(&pf, &uri))
                .map_err(|e| e.to_string())?;
            Ok(json!({
                "uri": page.uri,
                "title": page.title,
                "artist_names": page.artist_names,
                "year": page.year,
                "artwork_url": page.art.pick(300),
                "tracks": page.tracks.iter().map(TrackDto::from_track).collect::<Vec<_>>(),
            }))
        }
        Command::GetArtist { uri } => {
            let api = app.require_client()?;
            let pf = Pathfinder::new(api);
            let page = app
                .rt
                .block_on(catalog::load_artist(&pf, &uri))
                .map_err(|e| e.to_string())?;
            Ok(json!({
                "uri": page.uri,
                "name": page.name,
                "bio": page.bio,
                "monthly_listeners": page.monthly_listeners,
                "artwork_url": page.art.pick(300),
                "top_tracks": page.top_tracks.iter().map(TrackDto::from_track).collect::<Vec<_>>(),
                "albums": page.albums.iter().map(CardDto::from_card).collect::<Vec<_>>(),
            }))
        }
        Command::GetLyrics { track_uri } => {
            let api = app.require_client()?;
            let res = app
                .rt
                .block_on(lyrics::load_lyrics(&api, &track_uri))
                .map_err(|e| e.to_string())?;
            let lines: Vec<Value> = res
                .lines
                .iter()
                .map(|l| {
                    json!({
                        "start_ms": l.start_ms,
                        "text": l.words,
                    })
                })
                .collect();
            let synced = res.sync_type != "UNSYNCED";
            Ok(json!({ "synced": synced, "lines": lines }))
        }
        Command::ToggleLike { uri, liked } => {
            let api = app.require_client()?;
            let uris = vec![uri];
            let fut = async {
                if liked {
                    actions::like_tracks(&api, &uris).await
                } else {
                    actions::unlike_tracks(&api, &uris).await
                }
            };
            app.rt.block_on(fut).map_err(|e| e.to_string())?;
            Ok(json!({ "liked": liked }))
        }
        Command::PlayContext {
            context_uri,
            context_label,
            tracks,
            start_index,
        } => {
            let player = app.require_player()?;
            let core_tracks: Vec<_> = tracks.into_iter().map(TrackDto::into_track).collect();
            if core_tracks.is_empty() {
                return Err("tracks list cannot be empty".into());
            }
            let start = start_index.min(core_tracks.len().saturating_sub(1));
            player.send(PlayerCommand::PlayContext {
                label: context_label,
                uri: context_uri,
                tracks: core_tracks,
                start,
            });
            Ok(json!({ "started": true }))
        }
        Command::TogglePlayPause => {
            app.require_player()?.send(PlayerCommand::TogglePause);
            Ok(json!({ "ok": true }))
        }
        Command::Pause => {
            app.require_player()?.send(PlayerCommand::SetPaused(true));
            Ok(json!({ "paused": true }))
        }
        Command::Resume => {
            app.require_player()?.send(PlayerCommand::SetPaused(false));
            Ok(json!({ "paused": false }))
        }
        Command::Next => {
            app.require_player()?.send(PlayerCommand::Next);
            Ok(json!({ "ok": true }))
        }
        Command::Previous => {
            app.require_player()?.send(PlayerCommand::Previous);
            Ok(json!({ "ok": true }))
        }
        Command::Seek { position_ms } => {
            app.require_player()?.send(PlayerCommand::SeekMs(position_ms));
            Ok(json!({ "position_ms": position_ms }))
        }
        Command::SetVolume { volume } => {
            let v = volume.clamp(0.0, 1.0);
            app.require_player()?.send(PlayerCommand::SetVolume(v));
            Ok(json!({ "volume": v }))
        }
        Command::SetShuffle { enabled } => {
            app.require_player()?.send(PlayerCommand::SetShuffle(enabled));
            Ok(json!({ "shuffle": enabled }))
        }
        Command::SetRepeat { mode } => {
            let repeat = match mode.to_ascii_lowercase().as_str() {
                "context" | "all" => RepeatMode::Context,
                "track" | "one" => RepeatMode::Track,
                _ => RepeatMode::Off,
            };
            app.require_player()?.send(PlayerCommand::SetRepeat(repeat));
            Ok(json!({ "repeat": mode }))
        }
        Command::AddToQueue { track } => {
            app.require_player()?
                .send(PlayerCommand::AddToQueue(track.into_track()));
            Ok(json!({ "queued": true }))
        }
        Command::SetEq { enabled, bands_db } => {
            let gains = expand_basic_eq_bands(&bands_db);
            app.require_player()?
                .send(PlayerCommand::SetEqualizer { enabled, gains });
            Ok(json!({ "enabled": enabled }))
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::runtime::runtime;

    #[test]
    fn expand_basic_eq_maps_and_clamps_without_panic() {
        let gains = expand_basic_eq_bands(&[20.0, 3.0, 0.0, -3.0, -25.0, 2.0]);
        assert_eq!(gains.len(), rustify_player::EQ_BANDS);
        assert_eq!(gains[0], rustify_player::EQ_MAX_DB);
        assert_eq!(gains[4], -rustify_player::EQ_MAX_DB);
        assert_eq!(gains[5], 2.0);
    }

    #[test]
    fn command_dispatcher_rejects_bad_json_and_unauthenticated_calls() {
        let app = runtime().unwrap();
        let dir = std::env::temp_dir().join(format!("rustify-ffi-cmd-test-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        app.init(dir.to_string_lossy().as_ref()).unwrap();

        assert!(dispatch(app, "{not valid json").is_err());

        let home_err = dispatch(app, r#"{"cmd":"get_home"}"#).unwrap_err();
        assert!(home_err.contains("not logged in"), "got: {home_err}");

        let play_err = dispatch(app, r#"{"cmd":"toggle_play_pause"}"#).unwrap_err();
        assert!(play_err.contains("not logged in"), "got: {play_err}");

        let stats = dispatch(app, r#"{"cmd":"get_cache_stats"}"#).unwrap();
        assert!(stats["bytes"].is_u64());
        assert!(stats["files"].is_u64());

        let cleared = dispatch(app, r#"{"cmd":"clear_audio_cache"}"#).unwrap();
        assert_eq!(cleared["cleared"], true);

        let qual = dispatch(app, r#"{"cmd":"set_audio_quality","quality":"very_high"}"#).unwrap();
        assert_eq!(qual["quality"], "very_high");

        let _ = std::fs::remove_dir_all(&dir);
    }
}
