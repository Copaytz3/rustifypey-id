mod commands;
mod runtime;

use runtime::{runtime, FfiResponse};
use serde::Serialize;
use std::ffi::{c_char, CStr, CString};
use std::panic::{catch_unwind, AssertUnwindSafe};

fn to_c_json<T: Serialize>(resp: FfiResponse<T>) -> *mut c_char {
    let json = serde_json::to_string(&resp)
        .unwrap_or_else(|e| format!(r#"{{"ok":false,"error":"serialization failed: {e}"}}"#));
    let sanitized = json.replace('\0', "");
    CString::new(sanitized)
        .unwrap_or_else(|_| CString::new(r#"{"ok":false,"error":"cstring error"}"#).unwrap())
        .into_raw()
}

fn read_c_str(ptr: *const c_char, name: &str) -> Result<String, String> {
    if ptr.is_null() {
        return Err(format!("{name} pointer is null"));
    }
    // SAFETY: caller guarantees ptr points to a valid null-terminated C string.
    let cstr = unsafe { CStr::from_ptr(ptr) };
    cstr.to_str()
        .map(|s| s.to_owned())
        .map_err(|_| format!("{name} is not valid UTF-8"))
}

fn ffi_guard<T, F>(f: F) -> *mut c_char
where
    T: Serialize,
    F: FnOnce() -> Result<T, String>,
{
    match catch_unwind(AssertUnwindSafe(f)) {
        Ok(Ok(data)) => to_c_json(FfiResponse::ok(data)),
        Ok(Err(err)) => to_c_json(FfiResponse::<()>::err(err)),
        Err(_) => to_c_json(FfiResponse::<()>::err("internal rust panic")),
    }
}

#[no_mangle]
pub extern "C" fn rustify_init(data_dir: *const c_char) -> *mut c_char {
    ffi_guard(|| {
        let dir = read_c_str(data_dir, "data_dir")?;
        runtime()?.init(&dir)
    })
}

#[no_mangle]
pub extern "C" fn rustify_start_login() -> *mut c_char {
    ffi_guard(|| runtime()?.start_login())
}

#[no_mangle]
pub extern "C" fn rustify_poll_login(device_code_json: *const c_char) -> *mut c_char {
    ffi_guard(|| {
        let raw = read_c_str(device_code_json, "device_code_json")?;
        let code = if let Ok(v) = serde_json::from_str::<serde_json::Value>(&raw) {
            v.get("device_code")
                .and_then(|c| c.as_str())
                .map(|s| s.to_owned())
                .unwrap_or(raw)
        } else {
            raw
        };
        runtime()?.poll_login(&code)
    })
}

#[no_mangle]
pub extern "C" fn rustify_logout() -> *mut c_char {
    ffi_guard(|| runtime()?.logout())
}

#[no_mangle]
pub extern "C" fn rustify_auth_status() -> *mut c_char {
    ffi_guard(|| runtime()?.auth_status())
}

#[no_mangle]
pub extern "C" fn rustify_get_player_state() -> *mut c_char {
    ffi_guard(|| runtime()?.player_state())
}

#[no_mangle]
pub extern "C" fn rustify_command(json_cmd: *const c_char) -> *mut c_char {
    ffi_guard(|| {
        let raw = read_c_str(json_cmd, "json_cmd")?;
        commands::dispatch(runtime()?, &raw)
    })
}

#[no_mangle]
pub extern "C" fn rustify_free_string(ptr: *mut c_char) {
    if ptr.is_null() {
        return;
    }
    let _ = catch_unwind(AssertUnwindSafe(|| unsafe {
        drop(CString::from_raw(ptr));
    }));
}

#[cfg(target_os = "android")]
#[no_mangle]
pub extern "system" fn Java_io_github_davidonchik_rustify_1mobile_MainActivity_initRustContext(
    env: jni::JNIEnv,
    _class: jni::objects::JObject,
    context: jni::objects::JObject,
) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        if let Ok(vm) = env.get_java_vm() {
            if let Ok(global_ref) = env.new_global_ref(context) {
                let ctx_ptr = global_ref.as_raw().cast::<std::ffi::c_void>();
                std::mem::forget(global_ref);
                unsafe {
                    ndk_context::initialize_android_context(
                        vm.get_java_vm_pointer().cast::<std::ffi::c_void>(),
                        ctx_ptr,
                    );
                }
            }
        }
    }));
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::Value;

    unsafe fn take_json(ptr: *mut c_char) -> Value {
        assert!(!ptr.is_null(), "FFI returned null pointer");
        let s = CStr::from_ptr(ptr).to_str().expect("valid utf-8").to_owned();
        rustify_free_string(ptr);
        serde_json::from_str(&s).expect("valid JSON envelope")
    }

    #[test]
    fn free_null_is_safe() {
        rustify_free_string(std::ptr::null_mut());
    }

    #[test]
    fn init_rejects_null_and_empty_and_accepts_temp_dir() {
        unsafe {
            let null_res = take_json(rustify_init(std::ptr::null()));
            assert_eq!(null_res["ok"], false);

            let empty = CString::new("").unwrap();
            let empty_res = take_json(rustify_init(empty.as_ptr()));
            assert_eq!(empty_res["ok"], false);

            let dir = std::env::temp_dir().join(format!("rustify-ffi-test-{}", std::process::id()));
            let _ = std::fs::remove_dir_all(&dir);
            let cdir = CString::new(dir.to_string_lossy().as_ref()).unwrap();
            let ok_res = take_json(rustify_init(cdir.as_ptr()));
            assert_eq!(ok_res["ok"], true);
            assert_eq!(ok_res["data"]["logged_in"], false);

            let auth = take_json(rustify_auth_status());
            assert_eq!(auth["ok"], true);
            assert_eq!(auth["data"]["logged_in"], false);

            let state = take_json(rustify_get_player_state());
            assert_eq!(state["ok"], true);
            assert_eq!(state["data"]["playing"], false);

            let poll_null = take_json(rustify_poll_login(std::ptr::null()));
            assert_eq!(poll_null["ok"], false);

            let _ = std::fs::remove_dir_all(&dir);
        }
    }

    #[test]
    fn invalid_utf8_pointer_returns_json_error() {
        let bad_bytes: [u8; 4] = [0xff, 0xfe, 0xfd, 0x00];
        unsafe {
            let res = take_json(rustify_command(bad_bytes.as_ptr().cast::<c_char>()));
            assert_eq!(res["ok"], false);
            assert!(res["error"].as_str().unwrap_or("").contains("UTF-8"));
        }
    }
}
