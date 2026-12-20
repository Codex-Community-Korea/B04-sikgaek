extends Node3D
## Each creature faces local +X. Native animation clips are in place.
@export var move_forward := false
@export var travel_limit := 4.0
@onready var player: AnimationPlayer = find_children("*","AnimationPlayer",true,false)[0]
var speed := 0.0
var distance := 0.0
const SPEEDS = {"Scurry":1.3, "Hop":0.42, "Flutter":0.7, "Leap":2.7, "Charge":3.4}

func _ready() -> void:
    var sequence: Array = {
        "WaterDeer":["Idle","Alert","Run","Leap","Run"],
        "Boar":["Idle","Sniff","Run","Charge","Charge"],
        "Sparrow":["Idle","Peck","Hop","Flutter"],
        "Chipmunk":["Idle","Scurry","Scurry","Scurry"]
    }[str(get_child(0).name)]
    while is_inside_tree():
        for clip in sequence:
            speed = float(SPEEDS.get(clip,0.0))
            if clip == "Run":
                speed = 2.6 if get_child(0).name == "WaterDeer" else 2.0
            player.play(clip,0.06)
            await player.animation_finished

func _process(delta: float) -> void:
    if move_forward and distance < travel_limit:
        var step := minf(speed*delta, travel_limit-distance)
        translate_object_local(Vector3.RIGHT*step)
        distance += step
        if distance >= travel_limit:
            player.play("Idle")
            player.pause()
            set_process(false)
