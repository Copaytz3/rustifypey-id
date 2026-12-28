use rustify_core::catalog::Track;
use rustify_core::login::{self, DeviceCode, DevicePoll};
use rustify_core::{ApiClient, AuthSession};
use rustify_player::{Player, PlayerState, RepeatMode};
use serde::{Deserialize, Serialize};
use std::path::PathBuf;
use std::sync::{Mutex, OnceLock};
use tokio::runtime::Runtime;

#[derive(Serialize)]
pub struct FfiResponse<T: Serialize> {
    pub ok: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub data: Option<T>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub error: Option<String>,
}

impl<T: Serialize> FfiResponse<T> {
    pub fn ok(data: T) -> Self {
        Self { ok: true, data: Some(data), error: None }
    }
    pub fn err(msg: impl Into<String>) -> Self {
        Self { ok: false, data: None, error: Some(msg.into()) }
    }
}

#[derive(Serialize)]
pub struct AuthStatusDto {
    pub initialized: bool,
    pub logged_in: bool,
    pub username: Option<String>,
}

#[derive(Serialize, Deserialize)]
pub struct DeviceLoginDto {
    pub device_code: String,
    pub user_code: String,
    pub verification_uri: String,
    pub verification_uri_complete: Option<String>,
    pub expires_in: u64,
    pub interval: u64,
}

#[derive(Serialize)]
pub struct PollLoginDto {
    pub status: String,
    pub logged_in: bool,
    pub username: Option<String>,
}

#[derive(Serialize, Deserialize, Clone)]
pub struct TrackDto {
    pub uri: String,
    pub title: String,
    pub artist_names: String,
    pub album_name: Option<String>,
    pub album_uri: Option<String>,
    pub artwork_url: Option<String>,
    pub duration_ms: u64,
    pub explicit: bool,
    pub playable: bool,
}

impl TrackDto {
    pub fn from_track(t: &Track) -> Self {
        Self {
            uri: t.uri.clone(),
            title: t.title.clone(),
            artist_names: t.artist_names.clone(),
            album_name: t.album.as_ref().map(|a| a.name.clone()),
            album_uri: t.album.as_ref().map(|a| a.uri.clone()),
            artwork_url: t.art.pick(300).map(|s| s.to_owned()),
            duration_ms: t.duration_ms,
            explicit: t.explicit,
            playable: t.is_playable(),
        }
    }

    pub fn into_track(self) -> Track {
        let mut art = rustify_core::catalog::ImageSet::default();
        if let Some(url) = self.artwork_url {
            art.sources.push(rustify_core::catalog::ImageSource {
                url,
                width: Some(300),
                height: Some(300),
            });
        }
        Track {
            uri: self.uri,
            title: self.title,
            artists: Vec::new(),
            artist_names: self.artist_names,
            album: self.album_name.map(|name| rustify_core::catalog::AlbumRef {
                uri: self.album_uri.unwrap_or_default(),
                name,
            }),
            duration_ms: self.duration_ms,
            art,
            color: None,
            playable: self.playable,
            explicit: self.explicit,
            track_number: 0,
            disc_number: 0,
            playcount: None,
            added_at: String::new(),
            narration: None,
        }
    }
}

#[derive(Serialize)]
pub struct PlayerStateDto {
    pub now_playing: Option<TrackDto>,
    pub context_uri: String,
    pub context_label: String,
    pub playing: bool,
    pub paused: bool,
    pub audio_loading: bool,
    pub shuffle: bool,
    pub repeat: &'static str,
    pub position_ms: u64,
    pub duration_ms: u64,
    pub volume: f32,
    pub error: Option<String>,
    pub upcoming: Vec<TrackDto>,
}

impl PlayerStateDto {
    pub fn from_state(s: &PlayerState) -> Self {
        let repeat = match s.repeat {
            RepeatMode::Off => "off",
            RepeatMode::Context => "context",
            RepeatMode::Track => "track",
        };
        Self {
            now_playing: s.now_playing.as_ref().map(TrackDto::from_track),
            context_uri: s.context_uri.clone(),
            context_label: s.context_label.clone(),
            playing: s.is_playing(),
            paused: s.paused,
            audio_loading: s.audio_loading,
            shuffle: s.shuffle,
            repeat,
            position_ms: s.position_ms,
            duration_ms: s.duration_ms,
            volume: s.volume,
            error: s.error.clone(),
            upcoming: s.upcoming.iter().take(40).map(|u| TrackDto::from_track(&u.track)).collect(),
        }
    }

    pub fn empty() -> Self {
        Self::from_state(&PlayerState::default())
    }
}

pub struct SessionSlot {
    pub initialized: bool,
    pub session: Option<AuthSession>,
    pub client: Option<ApiClient>,
    pub player: Option<Player>,
}

pub struct AppRuntime {
    pub rt: Runtime,
    pub slot: Mutex<SessionSlot>,
}

static RUNTIME: OnceLock<AppRuntime> = OnceLock::new();

pub fn runtime() -> Result<&'static AppRuntime, String> {
    if let Some(rt) = RUNTIME.get() {
        return Ok(rt);
    }
    let rt = Runtime::new().map_err(|e| format!("failed to start tokio runtime: {e}"))?;
    let app = AppRuntime {
        rt,
        slot: Mutex::new(SessionSlot {
            initialized: false,
            session: None,
            client: None,
            player: None,
        }),
    };
    let _ = RUNTIME.set(app);
    RUNTIME.get().ok_or_else(|| "runtime initialization race".to_owned())
}

