extends Node
## The one place that knows about advertising. For now it shows a test window.
## A real provider only has to replace show_ad(); `done` gets true when the reward was earned.

var ui


func show_ad(_kind: String, done: Callable) -> void:
	ui.test_ad(done)
