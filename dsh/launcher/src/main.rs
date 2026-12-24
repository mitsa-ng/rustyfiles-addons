//! The DSH add-on's program on Windows (elsewhere it is the shell script `dsh`, which this
//! mirrors): the user's own dsh, nothing of dsh lives here.
//!   --serve ...  serves dsh's web interface for rustyfiles' tab, in the folder the tab was opened
//!                from; ends dsh when rustyfiles closes this program's stdin, and ends itself when
//!                dsh does. With no dsh it prints "needs-install: <what --install does>" and ends.
//!   --install    installs dsh with the user's npm (npm install -g), with Node.js LTS from winget
//!                first when there is no npm, printing what it does line by line.
use std::io::{Read, Write};
use std::path::{Path, PathBuf};
use std::process::{exit, Command, Stdio};

/// dsh publishes only pre-releases, so "latest" is asked for by name; newer npm runs no install
/// scripts it was not told of, and dsh's native parts (its terminal) need these.
// shortcut: the list is dsh 0.3.0-rc.4's; when npm names others on an install, add them here
const NPM_INSTALL: [&str; 6] = [
    "install",
    "-g",
    "--no-audit",
    "--no-fund",
    "--allow-scripts=@deepseek-ai/dsh-subprocess-local,koffi,node-pty,protobufjs",
    "@deepseek-ai/dsh@latest",
];

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match args.first().map(String::as_str) {
        Some("--serve") => serve(),
        Some("--install") => exit(match install() {
            Ok(()) => 0,
            Err(reason) => {
                say(&reason);
                1
            }
        }),
        _ => {
            eprintln!("usage: dsh --serve [--theme t --lang l] | --install");
            exit(2)
        }
    }
}

fn serve() {
    let path = search_path();
    let dirs = split_path(&path);
    let Some(bin) = find_dsh(&dirs, |p| p.is_file()) else {
        say(needs_install(find_in(&dirs, "npm.cmd", |p| p.is_file()).is_some()));
        exit(0)
    };
    let Some(node) = find_in(&dirs, "node.exe", |p| p.is_file()) else {
        say("dsh is installed, but node.exe is not on the PATH.");
        exit(1)
    };
    // node itself, not dsh.cmd through cmd.exe: the process held here is the one to end
    let mut dsh = command(&node, &path)
        .arg(&bin)
        .args(["--profile", "web", "--no-open", "--port", "0"])
        .stdin(Stdio::null())
        .spawn()
        .unwrap_or_else(|error| {
            say(&format!("dsh did not start: {error}"));
            exit(1)
        });
    let id = dsh.id().to_string();
    std::thread::spawn(move || {
        let mut sink = [0u8; 256];
        let mut input = std::io::stdin();
        while matches!(input.read(&mut sink), Ok(read) if read > 0) {}
        // dsh and whatever it started: a page still connected can hold a polite end back
        let _ = Command::new("taskkill")
            .args(["/PID", &id, "/T", "/F"])
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .status();
    });
    exit(dsh.wait().ok().and_then(|status| status.code()).unwrap_or(1));
}

fn install() -> Result<(), String> {
    let mut path = search_path();
    let mut npm = find_in(&split_path(&path), "npm.cmd", |p| p.is_file());
    if npm.is_none() {
        let Some(winget) = find_in(&split_path(&path), "winget.exe", |p| p.is_file()) else {
            return Err("There is no winget here: install Node.js LTS from https://nodejs.org, then try again.".into());
        };
        say("Installing Node.js LTS with winget…");
        let args = ["install", "-e", "--id", "OpenJS.NodeJS.LTS", "--silent"];
        run(command(&winget, &path).args(args).args(["--accept-package-agreements", "--accept-source-agreements"]))
            .map_err(|e| format!("Installing Node.js failed: {e}"))?;
        // the installer put Node.js on the PATH in the registry, not in this process
        path = search_path();
        npm = find_in(&split_path(&path), "npm.cmd", |p| p.is_file());
    }
    let npm = npm.ok_or("Node.js was installed, but its npm was not found.")?;
    say("Installing dsh with npm…");
    // std runs a .cmd through cmd.exe with its own safe quoting
    run(command(&npm, &path).args(NPM_INSTALL)).map_err(|e| format!("Installing dsh failed: {e}"))?;
    let dirs = split_path(&search_path());
    let bin = find_dsh(&dirs, |p| p.is_file()).ok_or("dsh was installed, but it is not on the PATH.")?;
    let node = find_in(&dirs, "node.exe", |p| p.is_file()).ok_or("dsh was installed, but node.exe is not on the PATH.")?;
    let version = command(&node, &path).arg(&bin).arg("--version").stderr(Stdio::null()).output();
    let version = version.map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string()).unwrap_or_default();
    say(&format!("dsh {version} is installed."));
    Ok(())
}

