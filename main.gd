
extends Node3D

@export var body_scene: PackedScene
@export var button_scene: PackedScene

@export var start_marker_path: NodePath = ^"StartMarker"
@export var target_marker_path: NodePath = ^"ButtonMarkers/Marker1"

var genetic_algorithm: GeneticAlgorithm

var agent: TrainingBody
var target: TargetButton

var start_marker: Marker3D
var target_marker: Marker3D

var best_ever: Individual

var population_size: int
var gene_count: int
var max_generations: int

var command_duration: float

var progress_multiplier: float
var hold_reward_per_second: float
var end_bonus: float

var game_speed: float = 1.0
var speed_options: Array[float] = [0.0, 1.0, 3.0, 5.0]
var speed_index: int = 1

var config := ConfigFile.new()


# Загрузка конфигурации
func load_config() -> bool:
	var config_path: String

	if OS.has_feature("editor"):
		config_path = "res://Config/training.cfg"
	else:
		config_path = OS.get_executable_path().get_base_dir().path_join(
			"training.cfg"
		)

	var error = config.load(config_path)

	if error != OK:
		push_error("Не удалось загрузить конфигурацию: " + config_path)
		return false

	return true


# Применение параметров конфигурации
func apply_config():
	population_size = config.get_value(
		"training", "population_size", 12
	)

	gene_count = config.get_value(
		"training", "gene_count", 30
	)

	max_generations = config.get_value(
		"training", "max_generations", 100
	)

	command_duration = config.get_value(
		"physics", "command_duration", 0.2
	)

	progress_multiplier = config.get_value(
		"fitness", "progress_multiplier", 10.0
	)

	hold_reward_per_second = config.get_value(
		"fitness", "hold_reward_per_second", 20.0
	)

	end_bonus = config.get_value(
		"fitness", "end_bonus", 100.0
	)

	# Параметры генетического алгоритма
	genetic_algorithm.population_size = population_size
	genetic_algorithm.gene_count = gene_count

	genetic_algorithm.mutation_rate = config.get_value(
		"genetic_algorithm", "mutation_rate", 0.05
	)

	genetic_algorithm.elite_count = config.get_value(
		"genetic_algorithm", "elite_count", 1
	)

	genetic_algorithm.tournament_size = config.get_value(
		"genetic_algorithm", "tournament_size", 3
	)

	# Физика
	agent.impulse_strength = config.get_value(
		"physics", "impulse_strength", 4.5
	)

	# Скорость симуляции
	game_speed = config.get_value(
		"simulation", "time_scale", 1.0
	)

	if game_speed <= 0.0:
		game_speed = 1.0

	speed_index = speed_options.find(game_speed)

	if speed_index < 1:
		speed_index = 1
		game_speed = speed_options[speed_index]

	Engine.time_scale = game_speed

func get_best_save_path() -> String:
	if OS.has_feature("editor"):
		return "res://Saved/best_individual.cfg"

	return OS.get_executable_path().get_base_dir().path_join(
		"Saved/best_individual.cfg"
	)

func save_best_individual(individual: Individual):
	var save_path = get_best_save_path()

	var directory = save_path.get_base_dir()

	if directory.begins_with("res://"):
		directory = ProjectSettings.globalize_path(directory)

	var error = DirAccess.make_dir_recursive_absolute(directory)

	if error != OK:
		push_error("Не удалось создать папку для сохранения")
		return

	var save_config = ConfigFile.new()

	save_config.set_value(
		"individual",
		"genes",
		individual.genes
	)

	save_config.set_value(
		"individual",
		"fitness",
		individual.fitness
	)

	save_config.set_value(
		"individual",
		"color",
		individual.color
	)

	save_config.set_value(
		"individual",
		"reached_target",
		individual.reached_target
	)

	error = save_config.save(save_path)

	if error != OK:
		push_error("Не удалось сохранить лучшую особь")
	else:
		print("Новый рекорд сохранён!")

func load_best_individual() -> Individual:
	var save_path = get_best_save_path()

	if not FileAccess.file_exists(save_path):
		return null

	var save_config = ConfigFile.new()

	var error = save_config.load(save_path)

	if error != OK:
		push_warning("Сохранение особи повреждено или недоступно")
		return null

	var genes = save_config.get_value(
		"individual",
		"genes",
		PackedInt32Array()
	)

	if typeof(genes) != TYPE_PACKED_INT32_ARRAY or genes.size() < 2:
		push_warning("Некорректный геном сохранённой особи")
		return null

	for gene in genes:
		if gene < 0 or gene > 4:
			push_warning("В сохранённом геноме обнаружена неизвестная команда")
			return null

	var individual = Individual.new(genes)

	individual.fitness = save_config.get_value(
		"individual",
		"fitness",
		0.0
	)

	individual.color = save_config.get_value(
		"individual",
		"color",
		Color.WHITE
	)

	individual.reached_target = save_config.get_value(
		"individual",
		"reached_target",
		false
	)

	print("Загружена сохранённая особь!")
	print("Fitness: ", individual.fitness)
	print("Количество генов: ", individual.genes.size())
	print("Цвет: ", individual.color)

	return individual

