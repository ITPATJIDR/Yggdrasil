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
	
	// Check if we have root privileges for namespace operations
	if !system.is_root() {
		fmt.println("Error: Container operations require root privileges")
		fmt.printf("Please run with sudo: sudo ./yggdrasil start %s\n", container_id)
		return
	}
	
	flags := system.CLONE_NEWNS | system.CLONE_NEWPID | system.CLONE_NEWUTS
	if container.net_mode == "none" {
		flags |= system.CLONE_NEWNET
	}
	
	if system.unshare(c.int(flags)) != 0 {
		err := posix.get_errno()
		fmt.printf("unshare failed: %v\n", err)
		fmt.println("This usually means insufficient privileges or kernel support")
		fmt.println("Make sure you're running as root and your kernel supports user namespaces")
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
		fmt.println("Container is running in the background. Use 'ygg ps' to check status.")
		
		// Don't wait for the child process - let it run in background
		// The container will continue running even after this process exits
	}
}

check_container_status :: proc(container: ^types.Container_Config) {
	if container.state == .Running && container.pid > 0 {
		// Check if the process is still running
		if posix.kill(posix.pid_t(container.pid), posix.Signal(0)) != posix.result(0) {
			// Process is no longer running
			container.state = .Stopped
			container.pid = 0
			save_container_state(container)
		}
	}
}

list_containers :: proc() {
	fmt.println("CONTAINER ID    STATUS    PID    CREATED")
	fmt.println("----------------------------------------")
	
	for id, container in container_manager.containers {
		// Check if container is still running
		check_container_status(&container_manager.containers[id])
		
		status_str := fmt.tprintf("%v", container.state)
		pid_str := fmt.tprintf("%d", container.pid)
		created_str := fmt.tprintf("%d", container.created._nsec)
		
		fmt.printf("%-15s %-8s %-6s %s\n", id, status_str, pid_str, created_str)
	}
}

stop_container :: proc(container_id: string) {
	container, exists := container_manager.containers[container_id]
	if !exists {
		fmt.printf("Container %s not found\n", container_id)
		return
	}
	
	if container.state != .Running {
		fmt.printf("Container %s is not running\n", container_id)
		return
	}
	
	if container.pid > 0 {
		// Send SIGTERM to gracefully stop the container
		if posix.kill(posix.pid_t(container.pid), posix.Signal(posix.SIGTERM)) == posix.result(0) {
			fmt.printf("Stopping container %s (PID %d)...\n", container_id, container.pid)
			
			// Wait a bit for graceful shutdown
			time.sleep(2 * time.Second)
			
			// Check if it's still running, if so, force kill
			if posix.kill(posix.pid_t(container.pid), posix.Signal(0)) == posix.result(0) {
				fmt.printf("Force killing container %s...\n", container_id)
				posix.kill(posix.pid_t(container.pid), posix.Signal(posix.SIGKILL))
			}
		}
	}
	
	container.state = .Stopped
	container.pid = 0
	container_manager.containers[container_id] = container
	save_container_state(&container_manager.containers[container_id])
	
	fmt.printf("Container %s stopped\n", container_id)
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
	
	// Check if the process is still running
	if posix.kill(posix.pid_t(container.pid), posix.Signal(0)) != posix.result(0) {
		fmt.printf("Container %s process is no longer running\n", container_id)
		container.state = .Stopped
		container.pid = 0
		container_manager.containers[container_id] = container
		save_container_state(&container_manager.containers[container_id])
		return
	}
	
	// Create a new process to execute the command in the container
	pid := posix.fork()
	if pid < 0 {
		err := posix.get_errno()
		fmt.printf("fork failed: %v\n", err)
		return
	}
	
	if pid == 0 {
		// Child process - execute the command in the container
		system.exec_in_container(&container, cmd)
	} else {
		// Parent process - wait for the command to complete
		status: i32
		_ = posix.waitpid(pid, &status, posix.Wait_Flags{})
		
		if posix.WIFEXITED(status) {
			ex := posix.WEXITSTATUS(status)
			if ex != 0 {
				fmt.printf("Command exited with status %d\n", ex)
			}
		} else if posix.WIFSIGNALED(status) {
			sig := posix.WTERMSIG(status)
			fmt.printf("Command killed by signal %d\n", sig)
		}
	}
}
