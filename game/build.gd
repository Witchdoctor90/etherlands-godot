extends RefCounted
## What kind of build this is.


## The trainer exists only in a debug build made with the "trainer" feature (see the CI
## workflow), or when the game runs from the editor. A release export never has it.
static func trainer() -> bool:
	return OS.is_debug_build() and (OS.has_feature("trainer") or OS.has_feature("editor"))
