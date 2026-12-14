extends RefCounted

var burn_remaining := 0.0
var burn_tick_remaining := 1.0
var burn_damage := 0
var slow_remaining := 0.0
var slow_fraction := 0.0


func apply(effect: WeaponHit) -> void:
	if effect.burn_damage_per_second > 0 and effect.burn_seconds > 0.0:
		if burn_remaining <= 0.0:
			burn_tick_remaining = 1.0
			burn_damage = 0
		burn_damage = maxi(burn_damage, effect.burn_damage_per_second)
		burn_remaining = maxf(burn_remaining, effect.burn_seconds)

	apply_slow(effect)


func apply_slow(effect: WeaponHit) -> void:
	if effect.slow_fraction > 0.0 and effect.slow_seconds > 0.0:
		slow_fraction = maxf(slow_fraction, effect.slow_fraction)
		slow_remaining = maxf(slow_remaining, effect.slow_seconds)


func advance(delta: float) -> int:
	slow_remaining = maxf(0.0, slow_remaining - delta)
	if is_zero_approx(slow_remaining):
		slow_remaining = 0.0
		slow_fraction = 0.0

	if burn_remaining <= 0.0:
		return 0

	burn_tick_remaining -= minf(delta, burn_remaining)
	burn_remaining = maxf(0.0, burn_remaining - delta)

	var damage_due := 0
	while burn_tick_remaining <= 0.000001:
		damage_due += burn_damage
		burn_tick_remaining += 1.0

	return damage_due
