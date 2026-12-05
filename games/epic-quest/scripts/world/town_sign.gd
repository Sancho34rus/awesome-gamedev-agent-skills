class_name TownSign
extends Node3D
## Wooden signpost in a town: a board with the name of the shop/service on both
## sides, readable from across the square. Also listed on the minimap and the
## world map (group "town_signs").

var title := ""
var subtitle := ""
var accent := Color(1.0, 0.82, 0.4)

const BOARD_W := 2.5
const BOARD_H := 1.05
const POST_H := 2.9


static func create(p_title: String, p_subtitle: String, p_accent: Color) -> TownSign:
	var s := TownSign.new()
	s.title = p_title
	s.subtitle = p_subtitle
	s.accent = p_accent
	return s


func _ready() -> void:
	add_to_group(&"town_signs")
	var wood := MeshKit.material(Color(0.42, 0.27, 0.15), 0.0, 0.85)
	var dark := MeshKit.material(Color(0.25, 0.16, 0.09), 0.0, 0.9)
	var post := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.2, POST_H, 0.2)
	post.mesh = pm
	post.material_override = dark
	post.position.y = POST_H * 0.5
	add_child(post)
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(BOARD_W, BOARD_H, 0.12)
	board.mesh = bm
	board.material_override = wood
	board.position.y = POST_H - BOARD_H * 0.5 - 0.05
	add_child(board)
	var trim := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(BOARD_W + 0.16, 0.1, 0.16)
	trim.mesh = tm
	trim.material_override = dark
	trim.position.y = POST_H - 0.02
	add_child(trim)
	for side in [1.0, -1.0]:
		var holder := Node3D.new()
		holder.position = Vector3(0, board.position.y, 0.075 * side)
		holder.rotation.y = 0.0 if side > 0.0 else PI
		add_child(holder)
		var t := _label(title, 72, accent)
		t.position.y = 0.17
		holder.add_child(t)
		var st := _label(subtitle, 40, Color(0.96, 0.92, 0.82))
		st.position.y = -0.24
		holder.add_child(st)
	# the post blocks like a real one; the board is above head height
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.16
	cyl.height = POST_H
	cs.shape = cyl
	cs.position.y = POST_H * 0.5
	body.add_child(cs)
	add_child(body)


func _label(text: String, size: int, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 10
	l.outline_modulate = Color(0.12, 0.07, 0.03)
	l.modulate = col
	l.pixel_size = 0.0042
	l.double_sided = false
	l.width = BOARD_W / l.pixel_size * 0.92
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.visibility_range_end = 60.0
	return l
