class_name ItemData
extends Resource

@export_group("Identificação e Monólogo")
@export var item_name: String = "Canned Food"
## Frase exibida quando o jogador olha para o item no chão
@export var world_look_text: String = "A dented tin of food. Still sealed."
## Frase exibida ao selecionar este item no scroll do inventário
@export var inventory_select_text: String = "Canned beans. Cold, but edible."
## Frase exibida ao consumir o item
@export var consume_text: String = "I forced down the cold beans."

@export_group("Impacto nas Barras (-100 a +100)")
@export var food_change: float = 0.0
@export var hydration_change: float = 0.0
@export var energy_change: float = 0.0
@export var warmth_change: float = 0.0
@export var radiation_change: float = 0.0

@export_group("Comportamento")
@export var is_consumable: bool = true

@export_group("Visual na Mão")
@export var hand_model_scene: PackedScene
## Ajuste o tamanho do objeto na mão direto no Inspector do .tres
@export var hand_scale: Vector3 = Vector3(0.25, 0.25, 0.25)
@export var hand_offset: Vector3 = Vector3(0.28, -0.24, -0.45)
@export var hand_rotation_deg: Vector3 = Vector3(0.0, -20.0, 0.0)
