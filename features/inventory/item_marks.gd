class_name ItemMarks
extends RefCounted
## The marks the player sees on the bag's cards: "New" on an item that came in and was not looked
## at yet, and the lock (Genshin's) on a piece he keeps: Inventory neither sells nor drops a locked
## one. Inventory owns one (Inventory.marks) and clears both when the last of an item goes.

signal changed

var _new: Dictionary[StringName, bool] = {}
var _locked: Dictionary[StringName, bool] = {}


func is_new(item: StringName) -> bool:
	return _new.has(item)


func mark_new(item: StringName) -> void:
	_new[item] = true


## The player looked at the item: its "New" mark goes (no changed signal: nothing else moves).
func mark_seen(item: StringName) -> void:
	_new.erase(item)


func is_locked(item: StringName) -> bool:
	return _locked.has(item)


## Locks the item, or frees it.
func toggle_lock(item: StringName) -> void:
	if is_locked(item):
		_locked.erase(item)
	else:
		_locked[item] = true

	changed.emit()


func clear() -> void:
	_new.clear()
	_locked.clear()


## The last of the item left the bag.
func forget(item: StringName) -> void:
	_new.erase(item)
	_locked.erase(item)
