extends RefCounted

## Mutable state handed from one ship step to the next.
## Steps never talk to each other directly: each reads/writes this object.

var target: String = ""
var project_path: String = ""   # globalized res://
var output_path: String = ""    # final artifact destination (job.path)
var zip_path: String = ""       # produced by the zip step, read by the upload step
var upload_url: String = ""     # required upload target, provided by upload ticket step
var upload_ticket_id: String = ""  # ticket id from the same response, used to start jobs later

var warnings: PackedStringArray = PackedStringArray()
var cancelled: bool = false

## When true, steps must not wait for process_frame (no frames are pumped
## during a blocking headless export).
var run_synchronously: bool = false
