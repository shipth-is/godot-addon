extends RefCounted

## Mutable state handed from one ship step to the next.
## Steps never talk to each other directly: each reads/writes this object.

var target: String = ""
var project_path: String = ""   # globalized res://
var output_path: String = ""    # final artifact destination (job.path)
var zip_path: String = ""       # produced by the zip step, read by the upload step
var upload_url: String = ""     # written by steps; empty means mock upload

var warnings: PackedStringArray = PackedStringArray()
var cancelled: bool = false
