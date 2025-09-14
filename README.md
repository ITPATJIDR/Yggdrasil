# Yggdrasil - Mini Container Runtime

<img src="./assets/Neon Yggdrasil in Cyberpunk City.png" alt="yggdrasil"/>

A mini container runtime implementation in Odin, inspired by runc. This project provides basic container management functionality including create, start, list, delete, and exec operations.

## Features

- **Create containers** without TTY support
- **List containers** with status and process information
- **Delete containers** and clean up resources
- **Execute commands** in running containers
- **Container state persistence** using JSON files
- **Overlay filesystem** support for rootfs isolation
- **Linux namespaces** for process, mount, and network isolation

## Prerequisites

- Odin compiler (https://odin-lang.org/docs/install/)
- Linux system with kernel support for namespaces
- Root filesystem image (e.g., Alpine Linux)
- Root privileges (required for namespace operations)

## Building

```bash
./build.sh
```

This will create a `yggdrasil` binary in the current directory.

## Usage

### Create a container
```bash
./yggdrasil create mycontainer --rootfs ./rootfs --hostname myhost -- /bin/sh
```

Options:
- `--rootfs <path>`: Path to root filesystem (default: ./rootfs)
- `--hostname <name>`: Container hostname
- `--net <mode>`: Network mode - host|none (default: host)
- `-- <command>`: Command to run in container

### Start a container
```bash
./yggdrasil start mycontainer
```

### List all containers
```bash
./yggdrasil ps
```

### Delete a container
```bash
./yggdrasil delete mycontainer
```

### Execute command in container
```bash
./yggdrasil exec mycontainer /bin/ls
```

## Container States

- **Created**: Container configuration created but not started
- **Running**: Container is currently running
- **Stopped**: Container has finished execution
- **Deleted**: Container has been removed

## Architecture

The runtime uses several Linux features:

1. **Namespaces**: Process, mount, and network isolation
2. **Overlay filesystem**: Union mount for rootfs protection
3. **chroot**: Change root directory for container filesystem
4. **fork/exec**: Process management and command execution

## File Structure

```
Yggdrasil/
├── main.odin          # Main runtime implementation
├── build.sh           # Build script
├── README.md          # This file
├── rootfs.gz          # Root filesystem image
└── containers/        # Container state directory (created at runtime)
    └── *.json         # Container state files
```

## Example Workflow

1. **Prepare rootfs**:
   ```bash
   # Download Alpine Linux rootfs
   wget https://dl-cdn.alpinelinux.org/alpine/latest-stable/releases/x86_64/alpine-minirootfs-3.22.0-x86_64.tar.gz
   tar -xzf alpine-minirootfs-3.22.0-x86_64.tar.gz
   mv alpine-minirootfs-3.22.0-x86_64 rootfs
   ```

2. **Create and start container**:
   ```bash
   ./yggdrasil create test --rootfs ./rootfs -- /bin/sh
   sudo ./yggdrasil start test  # Requires root privileges
   ```

3. **List containers**:
   ```bash
   ./yggdrasil ps
   ```

4. **Clean up**:
   ```bash
   ./yggdrasil delete test
   ```

## Limitations

- No TTY support (containers run without terminal)
- Basic exec implementation (uses setns in real runc)
- No resource limits or cgroups
- No networking configuration
- No image management

## Security Notes

- This is a learning project and should not be used in production
- Containers run with the same privileges as the host
- No security isolation beyond basic namespaces
- Always run in a safe environment for testing

## License

This project is for educational purposes. Use at your own risk.
