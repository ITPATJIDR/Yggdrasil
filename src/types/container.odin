package types

import "core:time"

Container_State :: enum {
	Created,
	Running,
	Stopped,
	Deleted,
}

Container_Config :: struct {
	id:        string,
	rootfs:    string,
	hostname:  string,
	net_mode:  string,
	cmd:       []string,
	pid:       i32,
	state:     Container_State,
	created:   time.Time,
}

Container_Manager :: struct {
	containers: map[string]Container_Config,
	state_dir:  string,
}
