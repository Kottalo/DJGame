class_name Burst
extends Node2D
## 一团爆开的粒子（大分数、过线的时候）：从一点往四面八方喷、往下掉、淡掉。节点在 burst.tscn（粒子的样子在场景里调）。
## 放在画面的飘字层（Control）下面，坐标是那一层的坐标。放完自己删掉。


## 在 at 爆一次。color：粒子的颜色；amount：几个（0 = 场景里设的）；spread：喷多快（倍数）。
func fire(at: Vector2, color: Color, amount: int = 0, spread: float = 1.0) -> void:
	position = at
	var particles: CPUParticles2D = %Particles
	particles.color = color
	if amount > 0:
		particles.amount = amount
	particles.initial_velocity_min *= spread
	particles.initial_velocity_max *= spread
	particles.restart()
	particles.emitting = true
	get_tree().create_timer(particles.lifetime + 0.2).timeout.connect(queue_free)
