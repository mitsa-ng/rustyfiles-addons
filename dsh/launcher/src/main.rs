//! The DSH add-on's program on Windows (elsewhere it is the shell script `dsh`): serves dsh's
//! own web interface for rustyfiles' tab with the Node.js in this folder's base, ends dsh
//! when rustyfiles closes this program's stdin, and ends itself when dsh does, so the tab
//! can say that dsh stopped.
use std::io::Read;
use std::path::Path;
use std::process::{exit, Command, Stdio};

fn main() {
    let here = std::env::current_exe().expect("this program's path");
    let here = here.parent().expect("this program's folder");
    // dsh's own packages look for the libraries one folder up. rustyfiles links `base`; the
    // link beside it is made here, as a junction, which needs no privilege.
    let modules = here.join("node_modules");
    if !modules.exists() {
        link(&modules, &here.join("base").join("node_modules"));
    }
    let mut dsh = Command::new(here.join("base").join("node").join("node.exe"))
        .arg(here.join("app").join("node_modules").join("@deepseek-ai").join("dsh").join("lib").join("bin.js"))
        .args(["--profile", "web", "--no-open", "--port", "0"])
        .stdin(Stdio::null())
        .spawn()
        .unwrap_or_else(|error| {
            eprintln!("dsh did not start: {error}");
            exit(1)
        });
    let id = dsh.id().to_string();
    std::thread::spawn(move || {
        let mut sink = [0u8; 256];
        let mut input = std::io::stdin();
        while matches!(input.read(&mut sink), Ok(read) if read > 0) {}
        // dsh and whatever it started: a page still connected can hold a polite end back
        let _ = Command::new("taskkill").args(["/PID", &id, "/T", "/F"]).stdout(Stdio::null()).stderr(Stdio::null()).status();
    });
    exit(dsh.wait().ok().and_then(|status| status.code()).unwrap_or(1));
}

fn link(at: &Path, to: &Path) {
    let _ = Command::new("cmd")
        .args(["/C", "mklink", "/J"])
        .arg(at)
        .arg(to)
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status();
}
