extends RefCounted
class_name GeneticAlgorithm

var population_size: int = 24
var gene_count: int = 40
var mutation_rate: float = 0.05
var elite_count: int = 1
var tournament_size: int = 3

var population: Array[Individual] = []

var rng = RandomNumberGenerator.new()


func _init():
    rng.randomize()

func create_random_color() -> Color:
    return Color.from_hsv(
		rng.randf(),
		0.75,
		1.0
	)

# Создание первого поколения
func create_population():
    population.clear()

    for i in range(population_size):
        var genes = PackedInt32Array()

        for j in range(gene_count):
            genes.append(rng.randi_range(0, 4))

        var individual = Individual.new(genes)
        individual.color = create_random_color()

        population.append(individual)


# Создание следующего поколения
func create_next_generation():
    if population.is_empty():
        return
    population.sort_custom(
        func(a: Individual, b: Individual):
            return a.fitness > b.fitness
    )

    var next_population: Array[Individual] = []

    # Элитизм
    for i in range(mini(elite_count, population.size())):
        next_population.append(population[i].clone())

    # Остальные особи
    while next_population.size() < population_size:
        var parent_a = select_parent()
        var parent_b = select_parent()

        var child_genes = crossover(parent_a.genes, parent_b.genes)

        mutate(child_genes)

        var child = Individual.new(child_genes)
        child.color = create_random_color()

        next_population.append(child)

    population = next_population


# Турнирный отбор
func select_parent() -> Individual:
    var best = population[rng.randi_range(0, population.size() - 1)]

    for i in range(tournament_size - 1):
        var candidate = population[rng.randi_range(0, population.size() - 1)]

        if candidate.fitness > best.fitness:
            best = candidate

    return best


# Одноточечное скрещивание
func crossover(a: PackedInt32Array, b: PackedInt32Array) -> PackedInt32Array:
    var child = PackedInt32Array()

    var point = rng.randi_range(1, gene_count - 1)

    for i in range(gene_count):
        if i < point:
            child.append(a[i])
        else:
            child.append(b[i])

    return child


# Мутация
func mutate(genes: PackedInt32Array):
    for i in range(genes.size()):
        if rng.randf() < mutation_rate:
            var new_gene = rng.randi_range(0, 4)

            while new_gene == genes[i]:
                new_gene = rng.randi_range(0, 4)

            genes[i] = new_gene