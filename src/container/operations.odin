package container

import "core:fmt"
import os "core:os"
import "core:strings"
import "core:path/filepath"
import "core:time"
import posix "core:sys/posix"
import c "core:c"
import "../types"
import "../system"

create_container :: proc(args: []string) {
	if len(args) < 2 {
		fmt.println("Usage: yggdrasil create <container_id> [options]")
		fmt.println("Options:")
		fmt.println("  --rootfs <path>     Root filesystem path (default: ./rootfs)")
		fmt.println("  --hostname <name>   Container hostname")
		fmt.println("  --net <mode>        Network mode: host|none (default: host)")
		fmt.println("  -- <command>        Command to run in container")
		return
	}
	
	container_id := args[1]
	if _, exists := container_manager.containers[container_id]; exists {
		fmt.printf("Container %s already exists\n", container_id)
		return
	}
	
	config := types.Container_Config{
		id = container_id,
		rootfs = "./rootfs",
		hostname = "",
		net_mode = "host",
		cmd = []string{"/bin/sh"},
		pid = 0,
		state = .Created,
		created = time.now(),
	}
	
	start := 2
	for i := 2; i < len(args); i += 1 {
		arg := args[i]
		if arg == "--" {
			start = i + 1
			break
		}
		if arg == "--rootfs" && i+1 < len(args) {
			config.rootfs = args[i+1]
			i += 1
			continue
		}
		if arg == "--hostname" && i+1 < len(args) {
			config.hostname = args[i+1]
			i += 1
			continue
		}
		if arg == "--net" && i+1 < len(args) {
			mode := args[i+1]
			if mode == "host" || mode == "none" {
				config.net_mode = mode
			}
			i += 1
			continue
		}
	}
	
	if start < len(args) {
		config.cmd = args[start:]
	}
	
	container_manager.containers[container_id] = config
	save_container_state(&container_manager.containers[container_id])
	
	fmt.printf("Container %s created successfully\n", container_id)
}

start_container :: proc(container_id: string) {
	container, exists := container_manager.containers[container_id]
	if !exists {
		fmt.printf("Container %s not found\n", container_id)
		return
	}
	
	if container.state == .Running {
		fmt.printf("Container %s is already running\n", container_id)
		return
	}
	
	flags := system.CLONE_NEWNS | system.CLONE_NEWPID | system.CLONE_NEWUTS
	if container.net_mode == "none" {
		flags |= system.CLONE_NEWNET
	}
	
	if system.unshare(c.int(flags)) != 0 {
		err := posix.get_errno()
		fmt.printf("unshare failed: %v\n", err)
		return
	}
	
	root := strings.clone_to_cstring("/", context.temp_allocator)
	if system.mount(nil, root, nil, c.ulong(system.MS_PRIVATE|system.MS_REC), nil) != 0 {
		err := posix.get_errno()
		fmt.printf("mount(MS_PRIVATE|MS_REC) failed: %v\n", err)
		return
	}
	
	pid := posix.fork()
	if pid < 0 {
		err := posix.get_errno()
		fmt.printf("fork failed: %v\n", err)
		return
	}
	
	if pid == 0 {
		system.setup_container(&container)
	} else {
		container.pid = i32(pid)
		container.state = .Running
		container_manager.containers[container_id] = container
		save_container_state(&container_manager.containers[container_id])
		
		fmt.printf("Container %s started with PID %d\n", container_id, pid)
		
		status: i32
		_ = posix.waitpid(pid, &status, posix.Wait_Flags{})
		
		container.state = .Stopped
		container_manager.containers[container_id] = container
		save_container_state(&container_manager.containers[container_id])
		
		if posix.WIFEXITED(status) {
			ex := posix.WEXITSTATUS(status)
			fmt.printf("Container %s exited with status %d\n", container_id, ex)
		} else if posix.WIFSIGNALED(status) {
			sig := posix.WTERMSIG(status)
			fmt.printf("Container %s killed by signal %d\n", container_id, sig)
		}
	}
}

list_containers :: proc() {
	fmt.println("CONTAINER ID    STATUS    PID    CREATED")
	fmt.println("----------------------------------------")
	
	for id, container in container_manager.containers {
		status_str := fmt.tprintf("%v", container.state)
		pid_str := fmt.tprintf("%d", container.pid)
		created_str := fmt.tprintf("%d", container.created._nsec)
		
		fmt.printf("%-15s %-8s %-6s %s\n", id, status_str, pid_str, created_str)
	}
}

delete_container :: proc(container_id: string) {
	container, exists := container_manager.containers[container_id]
	if !exists {
		fmt.printf("Container %s not found\n", container_id)
		return
	}
	
	if container.state == .Running {
		fmt.printf("Container %s is still running. Stop it first.\n", container_id)
		return
	}
	
	state_file := filepath.join({container_manager.state_dir, fmt.tprintf("%s.state", container_id)})
	_ = os.remove(state_file)
	
	delete_key(&container_manager.containers, container_id)
	
	fmt.printf("Container %s deleted\n", container_id)
}

exec_container :: proc(container_id: string, cmd: []string) {
	container, exists := container_manager.containers[container_id]
	if !exists {
		fmt.printf("Container %s not found\n", container_id)
		return
	}
	
	if container.state != .Running {
		fmt.printf("Container %s is not running\n", container_id)
		return
	}
	
	fmt.printf("Would execute in container %s: %v\n", container_id, cmd)
}