/// A line on stdout, flushed now: the host shows the last line it has seen.
fn say(line: &str) {
    let mut out = std::io::stdout().lock();
    let _ = writeln!(out, "{line}");
    let _ = out.flush();
}

fn command(program: &Path, path: &str) -> Command {
    let mut command = Command::new(program);
    command.env("PATH", path);
    #[cfg(windows)]
    std::os::windows::process::CommandExt::creation_flags(&mut command, 0x0800_0000); // CREATE_NO_WINDOW
    command
}

/// Runs a child with its stdout and stderr both on this program's stdout, as `2>&1` does.
fn run(command: &mut Command) -> Result<(), String> {
    let status = command.stdin(Stdio::null()).stdout(Stdio::inherit()).stderr(stdout_copy()).status();
    match status {
        Ok(status) if status.success() => Ok(()),
        Ok(status) => Err(format!("it ended with {status}")),
        Err(error) => Err(error.to_string()),
    }
}

fn stdout_copy() -> Stdio {
    #[cfg(windows)]
    let copy = std::os::windows::io::AsHandle::as_handle(&std::io::stdout()).try_clone_to_owned().map(Stdio::from);
    #[cfg(unix)]
    let copy = std::os::fd::AsFd::as_fd(&std::io::stdout()).try_clone_to_owned().map(Stdio::from);
    copy.unwrap_or_else(|_| Stdio::inherit())
}

/// A program started from a desktop menu keeps the PATH it was given, which misses what was
/// installed since (Node.js): the registry's PATH is used as a new terminal would, then this
/// process's, then npm's default global folder.
fn search_path() -> String {
    let machine = registry_path(true).unwrap_or_default();
    let user = registry_path(false).unwrap_or_default();
    let process = std::env::var("PATH").unwrap_or_default();
    let appdata = std::env::var("APPDATA").unwrap_or_default();
    build_path(&[&machine, &user, &process], &appdata, |name| std::env::var(name).ok())
}

fn needs_install(has_npm: bool) -> &'static str {
    if has_npm {
        "needs-install: dsh, installed with your npm (npm install -g @deepseek-ai/dsh)"
    } else {
        "needs-install: Node.js LTS with winget, then dsh with its npm"
    }
}

/// The PATH values joined with `;`, %VARS% expanded, %APPDATA%\npm last, each folder once.
fn build_path(values: &[&str], appdata: &str, var: impl Fn(&str) -> Option<String>) -> String {
    let npm = if appdata.is_empty() { String::new() } else { format!("{appdata}\\npm") };
    let mut seen: Vec<String> = Vec::new();
    for value in values.iter().copied().chain([npm.as_str()]) {
        for dir in split_path(&expand(value, &var)) {
            let dir = dir.to_string_lossy().into_owned();
            if !seen.iter().any(|s| s.trim_end_matches('\\').eq_ignore_ascii_case(dir.trim_end_matches('\\'))) {
                seen.push(dir);
            }
        }
    }
    seen.join(";")
}

/// `%NAME%` replaced by the variable's value; an unknown one, or a lone `%`, is left as it is.
fn expand(value: &str, var: impl Fn(&str) -> Option<String>) -> String {
    let mut out = String::new();
    let mut rest = value;
    while let Some(start) = rest.find('%') {
        out.push_str(&rest[..start]);
        let after = &rest[start + 1..];
        match after.find('%') {
            Some(end) if end > 0 => match var(&after[..end]) {
                Some(found) => {
                    out.push_str(&found);
                    rest = &after[end + 1..];
                }
                None => {
                    out.push('%');
                    rest = after;
                }
            },
            _ => {
                out.push('%');
                rest = after;
            }
        }
    }
    out + rest
}

/// A Windows PATH's folders (split on `;` on every host, quotes taken off, empty ones skipped).
fn split_path(path: &str) -> Vec<PathBuf> {
    path.split(';').map(|dir| dir.trim().trim_matches('"')).filter(|dir| !dir.is_empty()).map(PathBuf::from).collect()
}

fn find_in(dirs: &[PathBuf], name: &str, exists: impl Fn(&Path) -> bool) -> Option<PathBuf> {
    dirs.iter().map(|dir| join(dir, name)).find(|p| exists(p))
}

/// dsh's bin.js beside the first dsh.cmd that has it: npm puts `dsh.cmd` in its global prefix and
/// the package in `<prefix>\node_modules`.
fn find_dsh(dirs: &[PathBuf], exists: impl Fn(&Path) -> bool) -> Option<PathBuf> {
    dirs.iter()
        .filter(|dir| exists(&join(dir, "dsh.cmd")))
        .map(|dir| join(dir, r"node_modules\@deepseek-ai\dsh\lib\bin.js"))
        .find(|bin| exists(bin))
}