func _ready():
	if not load_config():
		return

	start_marker = get_node_or_null(start_marker_path) as Marker3D
	target_marker = get_node_or_null(target_marker_path) as Marker3D

	if start_marker == null or target_marker == null:
		push_error("Не удалось найти StartMarker или TargetMarker")
		return

	create_objects()

	genetic_algorithm = GeneticAlgorithm.new()

	apply_config()

	await get_tree().physics_frame

	# Проверяем сохранённую особь
	best_ever = load_best_individual()

	if best_ever != null:
		print("Запуск демонстрации сохранённой особи")
		await demonstrate_best()
	else:
		print("Сохранённая особь не найдена. Запуск обучения.")
		await start_training()


# Управление симуляцией
func _input(event):
	if event.is_action_pressed("ui_cancel"):
		toggle_pause()

	if event.is_action_pressed("ui_page_down"):
		change_speed(-1)

	if event.is_action_pressed("ui_page_up"):
		change_speed(1)


# Пауза
func toggle_pause():
	if Engine.time_scale == 0.0:
		Engine.time_scale = game_speed
	else:
		game_speed = Engine.time_scale
		Engine.time_scale = 0.0


# Изменение скорости
func change_speed(direction: int):
	speed_index = clampi(
		speed_index + direction,
		1,
		speed_options.size() - 1
	)

	game_speed = speed_options[speed_index]
	Engine.time_scale = game_speed

	print("Скорость: ", game_speed)


# Создание кубика и кнопки
func create_objects():
	agent = body_scene.instantiate() as TrainingBody
	add_child(agent)

	target = button_scene.instantiate() as TargetButton
	add_child(target)

	target.global_position = target_marker.global_position


# Запуск обучения
func start_training():
	genetic_algorithm.create_population()

	for generation in range(max_generations):

		# Оценка всех особей
		for individual in genetic_algorithm.population:
			individual.fitness = await evaluate_individual(individual)

			# Проверка нового рекорда
			if best_ever == null or individual.fitness > best_ever.fitness:
				best_ever = individual.clone()
				save_best_individual(best_ever)

		# Сортировка по приспособленности
		genetic_algorithm.population.sort_custom(
			func(a: Individual, b: Individual):
				return a.fitness > b.fitness
		)

		# Вывод статистики
		print_generation_stats(generation + 1)

		# Создание следующего поколения
		if generation < max_generations - 1:
			genetic_algorithm.create_next_generation()

	print("Обучение завершено!")
	print("Лучший результат: ", snappedf(best_ever.fitness, 0.01))

	await demonstrate_best()


# Расстояние от кубика до кнопки по горизонтали
func get_distance_to_target() -> float:
	var agent_pos = Vector2(
		agent.global_position.x,
		agent.global_position.z
	)

	var target_pos = Vector2(
		target.global_position.x,
		target.global_position.z
	)

	return agent_pos.distance_to(target_pos)


# Оценка одной особи
func evaluate_individual(individual: Individual) -> float:

	agent.set_individual_color(individual.color)
	# Возвращаем кубик в исходное положение
	agent.reset_body(start_marker.global_position)

	# Сбрасываем статистику кнопки
	target.reset_tracking()

	# Сбрасываем признак достижения цели
	individual.reached_target = false

	# Даём физике обновить положение
	await get_tree().physics_frame

	var start_distance = get_distance_to_target()

	# Выполнение генома
	for command in individual.genes:
		agent.execute_command(command)

		await get_tree().create_timer(command_duration).timeout

	# Последнее обновление физики
	await get_tree().physics_frame

	var final_distance = get_distance_to_target()

	# Награда за приближение к кнопке
	var fitness = (
		start_distance - final_distance
	) * progress_multiplier

	# Награда за нахождение в зоне
	fitness += target.time_inside * hold_reward_per_second

	# Проверяем финальное положение
	individual.reached_target = target.is_body_inside(agent)

	if individual.reached_target:
		fitness += end_bonus

	return fitness


# Демонстрация лучшей найденной особи
func demonstrate_best():
	agent.set_individual_color(best_ever.color)

	agent.reset_body(start_marker.global_position)
	target.reset_tracking()

	await get_tree().physics_frame

	for command in best_ever.genes:
		agent.execute_command(command)

		await get_tree().create_timer(command_duration).timeout


# Вывод статистики поколения
func print_generation_stats(generation: int):
	var best = genetic_algorithm.population[0]
	var worst = genetic_algorithm.population[-1]

	var total_fitness = 0.0
	var successful = 0

	for individual in genetic_algorithm.population:
		total_fitness += individual.fitness

		if individual.reached_target:
			successful += 1

	var average = total_fitness / genetic_algorithm.population.size()

	print("\n========== ПОКОЛЕНИЕ ", generation, " ==========")
	print("Лучший fitness: ", snappedf(best.fitness, 0.01))
	print("Средний fitness: ", snappedf(average, 0.01))
	print("Худший fitness: ", snappedf(worst.fitness, 0.01))
	print("Достигли цели: ", successful, " / ", genetic_algorithm.population.size())
	print("Рекорд: ", snappedf(best_ever.fitness, 0.01))
	print("====================================\n")
