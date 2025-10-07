package system

import c "core:c"
import posix "core:sys/posix"

foreign import libc "system:c"
foreign libc {
	unshare      :: proc "c" (flags: c.int) -> c.int ---
	setns        :: proc "c" (fd: c.int, nstype: c.int) -> c.int ---
	mount        :: proc "c" (source, target, fstype: cstring, flags: c.ulong, data: cstring) -> c.int ---
	umount2      :: proc "c" (target: cstring, flags: c.int) -> c.int ---
	execvp       :: proc "c" (file: cstring, argv: [^]cstring) -> c.int ---
	chroot       :: proc "c" (path: cstring) -> c.int ---
	chdir        :: proc "c" (path: cstring) -> c.int ---
	sethostname  :: proc "c" (name: cstring, len: c.size_t) -> c.int ---
	kill         :: proc "c" (pid: c.int, sig: c.int) -> c.int ---
	waitpid      :: proc "c" (pid: c.int, status: ^c.int, options: c.int) -> c.int ---
	close        :: proc "c" (fd: c.int) -> c.int ---
	read         :: proc "c" (fd: c.int, buf: rawptr, count: c.size_t) -> c.ssize_t ---
	write        :: proc "c" (fd: c.int, buf: rawptr, count: c.size_t) -> c.ssize_t ---
}

CLONE_NEWNS  :: int(0x00020000)
CLONE_NEWPID :: int(0x20000000)
CLONE_NEWNET :: int(0x40000000)
CLONE_NEWUTS :: int(0x04000000)

MS_BIND      :: int(0x00001000)
MS_MOVE      :: int(0x00002000)
MS_REC       :: int(0x00004000)
MS_PRIVATE   :: int(0x00040000)
MNT_DETACH   :: int(0x2)

is_root :: proc() -> bool {
	return posix.geteuid() == 0
}
