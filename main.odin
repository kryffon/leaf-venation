package main

import "core:fmt"
import "core:math"
import "core:math/rand"
import rl "vendor:raylib"

RADIUS :: 6
MAX_AUXIMS_PER_REGION :: 10
AUXIMITY :: 20

Region :: struct {
	// control if grow or not
	growing: bool,
	area:    rl.Rectangle,
	auxims:  [dynamic]rl.Vector2,
}

Vein :: struct {
	position, direction: rl.Vector2,
}

GameState :: struct {
	running: bool,
	veins:   [dynamic]Vein,
	regions: [dynamic]Region,
}

game: GameState

spray_valid_auxims :: proc() {
	for &region in game.regions {
		if region.growing {
			for len(region.auxims) < MAX_AUXIMS_PER_REGION {
				area := region.area
				new_auxim_pos := rl.Vector2 {
					rand.float32_uniform(area.x, area.x + area.width),
					rand.float32_uniform(area.y, area.y + area.height),
				}
				append(&region.auxims, new_auxim_pos)
			}
		}

		#reverse for auxim, i in region.auxims {
			found := false
			for &vein in game.veins {
				if rl.Vector2Distance(auxim, vein.position) <= AUXIMITY {
					found = true
					break
				}
			}
			if found do unordered_remove(&region.auxims, i)
		}
	}
}

calculate_growth_direction :: proc() {
	if len(game.veins) == 0 do return
	// set all direction to 0
	for &vein in game.veins {
		vein.direction = {0, 0}
	}

	// for each auxim, find closent vein and add its normalized direction
	for &region in game.regions {
		for &auxim in region.auxims {
			best_vein: ^Vein = &game.veins[0]
			best_distance: f32 = rl.Vector2Distance(auxim, best_vein.position)

			for &vein in game.veins {
				if rl.Vector2Distance(auxim, vein.position) < best_distance {
					best_vein = &vein
					best_distance = rl.Vector2Distance(auxim, vein.position)
				}
			}

			best_vein.direction += rl.Vector2Normalize(auxim - best_vein.position)
		}
	}

	// for each vein normalize its final direction
	for &vein in game.veins {
		vein.direction = rl.Vector2Normalize(vein.direction)
	}
}

add_new_veins :: proc() {
	n := len(game.veins)
	for i in 0 ..< n {
		dir := game.veins[i].direction
		if dir.x == 0 && dir.y == 0 do continue
		new_vein_pos := game.veins[i].position + dir * 2 * RADIUS
		append(&game.veins, Vein{position = new_vein_pos})
	}
	// if n != len(game.veins) {
	// 	fmt.printfln("ADDED veins: %d", len(game.veins) - n)
	// }
}

reset_and_select_region :: proc(i: int) -> int {
	fmt.printfln("SWITCHED REGION to %d", i)
	width := f32(rl.GetScreenWidth())
	height := f32(rl.GetScreenHeight())

	{
		game.running = false
		clear(&game.veins)
		for &region in game.regions do delete(region.auxims)
		clear(&game.regions)
		append(&game.veins, Vein{position = rl.Vector2{width / 2, height * 9 / 10}})
	}

	switch i {
	case 0:
		append(&game.regions, Region{growing = true, area = rl.Rectangle{0, 0, width, height}})
	case 1:
		size := rl.Vector2{300, 300}
		append(
			&game.regions,
			Region{growing = true, area = get_rec({width * 1 / 8, height * 2 / 5}, size)},
			Region{growing = true, area = get_rec({width * 3 / 8, height * 1 / 5}, size)},
			Region{growing = true, area = get_rec({width * 5 / 8, height * 1 / 5}, size)},
			Region{growing = true, area = get_rec({width * 7 / 8, height * 2 / 5}, size)},
		)
	case 2:
		// large arcs, growing false
		append(&game.regions, Region{area = rl.Rectangle{0, 0, width, height}})
		auxims := &game.regions[0].auxims
		center := rl.Vector2{width / 2, height * 9 / 10}
		for radius := f32(20); radius < width / 2 - 50; radius += 20 {
			for angle := f32(0); angle <= 180; angle += 1 {
				rad := -rl.DEG2RAD * angle
				noise := rand.float32() * 0.01 * radius
				position := center + (radius + noise) * rl.Vector2{math.cos(rad), math.sin(rad)}
				append(auxims, position)
			}
		}
	}
	spray_valid_auxims()
	return 3
}

get_rec :: proc(center, size: rl.Vector2) -> rl.Rectangle {
	return {x = center.x - size.x / 2, y = center.y - size.y / 2, width = size.x, height = size.y}
}

main :: proc() {
	rl.InitWindow(1600, 900, "Leaf Venation")
	defer rl.CloseWindow()
	rl.SetTargetFPS(60)

	region_id: int
	total_regions := reset_and_select_region(region_id)

	for !rl.WindowShouldClose() {
		if rl.IsKeyPressed(.SPACE) do game.running = !game.running
		if rl.IsKeyPressed(.LEFT) {
			region_id -= 1
			reset_and_select_region(region_id % total_regions)
		} else if rl.IsKeyPressed(.RIGHT) {
			region_id += 1
			reset_and_select_region(region_id % total_regions)
		}

		if game.running {
			spray_valid_auxims()
			calculate_growth_direction()
			add_new_veins()
		}

		rl.BeginDrawing()
		rl.ClearBackground(rl.BLACK)

		for &region in game.regions {
			if len(region.auxims) == 0 do continue
			rl.DrawRectangleLinesEx(region.area, 1, rl.YELLOW)
			for auxim in region.auxims {
				rl.DrawCircleV(auxim, RADIUS, rl.RED)
				rl.DrawCircleLinesV(auxim, AUXIMITY, rl.RED)
			}
		}
		for vein in game.veins {
			rl.DrawCircleV(vein.position, RADIUS, rl.WHITE)
			rl.DrawCircleV(vein.position, RADIUS / 2, rl.BLACK)
		}

		rl.EndDrawing()
	}

	{
		// delete
		delete(game.veins)
		for &region in game.regions do delete(region.auxims)
		delete(game.regions)
	}
}

