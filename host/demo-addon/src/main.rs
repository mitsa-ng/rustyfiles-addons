//! The smallest add-on: one page on 127.0.0.1, its address on stdout, gone when stdin closes.
//! The workflow that builds rustyfiles starts the app with this in a tab and takes a picture.
use std::io::{Read, Write};
use std::net::TcpListener;

const PAGE: &str = "<!doctype html><html><head><meta charset=\"utf-8\"><title>Demo</title></head>\
<body style=\"margin:0;display:grid;place-items:center;height:100vh;background:#0a7d3c;color:#fff;\
font:700 56px system-ui,sans-serif\"><div id=\"mark\">ADD-ON PAGE OK</div></body></html>";

fn main() {
    let listener = TcpListener::bind("127.0.0.1:0").expect("a free port");
    println!("http://127.0.0.1:{}/", listener.local_addr().expect("the port").port());
    std::thread::spawn(|| {
        let mut sink = [0u8; 64];
        let mut input = std::io::stdin();
        while matches!(input.read(&mut sink), Ok(read) if read > 0) {}
        std::process::exit(0);
    });
    for stream in listener.incoming() {
        let Ok(mut stream) = stream else { continue };
        let mut request = [0u8; 2048];
        let _ = stream.read(&mut request);
        let _ = write!(stream, "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{PAGE}", PAGE.len());
    }
}
