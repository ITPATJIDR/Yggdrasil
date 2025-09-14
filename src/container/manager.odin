package container

import "core:fmt"
import os "core:os"
import "core:strings"
import "core:strconv"
import "core:path/filepath"
import "core:time"
import "../types"

container_manager: types.Container_Manager

init_container_manager :: proc() {
	container_manager.containers = make(map[string]types.Container_Config)
	container_manager.state_dir = "./containers"
	_ = os.make_directory(container_manager.state_dir, 0o755)
}

save_container_state :: proc(container: ^types.Container_Config) {
	state_file := filepath.join({container_manager.state_dir, fmt.tprintf("%s.state", container.id)})
	
	state_content := fmt.tprintf("id=%s\n", container.id)
	state_content = fmt.tprintf("%srootfs=%s\n", state_content, container.rootfs)
	state_content = fmt.tprintf("%shostname=%s\n", state_content, container.hostname)
	state_content = fmt.tprintf("%snet_mode=%s\n", state_content, container.net_mode)
	state_content = fmt.tprintf("%spid=%d\n", state_content, container.pid)
	state_content = fmt.tprintf("%sstate=%v\n", state_content, container.state)
	state_content = fmt.tprintf("%screated=%d\n", state_content, container.created._nsec)
	state_content = fmt.tprintf("%scmd=", state_content)
	for cmd, i in container.cmd {
		if i > 0 {
			state_content = fmt.tprintf("%s ", state_content)
		}
		state_content = fmt.tprintf("%s%s", state_content, cmd)
	}
	state_content = fmt.tprintf("%s\n", state_content)
	
	os.write_entire_file(state_file, transmute([]u8)state_content)
}

load_container_state :: proc(id: string) -> (types.Container_Config, bool) {
	state_file := filepath.join({container_manager.state_dir, fmt.tprintf("%s.state", id)})
	
	data, ok := os.read_entire_file(state_file)
	if !ok {
		return {}, false
	}
	
	content := string(data)
	lines := strings.split(content, "\n")
	
	container := types.Container_Config{}
	
	for line in lines {
		if strings.contains(line, "=") {
			parts := strings.split(line, "=")
			if len(parts) == 2 {
				key := parts[0]
				value := parts[1]
				
				switch key {
				case "id":
					container.id = value
				case "rootfs":
					container.rootfs = value
				case "hostname":
					container.hostname = value
				case "net_mode":
					container.net_mode = value
				case "pid":
					if pid, ok := strconv.parse_int(value); ok {
						container.pid = i32(pid)
					}
				case "state":
					switch value {
					case "Created": container.state = .Created
					case "Running": container.state = .Running
					case "Stopped": container.state = .Stopped
					case "Deleted": container.state = .Deleted
					}
				case "created":
					// Skip 
				case "cmd":
					container.cmd = strings.split(value, " ")
				}
			}
		}
	}
	
	return container, true
}

load_all_containers :: proc() {
	handle, open_err := os.open(container_manager.state_dir)
	if open_err != nil {
		return
	}
	defer os.close(handle)
	
	entries, read_err := os.read_dir(handle, -1, context.temp_allocator)
	if read_err != nil {
		return
	}
	
	for entry in entries {
		if strings.has_suffix(entry.name, ".state") {
			id := strings.trim_suffix(entry.name, ".state")
			container, ok := load_container_state(id)
			if ok {
				container_manager.containers[id] = container
			}
		}
	}
}

generate_container_id :: proc() -> string {
	timestamp := time.now()
	return fmt.tprintf("container_%d", timestamp._nsec)
}

get_container_manager :: proc() -> ^types.Container_Manager {
	return &container_manager
}
