extends SceneTree
## Saves stills of the Windline Ropeway ride (scripts/story/ropeway_ride.gd) for checking it by eye.
## xvfb-run -a godot --path . -s tools/ride_frames.gd -- OUT_DIR [up|down]

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://ride"
	DirAccess.make_dir_recursive_absolute(out)
	var ride := RopewayRide.new()
	ride.up = args.size() < 2 or args[1] != "down"
	ride.player_tex = load("res://assets/overworld/people/player.png")
	ride.partner_tex = load("res://assets/overworld/people/kratos.png")
	root.add_child(ride)
	ride.set_process(false)
	for at in [0.6, 1.6, 2.6, 3.6, 4.6, 5.6, 6.6, 7.6, 8.4]:
		ride.t = at
		ride.queue_redraw()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("ride_%s_%02d.png" % ["up" if ride.up else "down", int(at * 10)]))
	quit()
