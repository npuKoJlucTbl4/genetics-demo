
extends Node3D
class_name TargetButton

@onready var area: Area3D = $Area3D

var bodies_inside: Array[Node3D] = []
var time_inside: float = 0.0


func _ready():
    area.body_entered.connect(_on_body_entered)
    area.body_exited.connect(_on_body_exited)


func _physics_process(delta):
    if not bodies_inside.is_empty():
        time_inside += delta


func _on_body_entered(body: Node3D):
    if not bodies_inside.has(body):
        bodies_inside.append(body)


func _on_body_exited(body: Node3D):
    bodies_inside.erase(body)


func is_body_inside(body: Node3D) -> bool:
    return bodies_inside.has(body)


func reset_tracking():
    bodies_inside.clear()
    time_inside = 0.0
