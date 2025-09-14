package main

import "core:os"
import "src/container"
import "src/cli"

// Main function
main :: proc() {
	container.init_container_manager()
	container.load_all_containers()
	cli.handle_command(os.args)
}