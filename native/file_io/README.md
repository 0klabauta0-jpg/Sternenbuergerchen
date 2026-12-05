# Native file exchange (Windows x64)

Separate GDExtension for the reviewed editor and roster save paths. Existing
files use Win32 `ReplaceFileW` with a unique backup name; new files use
`MoveFileExW` without `MOVEFILE_REPLACE_EXISTING`. Failures return an error;
when a backup exists and the original name is absent, the extension attempts
to restore it without overwriting a newly created target. If recovery is
uncertain, the GDScript writer leaves its lock and artifacts in place. The
extension does not claim power-loss durability. Microsoft documents special
failure states and backup requirements in [ReplaceFileW](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-replacefilew).

Build on Windows with `./native/file_io/build.ps1`. It uses the same pinned
godot-cpp commit `e83fd0904c13356ed1d4c3d09f8bb9132bdc6b77`, SCons environment
and MSVC toolchain as `native/navigation/build.ps1`; install those dependencies
there first. Godot 4.6.2 selects the checked-in x64 template-release DLL for
both debug and release. A missing class fails writes with `ERR_UNAVAILABLE`;
there is no shell or unsafe Windows fallback. Unix targets use Godot's
same-directory `rename(2)` implementation and require separate platform tests.
DOS and UNC paths are converted to extended-length syntax before the Win32 calls.
Candidate DLL SHA-256: `2eff8c87a50dcf5563264fe5cf18dd7ee945b5e7c25462ee4e961016ab10f691`.

## Recovering an interrupted save

Since SP2/KE2 (05.12.2026, `docs/dev/save_lock_contract.md`) no manual recovery
is intended. Every lock directory holds an open `owner-<random>.json` file
(pid, run id, process start, creation time) for as long as its owner holds it.
Windows refuses to rename a directory while a file inside is open, and closes
all handles when a process dies. A later process therefore takes over a lock
by renaming it to `<lock>.stale-<random>`: this only succeeds when no live
owner exists, and only one competitor can win. After taking over a writer lock
the GDScript writer resolves its own leftovers for that target: if the target
is missing, the newest `.tmp-<s>.backup` whose own `.tmp-<s>` still exists
(an interrupted exchange) is moved back with `restore_backup_if_missing`
(older valid state; never overwrites an existing target). A backup without its
temporary comes from a completed exchange and is never restored. With a target
present, `.tmp-*` and `.backup` leftovers are deleted; leftovers without target
and without a matching backup are kept. Lock directories without an owner file (older game
versions) are taken over after 300 seconds. The main menu checks the save
folders once per run; every lock attempt takes over stale locks as well.

The test-owned child-process checks exercise a partial temporary write and a
simulated moved-backup state. They do not prove power-loss behaviour or every
documented Win32 failure. An isolated debug minimal export was checked with
and without the DLL; the complete game export remains a package-8 task.
