extends Control

const Game = preload("res://watch.gd")
const Items = preload("res://items.gd")
@onready var game := get_parent() as Game
@onready var panel: ColorRect = %Panel
@onready var search: LineEdit = %Search
@onready var category: OptionButton = %Category
@onready var catalog: ItemList = %Catalog
@onready var add_button: Button = %Add
@onready var level_button: Button = %Level


const FILTERS := ["全部", "武器", "核心", "机制", "属性", "已持有"]

func _ready() -> void:
	for label in FILTERS:
		category.add_item(label)
	%Language.pressed.connect(game.switch_language)
	%Language.visible = game.phase == Game.Phase.TITLE
	%Open.pressed.connect(open_panel)
	%Resume.pressed.connect(close_panel)
	search.text_changed.connect(func(_query): refresh_catalog())
	category.item_selected.connect(func(_index): refresh_catalog())
	catalog.item_selected.connect(func(_index): refresh_details())
	add_button.pressed.connect(take_selected)
	level_button.pressed.connect(level_up)
	%Restart.pressed.connect(restart_run)
	%Boss1.pressed.connect(func(): game.dev_jump_to_boss(1); refresh_details())
	%Boss2.pressed.connect(func(): game.dev_jump_to_boss(2); refresh_details())
	%Boss3.pressed.connect(func(): game.dev_jump_to_boss(3); refresh_details())
	if get_tree().has_meta("open_dev_panel"):
		get_tree().remove_meta("open_dev_panel")
		open_panel()
	elif "--dev" in OS.get_cmdline_user_args():
		open_panel()


func _process(_delta: float) -> void:
	%Language.visible = not panel.visible and (game.phase == Game.Phase.TITLE or game.menu_open)
	%Open.visible = not panel.visible and game.phase != Game.Phase.TITLE and not game.menu_open


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.physical_keycode == KEY_F2 or (panel.visible and event.physical_keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		if panel.visible: close_panel()
		else: open_panel()


func open_panel() -> void:
	get_tree().paused = true
	panel.show()
	%Open.hide()
	refresh_catalog()
	search.grab_focus()


func close_panel() -> void:
	panel.hide()
	%Open.show()
	get_tree().paused = false


func restart_run() -> void:
	get_tree().set_meta("open_dev_panel", true)
	close_panel()
	get_tree().reload_current_scene()


func selected_id() -> int:
	var selected := catalog.get_selected_items()
	return -1 if selected.is_empty() else int(catalog.get_item_metadata(selected[0]))


func refresh_catalog() -> void:
	var previous := selected_id()
	var selected := 0
	catalog.clear()
	var tab: String = FILTERS[category.selected]
	var query := search.text.strip_edges()
	for id: int in Items.CARDS:
		var title := tr(Items.CARDS[id][0])
		if not query.is_empty() and not title.containsn(query) and not str(Items.CARDS[id][0]).containsn(query) and str(id) != query: continue
		if tab == "已持有":
			if not game.owned.has(id): continue
		elif tab != "全部" and not Items.type_label(id).begins_with(tab): continue
		var index := catalog.add_item(title + ("　✓" if game.owned.has(id) else ""))
		catalog.set_item_metadata(index, id)
		if id == previous: selected = index
	if catalog.item_count > 0:
		catalog.select(selected)
		catalog.ensure_current_is_visible()
	refresh_details()


func refresh_details() -> void:
	var id := selected_id()
	var ended := game.phase in [Game.Phase.DEFEAT, Game.Phase.VICTORY]
	var reward := game.phase == Game.Phase.REWARD
	var weapons := PackedStringArray([tr("手枪")])
	for weapon_id: int in game.weapon_cooldowns:
		if weapon_id != 0: weapons.append(tr(Items.CARDS[weapon_id][0]))
	%Status.text = tr("第 %d 层　等级 %d　·　武器 %d/%d　%s") % [game.stage, game.level, weapons.size(), Items.WEAPON_LIMIT, " · ".join(weapons)]
	level_button.disabled = game.phase != Game.Phase.PLAY or game.boss != null
	level_button.text = "首领战中" if game.boss != null else "只升一级"
	add_button.disabled = ended or not game.can_grant(id) or (reward and Items.tier(id) != 2)
	add_button.text = "领取奖励" if reward else ("选取并升级" if game.phase == Game.Phase.LEVEL else "添加道具")
	if id == -1:
		%Title.text = "没有匹配的道具"
		%Type.text = ""
		%Description.text = ""
		return
	var data: Array = Items.CARDS[id]
	%Title.text = data[0]
	%Type.text = "%s　·　%s" % [tr(Items.TIERS[Items.tier(id)]), " · ".join(Array(Items.type_label(id).split(" · ")).map(func(part): return tr(part)))]
	%Description.text = "\n".join(data.slice(1).map(func(line): return tr(line)))
	if game.owned.has(id): add_button.text = "已持有"
	elif not game.can_grant(id): add_button.text = "武器位已满"
	elif ended: add_button.text = "本局已结束"
	elif reward and Items.tier(id) != 2: add_button.text = "奖励限传说"


func take_selected() -> void:
	var id := selected_id()
	if not panel.visible or add_button.disabled or not game.can_grant(id): return
	if game.phase in [Game.Phase.LEVEL, Game.Phase.REWARD]:
		game.claim_card(id)
	else:
		game.grant(id)
	refresh_catalog()


func level_up() -> void:
	if not panel.visible or level_button.disabled: return
	game.complete_level()
	refresh_details()
