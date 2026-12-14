
extends RigidBody3D
class_name TrainingBody

@export var impulse_strength: float = 2.0

@onready var visual: CSGShape3D = $CSGBox3D

var visual_shader: ShaderMaterial


func _ready():
    if visual.material is ShaderMaterial:
        visual_shader = visual.material.duplicate() as ShaderMaterial
        visual.material = visual_shader


func set_individual_color(new_color: Color):
    if visual_shader != null:
        visual_shader.set_shader_parameter("color", new_color)
    else:
        var material = visual.material

        if material is StandardMaterial3D:
            var unique_material = material.duplicate() as StandardMaterial3D
            unique_material.albedo_color = new_color
            visual.material = unique_material
        else:
            var new_material = StandardMaterial3D.new()
            new_material.albedo_color = new_color
            visual.material = new_material

# Выполнение одной команды генома
func execute_command(command: int):
    var direction = Vector3.ZERO

    match command:
        0: # Вперёд
            direction = Vector3.FORWARD

        1: # Назад
            direction = Vector3.BACK

        2: # Влево
            direction = Vector3.LEFT

        3: # Вправо
            direction = Vector3.RIGHT

        4: # Стоять
            return

        _:
            return

    apply_central_impulse(direction * impulse_strength)


# Полный сброс физического состояния
func reset_body(start_position: Vector3):
    freeze = true

    global_position = start_position
    global_rotation = Vector3.ZERO

    linear_velocity = Vector3.ZERO
    angular_velocity = Vector3.ZERO

    sleeping = false
    freeze = false


func _physics_process(_delta):
    if Input.is_action_just_pressed("ui_up"):
        execute_command(0)

    if Input.is_action_just_pressed("ui_down"):
        execute_command(1)

    if Input.is_action_just_pressed("ui_left"):
        execute_command(2)

    if Input.is_action_just_pressed("ui_right"):
        execute_command(3)

    if Input.is_action_just_pressed("ui_accept"):
        execute_command(4)
