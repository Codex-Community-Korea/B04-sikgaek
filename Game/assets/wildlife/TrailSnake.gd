extends Node3D
## Positive local X is the direction of travel. Place the origin at the head.
@export var crawl_cycles: int = 2
@export var move_forward := true
@onready var player: AnimationPlayer = find_children("*", "AnimationPlayer", true, false)[0]

func _ready() -> void:
    for key in ["Slither", "CoilUp", "Coiled"]:
        player.get_animation(key).loop_mode = Animation.LOOP_NONE
    while is_inside_tree():
        for i in range(crawl_cycles):
            player.play("Slither")
            await player.animation_finished
        player.play("CoilUp")
        await player.animation_finished
        player.play("Coiled")
        await player.animation_finished
        player.play_backwards("CoilUp")
        await player.animation_finished

func _process(delta: float) -> void:
    if move_forward and player.current_animation == "Slither":
        translate_object_local(Vector3.RIGHT * 0.313 * delta)