impl AppRuntime {
    pub fn init(&self, data_dir: &str) -> Result<AuthStatusDto, String> {
        let trimmed = data_dir.trim();
        if trimmed.is_empty() {
            return Err("data_dir path cannot be empty".into());
        }
        let path = PathBuf::from(trimmed);
        std::fs::create_dir_all(&path).map_err(|e| format!("create data_dir failed: {e}"))?;
        rustify_core::user_data::set_data_dir(path).map_err(|e| e.to_owned())?;

        let restored = if login::load_stored_session().is_some() {
            self.rt.block_on(async { AuthSession::from_default().await }).ok()
        } else {
            None
        };

        let mut guard = self.slot.lock().map_err(|_| "runtime lock poisoned".to_owned())?;
        guard.initialized = true;
        if let Some(session) = restored {
            let username = session.username();
            let client = ApiClient::from_session(&session);
            let player = Player::spawn(session.clone());
            guard.session = Some(session);
            guard.client = Some(client);
            guard.player = Some(player);
            Ok(AuthStatusDto { initialized: true, logged_in: true, username })
        } else {
            guard.session = None;
            guard.client = None;
            guard.player = None;
            Ok(AuthStatusDto { initialized: true, logged_in: false, username: None })
        }
    }

    pub fn auth_status(&self) -> Result<AuthStatusDto, String> {
        let guard = self.slot.lock().map_err(|_| "runtime lock poisoned".to_owned())?;
        let username = guard.session.as_ref().and_then(|s| s.username());
        Ok(AuthStatusDto {
            initialized: guard.initialized,
            logged_in: guard.session.is_some(),
            username,
        })
    }

    pub fn start_login(&self) -> Result<DeviceLoginDto, String> {
        let code: DeviceCode = self
            .rt
            .block_on(login::start_device_login(login::DEFAULT_SCOPES))
            .map_err(|e| e.to_string())?;
        Ok(DeviceLoginDto {
            device_code: code.device_code,
            user_code: code.user_code,
            verification_uri: code.verification_uri,
            verification_uri_complete: (!code.verification_uri_complete.is_empty())
                .then_some(code.verification_uri_complete),
            expires_in: code.expires_in,
            interval: code.interval,
        })
    }

    pub fn poll_login(&self, device_code: &str) -> Result<PollLoginDto, String> {
        if device_code.trim().is_empty() {
            return Err("device_code cannot be empty".into());
        }
        let poll = self
            .rt
            .block_on(login::poll_device_token(device_code))
            .map_err(|e| e.to_string())?;
        match poll {
            DevicePoll::Pending => Ok(PollLoginDto { status: "pending".into(), logged_in: false, username: None }),
            DevicePoll::SlowDown => Ok(PollLoginDto { status: "slow_down".into(), logged_in: false, username: None }),
            DevicePoll::Expired => Ok(PollLoginDto { status: "expired".into(), logged_in: false, username: None }),
            DevicePoll::Denied => Ok(PollLoginDto { status: "denied".into(), logged_in: false, username: None }),
            DevicePoll::Approved(stored) => {
                login::save_stored_session(&stored).map_err(|e| e.to_string())?;
                let session = self
                    .rt
                    .block_on(AuthSession::from_default())
                    .map_err(|e| e.to_string())?;
                let username = session.username();
                let client = ApiClient::from_session(&session);
                let player = Player::spawn(session.clone());
                let mut guard = self.slot.lock().map_err(|_| "runtime lock poisoned".to_owned())?;
                guard.initialized = true;
                guard.session = Some(session);
                guard.client = Some(client);
                guard.player = Some(player);
                Ok(PollLoginDto { status: "approved".into(), logged_in: true, username })
            }
        }
    }

    pub fn logout(&self) -> Result<AuthStatusDto, String> {
        let mut guard = self.slot.lock().map_err(|_| "runtime lock poisoned".to_owned())?;
        if let Some(player) = guard.player.take() {
            player.send(rustify_player::PlayerCommand::Stop);
        }
        guard.client = None;
        guard.session = None;
        let _ = login::logout();
        Ok(AuthStatusDto { initialized: guard.initialized, logged_in: false, username: None })
    }

    pub fn player_state(&self) -> Result<PlayerStateDto, String> {
        let guard = self.slot.lock().map_err(|_| "runtime lock poisoned".to_owned())?;
        if let Some(player) = guard.player.as_ref() {
            let snap = player.snapshot();
            Ok(PlayerStateDto::from_state(&snap))
        } else {
            Ok(PlayerStateDto::empty())
        }
    }

    pub fn require_client(&self) -> Result<ApiClient, String> {
        let guard = self.slot.lock().map_err(|_| "runtime lock poisoned".to_owned())?;
        if !guard.initialized {
            return Err("not initialized".into());
        }
        guard.client.clone().ok_or_else(|| "not logged in".into())
    }

    pub fn require_player(&self) -> Result<Player, String> {
        let guard = self.slot.lock().map_err(|_| "runtime lock poisoned".to_owned())?;
        if !guard.initialized {
            return Err("not initialized".into());
        }
        guard.player.clone().ok_or_else(|| "not logged in".into())
    }
}
