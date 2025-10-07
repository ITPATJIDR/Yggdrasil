package system

import "core:fmt"
import os "core:os"
import "core:strings"
import c "core:c"
import posix "core:sys/posix"
import "../types"

setup_container :: proc(container: ^types.Container_Config) {
	lower := container.rootfs
	ovl_base := fmt.tprintf("./ovl/%s", container.id)
	upper := fmt.tprintf("%s/upper", ovl_base)
	work := fmt.tprintf("%s/work", ovl_base)
	merged := fmt.tprintf("%s/merged", ovl_base)
	
	_ = os.make_directory("./ovl", 0o755)
	_ = os.make_directory(ovl_base, 0o755)
	_ = os.make_directory(upper, 0o755)
	_ = os.make_directory(work, 0o755)
	_ = os.make_directory(merged, 0o755)
	
	ovl_src := strings.clone_to_cstring("overlay", context.temp_allocator)
	ovl_dir := strings.clone_to_cstring(merged, context.temp_allocator)
	ovl_fs := strings.clone_to_cstring("overlay", context.temp_allocator)
	opts_str := fmt.tprintf("lowerdir=%s,upperdir=%s,workdir=%s", lower, upper, work)
	ovl_opts := strings.clone_to_cstring(opts_str, context.temp_allocator)
	
	if mount(ovl_src, ovl_dir, ovl_fs, c.ulong(0), ovl_opts) != 0 {
		err := posix.get_errno()
		fmt.printf("overlay mount failed: %v\n", err)
		os.exit(1)
	}
	
	rt := strings.clone_to_cstring(merged, context.temp_allocator)
	if chroot(rt) != 0 {
		err := posix.get_errno()
		fmt.printf("chroot failed: %v\n", err)
		os.exit(1)
	}
	if chdir(strings.clone_to_cstring("/", context.temp_allocator)) != 0 {
		err := posix.get_errno()
		fmt.printf("chdir failed: %v\n", err)
		os.exit(1)
	}
	
	if container.hostname != "" {
		cname := strings.clone_to_cstring(container.hostname, context.temp_allocator)
		if sethostname(cname, c.size_t(len(container.hostname))) != 0 {
			err := posix.get_errno()
			fmt.printf("sethostname failed: %v\n", err)
		}
	}
	
	_ = os.make_directory("/proc", 0)
	_ = os.make_directory("/sys", 0)
	
	proc_src := strings.clone_to_cstring("proc", context.temp_allocator)
	proc_dir := strings.clone_to_cstring("/proc", context.temp_allocator)
	proc_fs := strings.clone_to_cstring("proc", context.temp_allocator)
	if mount(proc_src, proc_dir, proc_fs, c.ulong(0), nil) != 0 {
		err := posix.get_errno()
		fmt.printf("mount /proc failed: %v\n", err)
		os.exit(1)
	}
	
	sys_src := strings.clone_to_cstring("sysfs", context.temp_allocator)
	sys_dir := strings.clone_to_cstring("/sys", context.temp_allocator)
	sys_fs := strings.clone_to_cstring("sysfs", context.temp_allocator)
	_ = mount(sys_src, sys_dir, sys_fs, c.ulong(0), nil)
	
	argv: [dynamic]cstring
	for arg in container.cmd {
		_, _ = append(&argv, strings.clone_to_cstring(arg, context.temp_allocator))
	}
	_, _ = append(&argv, cast(cstring)nil)
	
	if execvp(argv[0], raw_data(argv)) != 0 {
		err := posix.get_errno()
		fmt.printf("execvp failed: %v\n", err)
		os.exit(127)
	}
}

exec_in_container :: proc(container: ^types.Container_Config, cmd: []string) {
	// Join the container's namespace
	// For now, we'll execute in the same environment as the container
	// In a full implementation, you'd use setns() to join the container's namespaces
	
	// Change to the container's root directory
	root_path := strings.clone_to_cstring(container.rootfs, context.temp_allocator)
	if chroot(root_path) != 0 {
		err := posix.get_errno()
		fmt.printf("chroot failed: %v\n", err)
		os.exit(1)
	}
	
	if chdir(strings.clone_to_cstring("/", context.temp_allocator)) != 0 {
		err := posix.get_errno()
		fmt.printf("chdir failed: %v\n", err)
		os.exit(1)
	}
	
	// Prepare command arguments
	argv: [dynamic]cstring
	for arg in cmd {
		_, _ = append(&argv, strings.clone_to_cstring(arg, context.temp_allocator))
	}
	_, _ = append(&argv, cast(cstring)nil)
	
	// Execute the command
	if execvp(argv[0], raw_data(argv)) != 0 {
		err := posix.get_errno()
		fmt.printf("execvp failed: %v\n", err)
		os.exit(127)
	}
}
