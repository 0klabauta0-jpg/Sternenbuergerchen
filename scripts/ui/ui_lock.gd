class_name UiLock
extends RefCounted
## Sperrt ein Bedienelement und nennt den Grund im Tooltip.
## Gesperrt: BaseButton.disabled (auch OptionButton, CheckBox), SpinBox.editable = false, LineEdit.editable = false.
## Den normalen Tooltip merkt sich die Funktion in "ui_tip_normal"; ungesperrt kommt er zurueck.

const META_TIP_NORMAL := "ui_tip_normal"
const META_LOCKED := "ui_locked"


static func set_locked(control: Control, locked: bool, reason: String) -> void:
	if control == null:
		return
	var was_locked: bool = bool(control.get_meta(META_LOCKED, false))
	if locked and not was_locked:
		control.set_meta(META_TIP_NORMAL, control.tooltip_text)
	_apply_lock_state(control, locked)
	if locked:
		control.tooltip_text = reason
		control.set_meta(META_LOCKED, true)
	else:
		if was_locked:
			control.tooltip_text = String(control.get_meta(META_TIP_NORMAL, ""))
		control.set_meta(META_LOCKED, false)


## Setzt den normalen Tooltip. Ist das Element gerade gesperrt, bleibt der Grund sichtbar.
static func set_normal_tip(control: Control, tip: String) -> void:
	if control == null:
		return
	control.set_meta(META_TIP_NORMAL, tip)
	if not bool(control.get_meta(META_LOCKED, false)):
		control.tooltip_text = tip


static func is_locked(control: Control) -> bool:
	return control != null and bool(control.get_meta(META_LOCKED, false))


static func _apply_lock_state(control: Control, locked: bool) -> void:
	if control is BaseButton:
		(control as BaseButton).disabled = locked
	elif control is SpinBox:
		(control as SpinBox).editable = not locked
	elif control is LineEdit:
		(control as LineEdit).editable = not locked
