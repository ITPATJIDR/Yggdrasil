package cli

import "core:fmt"
import os "core:os"
import "../container"
import "../types"

handle_command :: proc(args: []string) {
	if len(args) < 2 {
		print_usage()
		return
	}
	
	command := args[1]
	
	switch command {
	case "create":
		if len(args) < 3 {
			fmt.println("Usage: yggdrasil create <container_id> [options]")
			return
		}
		container.create_container(args[1:])
	case "start":
		if len(args) < 3 {
			fmt.println("Usage: yggdrasil start <container_id>")
			return
		}
		container.start_container(args[2])
	case "stop":
		if len(args) < 3 {
			fmt.println("Usage: yggdrasil stop <container_id>")
			return
		}
		container.stop_container(args[2])
	case "ps":
		container.list_containers()
	case "delete":
		if len(args) < 3 {
			fmt.println("Usage: yggdrasil delete <container_id>")
			return
		}
		container.delete_container(args[2])
	case "exec":
		if len(args) < 4 {
			fmt.println("Usage: yggdrasil exec <container_id> <command>")
			return
		}
		container.exec_container(args[2], args[3:])
	case:
		fmt.printf("Unknown command: %s\n", command)
		fmt.println("Use 'yggdrasil' without arguments to see usage")
	}
}

print_usage :: proc() {
	fmt.println("Yggdrasil - Mini Container Runtime")
	fmt.println("")
	fmt.println("Usage: yggdrasil <command> [options]")
	fmt.println("")
	fmt.println("Commands:")
	fmt.println("  create <id>     Create a new container")
	fmt.println("  start <id>      Start a container (runs in background)")
	fmt.println("  stop <id>       Stop a running container")
	fmt.println("  ps              List all containers")
	fmt.println("  delete <id>     Delete a container")
	fmt.println("  exec <id> <cmd> Execute command in container")
}
