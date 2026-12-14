extends RefCounted
class_name Individual

var genes: PackedInt32Array
var fitness: float = 0.0
var color: Color = Color.WHITE
var reached_target: bool = false


func _init(p_genes: PackedInt32Array = PackedInt32Array()):
	genes = p_genes.duplicate()


func clone() -> Individual:
	var copy = Individual.new(genes)
	copy.fitness = fitness
	copy.color = color
	copy.reached_target = reached_target
	return copy