/// Joined with `\`, so a Windows path stays one on any host (Windows takes `\` as its separator).
fn join(dir: &Path, rest: &str) -> PathBuf {
    let dir = dir.to_string_lossy();
    PathBuf::from(format!("{}\\{rest}", dir.trim_end_matches('\\')))
}

/// The Path value as stored (unexpanded), read as UTF-16 so any user name survives; `reg query`
/// prints in the console's code page instead.
#[cfg(windows)]
fn registry_path(machine: bool) -> Option<String> {
    #[link(name = "advapi32")]
    extern "system" {
        fn RegGetValueW(key: isize, sub: *const u16, value: *const u16, flags: u32, kind: *mut u32, data: *mut u8, size: *mut u32) -> i32;
    }
    const HKEY_CURRENT_USER: isize = 0x8000_0001u32 as i32 as isize;
    const HKEY_LOCAL_MACHINE: isize = 0x8000_0002u32 as i32 as isize;
    const RRF_RT_REG_SZ_OR_EXPAND_SZ: u32 = 0x2 | 0x4;
    const RRF_NOEXPAND: u32 = 0x1000_0000;
    let wide = |s: &str| s.encode_utf16().chain([0]).collect::<Vec<u16>>();
    let (key, sub) = if machine {
        (HKEY_LOCAL_MACHINE, wide(r"SYSTEM\CurrentControlSet\Control\Session Manager\Environment"))
    } else {
        (HKEY_CURRENT_USER, wide("Environment"))
    };
    let name = wide("Path");
    let flags = RRF_RT_REG_SZ_OR_EXPAND_SZ | RRF_NOEXPAND;
    let mut size = 0u32;
    // SAFETY: the strings are NUL-terminated and the buffer is as large as `size` says
    unsafe {
        if RegGetValueW(key, sub.as_ptr(), name.as_ptr(), flags, std::ptr::null_mut(), std::ptr::null_mut(), &mut size) != 0 {
            return None;
        }
        let mut data = vec![0u16; size as usize / 2 + 1];
        size = (data.len() * 2) as u32;
        if RegGetValueW(key, sub.as_ptr(), name.as_ptr(), flags, std::ptr::null_mut(), data.as_mut_ptr().cast(), &mut size) != 0 {
            return None;
        }
        data.truncate(size as usize / 2);
        Some(String::from_utf16_lossy(&data).trim_end_matches('\0').to_string())
    }
}

#[cfg(not(windows))]
fn registry_path(_machine: bool) -> Option<String> {
    None
}

#[cfg(test)]
mod tests {
    use super::*;

    fn vars(name: &str) -> Option<String> {
        match name.to_ascii_uppercase().as_str() {
            "USERPROFILE" => Some(r"C:\Users\Ana".into()),
            "SYSTEMROOT" => Some(r"C:\Windows".into()),
            _ => None,
        }
    }

    #[test]
    fn expands_known_vars_and_leaves_the_rest() {
        assert_eq!(expand(r"%SystemRoot%\system32", vars), r"C:\Windows\system32");
        assert_eq!(expand(r"%USERPROFILE%\a;%NOPE%\b;100%", vars), r"C:\Users\Ana\a;%NOPE%\b;100%");
        assert_eq!(expand("%%USERPROFILE%", vars), r"%C:\Users\Ana");
    }

    #[test]
    fn builds_path_from_registry_process_and_npm_folder() {
        let path = build_path(
            &[r"%SystemRoot%\system32;C:\Program Files\nodejs\", r"%USERPROFILE%\bin;;", r#"C:\Windows\System32;"C:\q""#],
            r"C:\Users\Ana\AppData\Roaming",
            vars,
        );
        assert_eq!(path, r"C:\Windows\system32;C:\Program Files\nodejs\;C:\Users\Ana\bin;C:\q;C:\Users\Ana\AppData\Roaming\npm");
    }

    #[test]
    fn finds_bin_js_beside_dsh_cmd() {
        let prefix = r"C:\Users\Ana\AppData\Roaming\npm";
        let have = [r"C:\other\dsh.cmd".to_string(), format!(r"{prefix}\dsh.cmd"), format!(r"{prefix}\node_modules\@deepseek-ai\dsh\lib\bin.js")];
        let exists = |p: &Path| have.iter().any(|h| Path::new(h) == p);
        let dirs = split_path(&format!(r"C:\other;{prefix}\"));
        assert_eq!(find_dsh(&dirs, exists), Some(PathBuf::from(format!(r"{prefix}\node_modules\@deepseek-ai\dsh\lib\bin.js"))));
        assert_eq!(find_dsh(&split_path(r"C:\other"), exists), None);
    }

    #[test]
    fn needs_install_names_what_install_does() {
        assert!(needs_install(true).contains("npm install -g @deepseek-ai/dsh"));
        assert_eq!(needs_install(false), "needs-install: Node.js LTS with winget, then dsh with its npm");
    }
}
