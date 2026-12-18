# Local upload server (manual testing only)

Zero-dependency Node.js server that saves an uploaded file into `tools/uploads/`.

Run:

```sh
node tools/upload_server.js          # listens on http://localhost:8080
PORT=9000 node tools/upload_server.js
UPLOAD_KBPS=2000 node tools/upload_server.js   # throttle: ~20 MiB in 10s
```

`UPLOAD_KBPS` (default `0` = unlimited) slows the incoming stream with backpressure, so the client's upload really takes longer.

Upload a zip:

```sh
curl -F "file=@game.zip" http://localhost:8080/upload
```

Success response: `{"ok":true,"filename":"game.zip","bytes":12345}`

Files are written to `tools/uploads/`, resolved relative to this script, with any path stripped from the client-supplied filename. Repeat uploads overwrite. No zip validation is performed. Requests larger than 100 MiB are rejected.
