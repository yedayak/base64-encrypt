### base64-encrypt
An interactive "encrypt" as you go tool. Run and type your secret text,
and it will be encrypted on the fly in the terminal. Once you finish,
press Enter and copy your encrypted text.

## Building
Requirements:
- zig==0.16.0, download from https://ziglang.org/download/
- Linux (or other posix systems, untested)

In the directory, run `zig build`, the binary will be in `./zig-out/bin/b64-encrypt`

## Possible improvements:
- Actually handle non-ascii correctly and fix the UX for it (RTL too maybe)
- cool animation when encrypting
- Testing on non-linux posix / Windows
